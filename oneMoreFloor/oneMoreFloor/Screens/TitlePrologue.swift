// TitlePrologue.swift
// The title screen's opening: sixteen seconds of story that end with the logo
// slamming down on the first beat of the theme.
//
// The music runs at 240 beats a minute, so one bar lasts exactly one second. Every
// time below is in seconds, and is also a bar number in the music.
//
// The full prologue plays once. After that the title opens right on the slam.
// To see it again, launch with:  -com.oneMoreFloor.prologueSeen NO

import SwiftUI

// MARK: - The script

nonisolated enum Prologue {
    static let seenKey = "com.oneMoreFloor.prologueSeen"

    struct Line {
        let start: Double, end: Double
        let text: String
    }

    static let lines = [
        Line(start: 0.5, end: 3.5,   text: "There is a dungeon\nwith no bottom."),
        Line(start: 4,   end: 7.5,   text: "Heroes go down\nto find it."),
        Line(start: 8,   end: 11.5,  text: "None of them\ncome back."),
        Line(start: 12,  end: 13.75, text: "And every one\nof them said..."),
    ]

    /// Four drum hits, half a second apart, each with its own word.
    static let words = [(time: 14.0, text: "just"), (time: 14.5, text: "one"),
                        (time: 15.0, text: "more"), (time: 15.5, text: "floor.")]

    /// When each piece of the land comes out of the dark. Anything not listed
    /// (the clouds, the mist, the leaves) arrives with the logo.
    static let arrivals: [String: Double] = [
        "stars": 0.25, "sky": 2, "moon": 4, "far_peaks": 6, "peaks": 8, "towers": 9,
        "hills": 10, "pines": 11, "near_pines": 11, "cliff": 12, "knight": 12,
    ]

    /// The logo drops for an eighth of a second and lands on the slam.
    static let logoFalls = slam - 0.125
    static let slam = 16.0

    /// First time round, the logo gets two bars alone before the button. Someone
    /// who only wants to get back to their run doesn't have to wait.
    static let buttonAppears = 18.0
    static let buttonAppearsAgain = 16.25

    /// Big crashes in the loop come every eight bars.
    static let crashEvery = 8.0

    /// Every moment something changes, in order.
    static let cues: [Double] = Set(lines.flatMap { [$0.start, $0.end] }
                                    + words.map(\.time) + arrivals.values
                                    + [logoFalls, slam, buttonAppearsAgain, buttonAppears]).sorted()
}

// MARK: - The conductor

/// Walks through the script in time with the music. The views only look at
/// `clock`, the last cue reached, and draw whatever belongs on screen by then.
@Observable
final class TitleShow {
    private(set) var clock: Double
    /// Counts the loop's big crashes, each of which lights the sky a little.
    private(set) var crashes = 0
    /// True when the scenery should simply be there, with no slow fade-ins:
    /// the player has seen the prologue before, or just skipped it.
    private(set) var isShort: Bool

    var hasSlammed: Bool { clock >= Prologue.slam }
    var isPrologue: Bool { clock < Prologue.logoFalls && !isShort }
    var showsButton: Bool { clock >= (isShort ? Prologue.buttonAppearsAgain : Prologue.buttonAppears) }

    /// Where the short version begins: everything in place and dark, logo about to drop.
    private static let shortStart = 15.75

    @ObservationIgnored private var hasBegun = false
    @ObservationIgnored private var walk: Task<Void, Never>?

    init(seenBefore: Bool = UserDefaults.standard.bool(forKey: Prologue.seenKey)) {
        isShort = seenBefore
        clock = seenBefore ? Self.shortStart : 0
    }

    /// The title is on screen. Safe to call again: only the first call counts.
    func begin() {
        guard !hasBegun else { return }
        hasBegun = true
        start(isShort ? .loop : .prologue)
    }

    /// A tap during the prologue: straight to the slam, and the music with it.
    func skip() {
        guard isPrologue else { return }
        jumpToSlam()
        start(.loop)
    }

    /// The app went to the background, which stops the music.
    func leaveApp() {
        guard hasBegun else { return }
        walk?.cancel()
        MusicPlayer.shared.stop()
    }

    /// Back again. Picking a story up in the middle would be odd, so a prologue
    /// that was cut off goes to the logo.
    func returnToApp() {
        guard hasBegun else { return }
        if !hasSlammed { jumpToSlam() }
        start(.loop)
    }

    /// The player pressed the button and is off to the dungeon.
    func finish() {
        walk?.cancel()
        MusicPlayer.shared.fadeOut()
    }

    private func jumpToSlam() {
        isShort = true
        clock = Self.shortStart
    }

    // MARK: Keeping time

    /// Starts the music and follows it. If the music hasn't answered within a second
    /// and a half, the show goes on without it: a silent title beats a black screen.
    private func start(_ part: MusicPlayer.Start) {
        walk?.cancel()
        // The loop's first beat is the slam, so its clock starts at 16.
        let opening = part == .prologue ? 0 : Prologue.slam
        walk = Task { [weak self] in
            let heardAt = await Self.startMusic(part)
            guard !Task.isCancelled else { return }
            await self?.follow(from: (heardAt ?? .now).addingTimeInterval(-opening), hasMusic: heardAt != nil)
        }
    }

    private static func startMusic(_ part: MusicPlayer.Start) async -> Date? {
        await withCheckedContinuation { answer in
            var answered = false
            func reply(_ date: Date?) {
                guard !answered else { return }
                answered = true
                answer.resume(returning: date)
            }
            MusicPlayer.shared.play(from: part) { reply($0) }
            Task {
                try? await Task.sleep(for: .seconds(1.5))
                reply(nil)
            }
        }
    }

    /// `zero` is the moment the prologue's first note was heard, or would have been.
    private func follow(from zero: Date, hasMusic: Bool) async {
        for cue in Prologue.cues where cue > clock {
            guard await wait(until: zero.addingTimeInterval(cue)) else { return }
            clock = cue
            if cue == Prologue.slam { UserDefaults.standard.set(true, forKey: Prologue.seenKey) }
        }
        // From here on it's only the crashes, and those make no sense in silence.
        guard hasMusic else { return }
        var next = Prologue.slam + Prologue.crashEvery
        while await wait(until: zero.addingTimeInterval(next)) {
            crashes += 1
            next += Prologue.crashEvery
        }
    }

    /// False when the wait was cut short.
    private func wait(until date: Date) async -> Bool {
        let left = date.timeIntervalSinceNow
        if left > 0 { try? await Task.sleep(for: .seconds(left), tolerance: .zero) }
        return !Task.isCancelled
    }
}

// MARK: - The words on screen

struct PrologueText: View {
    let show: TitleShow
    let size: CGSize

    /// Letters scale with the screen, but never too wide for it.
    private var letters: CGFloat { min(size.height * 0.036, size.width * 0.078) }

    var body: some View {
        ZStack(alignment: .top) {
            ForEach(Prologue.lines, id: \.start) { line in
                let isUp = show.clock >= line.start && show.clock < line.end && show.isPrologue
                Text(line.text)
                    .font(Theme.Fonts.display(letters))
                    .opacity(isUp ? 1 : 0)
                    .animation(.easeInOut(duration: 0.3), value: isUp)
            }
            .padding(.top, size.height * 0.13)

            // Tucked between the front camera and the Knight's plume.
            VStack(spacing: letters * -0.3) {
                ForEach(Array(Prologue.words.enumerated()), id: \.offset) { i, word in
                    Text(word.text)
                        // Each word lands bigger than the last.
                        .font(Theme.Fonts.display(letters * (1.1 + 0.15 * CGFloat(i))))
                        .foregroundStyle(i == 3 ? Theme.Palette.gold : Theme.Palette.parchment)
                        .opacity(show.clock >= word.time && show.isPrologue ? 1 : 0)
                }
            }
            .padding(.top, size.height * 0.068)

            Text("TAP TO SKIP")
                .font(Theme.Fonts.display(15))
                .opacity(show.isPrologue && show.clock >= 2 ? 0.5 : 0)
                .animation(.easeOut(duration: 0.4), value: show.clock >= 2)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, max(44, size.height * 0.05))
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(Theme.Palette.parchment)
        .shadow(color: .black, radius: 0, y: 2)
        // The scene is composed to the screen's size, so larger text settings
        // can't push the words onto the Knight.
        .dynamicTypeSize(.large)
        .frame(width: size.width, height: size.height, alignment: .top)
        .contentShape(Rectangle())
        .onTapGesture { show.skip() }
        .allowsHitTesting(show.isPrologue)
        // VoiceOver reads the story as one piece, and a double tap skips it.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.spokenStory)
        .accessibilityHint("Skips the prologue")
        .accessibilityAddTraits(.isButton)
        .accessibilityHidden(!show.isPrologue)
    }

    private static let spokenStory = (Prologue.lines.map { $0.text.replacingOccurrences(of: "\n", with: " ") }
                                      + [Prologue.words.map(\.text).joined(separator: " ")]).joined(separator: " ")
}

// MARK: - Light

/// White light over the scene: a glimmer on each of the four words, a full flash
/// at the slam, and a faint one on every big crash after that.
struct TitleFlash: View {
    let show: TitleShow

    private var hits: Int { Prologue.words.filter { $0.time <= show.clock }.count }

    var body: some View {
        // A number that changes with every hit is what sets the flash off.
        let count = hits + (show.hasSlammed ? 1 : 0) + show.crashes
        let peak = show.crashes > 0 ? 0.2 : show.hasSlammed ? 0.95 : 0.05 + 0.05 * Double(hits)
        Color.white
            .keyframeAnimator(initialValue: 0.0, trigger: count) { view, glow in
                view.opacity(glow)
            } keyframes: { _ in
                KeyframeTrack {
                    MoveKeyframe(peak)
                    CubicKeyframe(peak * 0.25, duration: 0.18)
                    CubicKeyframe(0, duration: 0.3)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// The night before the logo arrives. Each word's drum hit lifts it for a moment,
/// like lightning behind the Knight.
struct TitleNight: View {
    let show: TitleShow
    let still: Bool
    let height: CGFloat

    private static let ink = Color(red: 0.01, green: 0.01, blue: 0.05)

    var body: some View {
        let hits = Prologue.words.filter { $0.time <= show.clock }.count
        let lift = still ? 0 : 0.2 + 0.15 * Double(hits)
        ZStack(alignment: .bottom) {
            Self.ink
                .keyframeAnimator(initialValue: 0.5, trigger: hits) { view, dark in
                    view.opacity(dark)
                } keyframes: { _ in
                    KeyframeTrack {
                        MoveKeyframe(0.5 * (1 - lift))
                        CubicKeyframe(0.5, duration: 0.4)
                    }
                }
            // Until the forest and the cliff arrive there's no ground, so the
            // bottom of the picture sinks into the dark.
            LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: Self.ink, location: 0.85)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: height * 0.53)
                .opacity(show.clock >= 11 ? 0 : 1)
                .animation(.easeInOut(duration: 1), value: show.clock >= 11)
        }
        .opacity(show.hasSlammed ? 0 : 1)
        // Reduce Motion gets a dawn instead of a flash.
        .animation(still ? .easeOut(duration: 0.8) : nil, value: show.hasSlammed)
    }
}
