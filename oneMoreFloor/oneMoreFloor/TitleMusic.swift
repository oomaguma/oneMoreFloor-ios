// TitleMusic.swift
// Plays the title screen's theme: a 16-second prologue, then a loop that starts on
// the exact beat the logo lands and repeats with no gap.
//
// Why not SoundManager? Its AVAudioPlayers are made for short one-shot sounds. Here
// two pieces have to join on the beat, and the pictures have to know precisely when
// the first note is heard. AVAudioEngine lets us say "start this at that moment".
//
// The tune is our own, composed by Tools/title_music/theme.c.

import AVFoundation
import UIKit

nonisolated final class TitleMusic: @unchecked Sendable {
    static let shared = TitleMusic()

    enum Start { case prologue, loop }

    /// The Music switch in Settings. On until the player turns it off.
    static let enabledKey = "com.oneMoreFloor.musicEnabled"

    /// Quieter than the files themselves, so button taps still stand out.
    private static let volume: Float = 0.8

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
        // The player started or stopped their own music while the title was up.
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
            let fading = session, steps = 20
            for step in 1...steps {
                queue.asyncAfter(deadline: .now() + seconds * Double(step) / Double(steps)) { [self] in
                    guard fading == session else { return }
                    engine?.mainMixerNode.outputVolume = Self.volume * (1 - Float(step) / Float(steps))
                    if step == steps { tearDown() }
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

    // MARK: The work, on `queue`

    private func begin(_ start: Start) -> Date? {
        tearDown(keepingSounds: true)
        guard UserDefaults.standard.object(forKey: Self.enabledKey) as? Bool ?? true else { return nil }

        // .ambient obeys the silent switch and plays along with other apps instead
        // of stopping them. It has to be set before we make any sound.
        let audio = AVAudioSession.sharedInstance()
        try? audio.setCategory(.ambient, mode: .default)
        try? audio.setActive(true)
        // Two songs at once is a mess, so the player's own music wins.
        guard !audio.secondaryAudioShouldBeSilencedHint else { return nil }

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
        return Date(timeIntervalSinceNow: first - Self.now + audio.outputLatency)
    }

    private func scheduleLoop() {
        guard let loopSound else { return }
        loopNode.scheduleBuffer(loopSound, at: nil, options: .loops)
        loopNode.play(at: Self.moment(loopDue))
    }

    /// Picks the music back up after something stopped it. A loop that isn't due
    /// yet still waits for its beat, so the prologue's pictures stay in step.
    private func resume() {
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

    private func tearDown(keepingSounds: Bool = false) {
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
