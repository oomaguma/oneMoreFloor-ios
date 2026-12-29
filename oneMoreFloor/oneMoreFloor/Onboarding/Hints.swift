// Hints.swift
// One-time coach hints that keep teaching after the scripted tutorial ends.
//
// The tutorial (Tutorial.swift) is a fixed sequence: strike → greed → at risk
// → first camp. But a lot of the game shows up *later*, at moments the
// tutorial can't schedule: the first heavy attack, the first time HP runs low,
// the first time there's banked gold to spend, the first death. Before this,
// none of those were ever explained. The heavy attack was the worst: STRIKE
// split into DODGE / STRIKE and tap-anywhere went dead, which reads as a
// frozen game.
//
// Each hint is a CoachBubble that shows the *first* time its moment happens
// (after the tutorial is done) and never again. It finishes either when the
// player does the thing it's teaching (best case) or taps GOT IT. Hints are
// stored per install, not per hero: you only need to learn DODGE once.

import SwiftUI

// MARK: - Hints

enum GameHint: String, CaseIterable {
    /// The first heavy telegraph: what DODGE and STRIKE-through mean.
    case dodge
    /// HP dropped low: REST (top of the screen) heals to full anytime.
    case lowHealth
    /// Banked gold could buy an upgrade, and the player has never bought one.
    case spendGold
    /// The class's signature ability is ready and has never been used.
    case ability
    /// The first boss is beaten, so AUTO just opened. This is its unlock moment.
    case autoBattle
    /// After the first death: the hero keeps climbing while you're away.
    case awayClimb

    /// UserDefaults key; read with @AppStorage(hint.storageKey) in views.
    var storageKey: String { "com.oneMoreFloor.hint.\(rawValue)" }

    var isSeen: Bool { UserDefaults.standard.bool(forKey: storageKey) }

    /// Marks the hint done (idempotent) and logs how it ended. `wasShown` is
    /// false when the player learned it on their own before the bubble ever
    /// appeared (e.g. found the ability button during the tutorial).
    func finish(byAction: Bool, wasShown: Bool) {
        guard !isSeen else { return }
        UserDefaults.standard.set(true, forKey: storageKey)
        Analytics.hintFinished(rawValue, byAction: byAction, wasShown: wasShown)
    }

    /// AUTO and "your hero climbs while you're away" used to share one hint,
    /// shown after the first death. This carries over what a player had seen
    /// when they update. It runs once: after that, awayClimb has a value.
    static func splitOldAutoHint(autoUnlocked: Bool, autoBattle: Bool,
                                 in defaults: UserDefaults = .standard) {
        guard defaults.object(forKey: GameHint.awayClimb.storageKey) == nil else { return }
        defaults.set(defaults.bool(forKey: GameHint.autoBattle.storageKey),
                     forKey: GameHint.awayClimb.storageKey)
        // AUTO already running needs no introduction. And someone it just locked
        // for should still get the moment it opens, even if they saw the old hint.
        if !autoUnlocked {
            defaults.set(false, forKey: GameHint.autoBattle.storageKey)
        } else if autoBattle {
            defaults.set(true, forKey: GameHint.autoBattle.storageKey)
        }
    }

    /// HP at or below this fraction of max counts as "low" for the REST hint.
    static let lowHealthFraction = 0.35

    /// Which hint (if any) should be on screen right now. Only one at a time,
    /// in order of urgency: an incoming heavy needs an answer *now*; low HP is
    /// next; the rest can wait for a calm moment. A pure function of game
    /// state + what's been seen, so it's unit-testable without any UI.
    static func current(tutorialDone: Bool,
                        seen: (GameHint) -> Bool,
                        incomingHeavy: Bool,
                        canTap: Bool,
                        autoBattle: Bool,
                        heroHpFraction: Double,
                        canAffordUpgrade: Bool,
                        hasBoughtUpgrade: Bool,
                        abilityReady: Bool,
                        hasFallenBefore: Bool,
                        autoUnlocked: Bool) -> GameHint? {
        // Nothing until the scripted tutorial is over (its own bubbles own the
        // screen until then), and nothing while AUTO is playing for you.
        guard tutorialDone, !autoBattle else { return nil }

        if incomingHeavy && !seen(.dodge) { return .dodge }
        // Everything below waits for a calm moment mid-fight (no telegraph,
        // no overlay, an enemy in front of you).
        guard canTap, !incomingHeavy else { return nil }
        if heroHpFraction <= lowHealthFraction && !seen(.lowHealth) { return .lowHealth }
        if canAffordUpgrade && !hasBoughtUpgrade && !seen(.spendGold) { return .spendGold }
        if abilityReady && !seen(.ability) { return .ability }
        // Never point at a switch that's still locked.
        if autoUnlocked && !seen(.autoBattle) { return .autoBattle }
        if hasFallenBefore && !seen(.awayClimb) { return .awayClimb }
        return nil
    }
}

// MARK: - Game helpers for hints

extension DungeonGame {
    /// True when banked gold covers at least one unlocked upgrade right now.
    var canAffordAnyUpgrade: Bool {
        upgrades.contains { upgrade in
            let unlocked = upgrade.unlockFloor == 0 || deepestFloorEver >= upgrade.unlockFloor
            return unlocked && gold >= effectiveCost(for: upgrade)
        }
    }

    /// Any run upgrade bought on this hero (a returning player who already
    /// upgrades never needs the SPEND YOUR GOLD hint).
    var hasBoughtAnyUpgrade: Bool {
        upgrades.contains { $0.level > 0 }
    }
}
