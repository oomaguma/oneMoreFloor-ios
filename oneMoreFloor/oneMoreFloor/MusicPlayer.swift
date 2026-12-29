// MusicPlayer.swift
// Plays all the game's music, one piece at a time:
//   the title    a 16-second prologue, then a loop that starts on the exact beat the
//                logo lands and repeats with no gap
//   a run        whatever RunMusic picks for the moment, blending from one tune to
//                the next
//
// Why not SoundManager? Its AVAudioPlayers are made for short one-shot sounds. Here
// two pieces have to join on the beat, and the pictures have to know precisely when
// the first note is heard. AVAudioEngine lets us say "start this at that moment".
//
// The tunes are our own, composed by Tools/title_music and Tools/run_music.

import AVFoundation
import UIKit

nonisolated final class MusicPlayer: @unchecked Sendable {
    static let shared = MusicPlayer()

    enum Start { case prologue, loop }

    /// The Music switch in Settings. On until the player turns it off.
    static let enabledKey = "com.oneMoreFloor.musicEnabled"

    /// Quieter than the files themselves, so button taps still stand out.
    private static let volume: Float = 0.8
    /// The run's music sits lower still, under the swords.
    private static let runVolume: Float = 0.7

    // MARK: State
    // Touched only on `queue`, like SoundManager: starting audio waits on the
    // system, and the title screen shouldn't stutter while it does.

    private let queue = DispatchQueue(label: "com.oneMoreFloor.music", qos: .userInitiated)
    private var engine: AVAudioEngine?
    private var prologueNode = AVAudioPlayerNode()
    private var loopNode = AVAudioPlayerNode()
    private var prologueSound: AVAudioPCMBuffer?
    private var loopSound: AVAudioPCMBuffer?

    /// The title screen is up and would like music, even if it's silent right now
    /// because of a phone call or the player's own podcast.
    private var isWanted = false
    /// The same for a run: what should be playing, whether or not it can right now.
    private var runCue: RunMusic.Cue?
    /// The tune being heard. While two blend, the old one is in `fadingVoices`.
    private var voice: Voice?
    private var fadingVoices: [Voice] = []
    /// A run's tunes never start behind the player's back.
    private var isInBackground = false
    /// When the loop's first beat is due, on the phone's internal clock (seconds).
    private var loopDue: TimeInterval = 0
    /// Goes up with every start and stop, so an old fade can't silence new music.
    private var session = 0

    private init() {
        let center = NotificationCenter.default
        // Headphones went in or out. The engine stops itself; start it again.
        center.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: nil) { [weak self] note in
            guard let self else { return }
            let changed = note.object as? AVAudioEngine
            queue.async { if changed === self.engine { self.resume() } }
        }
        // A phone call or alarm has finished.
        center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: nil) { [weak self] note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            guard let self, raw == AVAudioSession.InterruptionType.ended.rawValue else { return }
            queue.async { self.resume() }
        }
        // The title stops and starts itself around the background (TitleShow). A run
        // is looked after here, so no game screen has to remember to.
        center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: nil) { [weak self] _ in
            guard let self else { return }
            queue.async {
                self.isInBackground = true
                guard self.runCue != nil else { return }
                self.session += 1
                self.tearDown()
            }
        }
        center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: nil) { [weak self] _ in
            guard let self else { return }
            queue.async {
                self.isInBackground = false
                if self.runCue != nil, self.engine == nil { self.resume() }
            }
        }
        // The player started or stopped their own music while ours was wanted.
        center.addObserver(forName: AVAudioSession.silenceSecondaryAudioHintNotification, object: nil, queue: nil) { [weak self] _ in
            guard let self else { return }
            queue.async { self.resume() }
        }
    }

    // MARK: Playing

    /// Starts the music, then reports the moment its first note will be heard, so
    /// the pictures can follow it. Reports nil when there's no music: the switch is
    /// off, the player's own music or podcast is on, or the sound didn't start.
    func play(from start: Start, whenStarted: @escaping @MainActor @Sendable (Date?) -> Void) {
        queue.async { [self] in
            isWanted = true
            runCue = nil
            session += 1
            let heardAt = begin(start)
            Task { @MainActor in whenStarted(heardAt) }
        }
    }

    /// Fades out as the player heads into the game, then frees the memory.
    func fadeOut(over seconds: Double = 0.8) {
        queue.async { [self] in
            isWanted = false
            session += 1
            guard engine != nil else { return }   // it was silent anyway
            let fading = session, steps = 20
            for step in 1...steps {
                queue.asyncAfter(deadline: .now() + seconds * Double(step) / Double(steps)) { [self] in
                    guard fading == session else { return }
                    engine?.mainMixerNode.outputVolume = Self.volume * (1 - Float(step) / Float(steps))
                    if step == steps {
                        tearDown()
                        if runCue != nil { moveToRunCue() }
                    }
                }
            }
        }
    }

    /// Stops at once, for when the app leaves the screen.
    func stop() {
        queue.async { [self] in
            isWanted = false
            session += 1
            tearDown()
        }
    }

    /// Music for a run: moves on to this cue, or fades to silence on nil. Cheap to
    /// call again with the same cue.
    func playRun(_ cue: RunMusic.Cue?) {
        queue.async { [self] in
            guard cue != runCue else { return }
            runCue = cue
            // An engine with no run tune in it is the title, fading. Let it finish:
            // the last step of the fade starts the run's music.
            if engine != nil, voice == nil, fadingVoices.isEmpty { return }
            moveToRunCue()
        }
    }

    /// The Music switch in Settings was flipped, which can happen mid-run.
    func switchFlipped() {
        queue.async { [self] in resume() }
    }

    // MARK: The work, on `queue`

    /// True when we may make a sound: the switch is on, and nobody else is playing.
    private func claimAudio() -> Bool {
        guard UserDefaults.standard.object(forKey: Self.enabledKey) as? Bool ?? true else { return false }

        // .ambient obeys the silent switch and plays along with other apps instead
        // of stopping them. It has to be set before we make any sound.
        let audio = AVAudioSession.sharedInstance()
        try? audio.setCategory(.ambient, mode: .default)
        try? audio.setActive(true)
        // Two songs at once is a mess, so the player's own music wins.
        return !audio.secondaryAudioShouldBeSilencedHint
    }

    private func begin(_ start: Start) -> Date? {
        tearDown(keepingSounds: true)
        guard claimAudio() else { return nil }

        guard let loop = loopSound ?? Self.load("title_loop") else { return nil }
        loopSound = loop
        if start == .prologue, prologueSound == nil { prologueSound = Self.load("title_prologue") }

        let engine = AVAudioEngine()
        prologueNode = AVAudioPlayerNode()
        loopNode = AVAudioPlayerNode()
        for node in [prologueNode, loopNode] {
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: loop.format)
        }
        engine.mainMixerNode.outputVolume = Self.volume
        do { try engine.start() } catch { return nil }
        self.engine = engine

        // Both pieces are booked in advance on the same clock, a moment from now.
        // The prologue's last echoes ring on over the start of the loop. A loop on
        // its own waits a little longer, so the logo has time to fall before it.
        let first = Self.now + (start == .prologue ? 0.1 : 0.25)
        loopDue = first
        if start == .prologue, let prologue = prologueSound {
            loopDue = first + Prologue.slam
            prologueNode.scheduleBuffer(prologue)
            prologueNode.play(at: Self.moment(first))
        }
        scheduleLoop()

        // Bluetooth headphones play everything a little late. Counting that in
        // keeps the pictures with what the player hears.
        return Date(timeIntervalSinceNow: first - Self.now + AVAudioSession.sharedInstance().outputLatency)
    }

    private func scheduleLoop() {
        guard let loopSound else { return }
        loopNode.scheduleBuffer(loopSound, at: nil, options: .loops)
        loopNode.play(at: Self.moment(loopDue))
    }

    /// Picks the music back up after something stopped it. A loop that isn't due
    /// yet still waits for its beat, so the prologue's pictures stay in step.
    private func resume() {
        if runCue != nil {
            session += 1
            tearDown()
            moveToRunCue()
            return
        }
        guard isWanted else { return }
        session += 1
        let due = loopDue
        _ = begin(.loop)
        if engine != nil, due > loopDue {
            loopNode.stop()
            loopDue = due
            scheduleLoop()
        } else if engine == nil {
            loopDue = due
        }
    }

    // MARK: A run's music, on `queue`

    /// Makes what's heard match `runCue`.
    private func moveToRunCue() {
        guard let cue = runCue else {
            // Silence. The engine rests too, once the last note has faded.
            if let voice { retire(voice, over: 0.4) }
            voice = nil
            return
        }
        guard !isInBackground else { return }
        // A phone call stops the engine under us, and a node can't play in a stopped
        // engine. Start over; if the call is still on, resume() tries again after it.
        if let engine, !engine.isRunning { tearDown() }

        let volume = Self.runVolume * cue.volume
        if let voice, voice.track == cue.track {
            voice.fade(to: volume, over: 0.4, on: queue)
            return
        }
        guard engine != nil || claimAudio(), let next = Voice(track: cue.track) else { return }

        let engine = self.engine ?? AVAudioEngine()
        engine.attach(next.node)
        engine.connect(next.node, to: engine.mainMixerNode, format: next.file.processingFormat)
        if self.engine == nil {
            engine.mainMixerNode.outputVolume = 1
            do { try engine.start() } catch { return }
            self.engine = engine
        }

        // Drums in, drums out: the same song carries on from the same beat. A
        // different song starts from its top.
        let start = Self.now + 0.1
        var frame: AVAudioFramePosition = 0
        if let voice, RunMusic.areSameSong(voice.track, next.track) { frame = voice.frame(at: start) }
        let blend = voice == nil ? 0.6 : frame > 0 ? 1.0 : 0.7
        if let voice { retire(voice, over: blend) }
        voice = next
        next.play(from: frame, at: Self.moment(start), on: queue)
        next.fade(to: volume, over: blend, on: queue)
    }

    /// Fades a tune out, then lets go of it.
    private func retire(_ old: Voice, over seconds: Double) {
        fadingVoices.append(old)
        old.fade(to: 0, over: seconds, on: queue) { [self] in
            old.stop()
            engine?.detach(old.node)
            fadingVoices.removeAll { $0 === old }
            if voice == nil, fadingVoices.isEmpty { tearDown() }
        }
    }

    private func tearDown(keepingSounds: Bool = false) {
        voice?.stop()
        fadingVoices.forEach { $0.stop() }
        voice = nil
        fadingVoices = []
        prologueNode.stop()
        loopNode.stop()
        engine?.stop()
        engine = nil
        if !keepingSounds {   // about 18 MB once unpacked
            prologueSound = nil
            loopSound = nil
        }
    }

    // MARK: Helpers

    /// Unpacks a whole file into memory. That's what makes the loop seamless:
    /// there's nothing left to read from disk when it comes round again.
    static func load(_ name: String) -> AVAudioPCMBuffer? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "m4a"),
              let file = try? AVAudioFile(forReading: url),
              let sound = AVAudioPCMBuffer(pcmFormat: file.processingFormat,
                                           frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: sound)) != nil else { return nil }
        return sound
    }

    private static var now: TimeInterval { AVAudioTime.seconds(forHostTime: mach_absolute_time()) }
    private static func moment(_ seconds: TimeInterval) -> AVAudioTime {
        AVAudioTime(hostTime: AVAudioTime.hostTime(forSeconds: seconds))
    }
}

// MARK: - One tune

/// A looping tune with its own volume. The title's loop is unpacked into memory, but
/// a run's tunes are over a minute long and two can sound at once, so these are read
/// from disk as they play. Two laps are always queued up, which is what keeps the
/// seam silent. Touched only on MusicPlayer's queue.
nonisolated final class Voice: @unchecked Sendable {
    let track: String
    let file: AVAudioFile
    let node = AVAudioPlayerNode()

    private var firstFrame: AVAudioFramePosition = 0
    private var isStopped = false
    /// Goes up with every fade, so a new one takes over from the last.
    private var fadeCount = 0

    init?(track: String) {
        guard let url = Bundle.main.url(forResource: track, withExtension: "m4a"),
              let file = try? AVAudioFile(forReading: url), file.length > 0 else { return nil }
        self.track = track
        self.file = file
        node.volume = 0
    }

    /// Starts `frame` samples into the tune, then goes round forever.
    func play(from frame: AVAudioFramePosition, at time: AVAudioTime?, on queue: DispatchQueue) {
        firstFrame = frame
        queueLap(from: frame, on: queue)
        queueLap(from: 0, on: queue)
        node.play(at: time)
    }

    /// Each lap that finishes puts another one at the back of the line.
    private func queueLap(from frame: AVAudioFramePosition, on queue: DispatchQueue) {
        node.scheduleSegment(file, startingFrame: frame, frameCount: AVAudioFrameCount(file.length - frame), at: nil) { [weak self] in
            queue.async {
                guard let self, !self.isStopped else { return }
                self.queueLap(from: 0, on: queue)
            }
        }
    }

    /// Where in the tune we'll be at a moment on the phone's clock. Asks the node
    /// itself, because an audio clock drifts from the phone's over a long session.
    func frame(at seconds: TimeInterval) -> AVAudioFramePosition {
        guard let render = node.lastRenderTime, render.isHostTimeValid,
              let played = node.playerTime(forNodeTime: render) else { return 0 }
        let ahead = seconds - AVAudioTime.seconds(forHostTime: render.hostTime)
        let rate = file.processingFormat.sampleRate
        let total = firstFrame + AVAudioFramePosition(Double(played.sampleTime) / played.sampleRate * rate + ahead * rate)
        return max(0, total) % file.length
    }

    /// Glides to a volume in small steps.
    func fade(to target: Float, over seconds: Double, on queue: DispatchQueue, then done: (@Sendable () -> Void)? = nil) {
        fadeCount += 1
        let fade = fadeCount, start = node.volume, steps = max(1, Int(seconds / 0.025))
        for step in 1...steps {
            queue.asyncAfter(deadline: .now() + seconds * Double(step) / Double(steps)) { [self] in
                guard fade == fadeCount, !isStopped else { return }
                // A quarter of a sine wave: two tunes trading places this way keep
                // the overall loudness steady instead of sagging in the middle.
                let x = Float(step) / Float(steps) * .pi / 2
                node.volume = target > start ? start + (target - start) * sin(x) : target + (start - target) * cos(x)
                if step == steps { done?() }
            }
        }
    }

    func stop() {
        isStopped = true
        node.stop()
    }
}
