// HoldToBuy.swift
// Press and hold a buy button to keep buying, faster and faster.
//
// Three pieces, smallest first:
//   • HoldPace          — how long to wait before each purchase (just numbers).
//   • HoldRepeater      — the engine: waits, buys, waits a little less, buys…
//   • HoldToBuyButton   — a chunky button that starts the engine when a finger
//                         settles on it and stops it when the finger leaves.
//
// Pacing and engine know nothing about gold or SwiftUI, so HoldToBuyTests can
// check them without a screen or a stopwatch.

import SwiftUI

// MARK: - Pace

enum HoldPace {
    /// How long a finger must rest before buying starts. Shorter, and a slow
    /// tap would buy two levels; longer, and the hold feels broken.
    static let delayBeforeFirst = 0.40

    /// The slowest and fastest gaps between two purchases, in seconds.
    static let slowest = 0.22
    static let fastest = 0.05

    /// Each gap is 10% shorter than the one before. The first few purchases
    /// are slow enough to count (so it's easy to stop at "two more"), and
    /// about three seconds in it's running flat out at 20 a second.
    static func gap(afterBuying count: Int) -> Double {
        max(fastest, slowest * pow(0.9, Double(max(0, count - 1))))
    }

    /// Sound and haptics run on their own slower clock. At 20 purchases a
    /// second, one buzz each would blur into a single long rattle.
    static let feedbackGap = 0.12
}

// MARK: - Engine

/// Runs one hold from start to finish. `stop()` can safely be called more than
/// once: the finger lifting, the button going gray and the screen closing can
/// all arrive for the same hold, and only the first one counts.
@MainActor
final class HoldRepeater {
    /// How to wait. Tests pass one that returns at once.
    private let sleep: (Double) async throws -> Void
    private var task: Task<Void, Never>?
    private var bought = 0
    private var onFinish: ((Int) -> Void)?

    /// True once this press has bought something. The button reads it to know
    /// that the finger lifting is the end of a hold, not a tap.
    private(set) var didRepeat = false

    init(sleep: @escaping (Double) async throws -> Void = { try await Task.sleep(for: .seconds($0)) }) {
        self.sleep = sleep
    }

    /// - buyOne: buys a single level; false means "can't", which ends the hold.
    /// - onFinish: called once with the total, and only if anything was bought.
    func start(buyOne: @escaping () -> Bool, onFinish: @escaping (Int) -> Void) {
        stop()
        didRepeat = false
        self.onFinish = onFinish
        task = Task { [weak self, sleep] in
            var wait = HoldPace.delayBeforeFirst
            while true {
                // A cancelled sleep throws, so a released finger never gets
                // one last purchase it didn't ask for.
                do { try await sleep(wait) } catch { return }
                guard !Task.isCancelled, let self else { return }
                guard buyOne() else { self.stop(); return }
                self.bought += 1
                self.didRepeat = true
                wait = HoldPace.gap(afterBuying: self.bought)
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
        // Empty the counters *before* reporting, so a second stop() finds
        // nothing left to report.
        let total = bought
        let finish = onFinish
        bought = 0
        onFinish = nil
        if total > 0 { finish?(total) }
    }

    /// Asks "was that the end of a hold?" and forgets the answer, so each hold
    /// swallows only its own release.
    func consumeHold() -> Bool {
        defer { didRepeat = false }
        return didRepeat
    }
}

// MARK: - Button

/// Why a real Button and not a long-press gesture: inside a ScrollView, a
/// Button already knows the difference between a press and the start of a
/// scroll, and already lets go when the finger slides off. We only listen to
/// its pressed state, so all of that comes for free, VoiceOver included.
struct HoldToBuyButton<Label: View>: View {
    let style: ChunkyButtonStyle
    /// A quick tap.
    let onTap: () -> Void
    /// One purchase during a hold; false when there's nothing more to buy.
    let onHoldStep: () -> Bool
    /// The hold is over, and this is how many it bought.
    let onHoldEnd: (Int) -> Void
    @ViewBuilder let label: Label

    @State private var repeater = HoldRepeater()

    var body: some View {
        Button {
            // Lifting the finger after a hold also counts as a tap to SwiftUI.
            // Without this check every hold would buy one level too many.
            if repeater.consumeHold() { return }
            onTap()
        } label: {
            label
        }
        .buttonStyle(PressReportingStyle(base: style) { isPressed in
            if isPressed {
                repeater.start(buyOne: onHoldStep, onFinish: onHoldEnd)
            } else {
                repeater.stop()
            }
        })
        .onDisappear { repeater.stop() }
    }
}

/// Looks exactly like ChunkyButtonStyle, and also says when it's pressed.
private struct PressReportingStyle: ButtonStyle {
    let base: ChunkyButtonStyle
    let onPressChange: (Bool) -> Void

    func makeBody(configuration: Configuration) -> some View {
        base.makeBody(configuration: configuration)
            .onChange(of: configuration.isPressed) { _, isPressed in
                onPressChange(isPressed)
            }
    }
}
