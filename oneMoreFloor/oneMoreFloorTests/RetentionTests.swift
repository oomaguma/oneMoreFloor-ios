//
//  RetentionTests.swift
//  oneMoreFloorTests
//
//  The first-session / day-1 retention pass: the one-time hints, the softer
//  first boss, the guaranteed tutorial weapon, the daily supply crate, the
//  "new quests in…" countdown and the shared offline window. These are the
//  rules a new player's first few minutes lean on, so a silent regression
//  here (a hint that never shows, a crate that can be claimed twice, a first
//  boss that's suddenly full strength) costs retention without crashing.
//
//  Everything tested here is a pure function or a value on a fresh
//  DungeonGame, so nothing touches the simulator's real save.
//

import Foundation
import Testing
@testable import oneMoreFloor

struct RetentionTests {

    // MARK: - Hint picking

    /// A calm, mid-fight moment after the tutorial with nothing seen yet.
    /// Each test changes only what it's about.
    private func pick(tutorialDone: Bool = true,
                      seen: Set<GameHint> = [],
                      incomingHeavy: Bool = false,
                      canTap: Bool = true,
                      autoBattle: Bool = false,
                      hp: Double = 1.0,
                      canAfford: Bool = false,
                      bought: Bool = false,
                      abilityReady: Bool = false,
                      fallen: Bool = false,
                      autoUnlocked: Bool = false) -> GameHint? {
        GameHint.current(tutorialDone: tutorialDone, seen: { seen.contains($0) },
                         incomingHeavy: incomingHeavy, canTap: canTap, autoBattle: autoBattle,
                         heroHpFraction: hp, canAffordUpgrade: canAfford,
                         hasBoughtUpgrade: bought, abilityReady: abilityReady,
                         hasFallenBefore: fallen, autoUnlocked: autoUnlocked)
    }

    @Test func noHintsDuringTheTutorialOrOnAuto() {
        #expect(pick(tutorialDone: false, incomingHeavy: true) == nil)
        #expect(pick(autoBattle: true, hp: 0.1) == nil)
    }

    @Test func anIncomingHeavyBeatsEverythingElse() {
        #expect(pick(incomingHeavy: true, canTap: true, hp: 0.1, canAfford: true) == .dodge)
    }

    @Test func calmHintsWaitForACalmMoment() {
        // Low HP, but the fight isn't tappable (overlay, fade, between enemies).
        #expect(pick(canTap: false, hp: 0.1) == nil)
        // A heavy the player has already learned still blocks the calm hints.
        #expect(pick(seen: [.dodge], incomingHeavy: true, hp: 0.1) == nil)
    }

    @Test func calmHintsComeInPriorityOrder() {
        // Every moment at once. Finishing the hint on screen brings up the next.
        func next(seen: Set<GameHint>) -> GameHint? {
            pick(seen: seen, hp: 0.2, canAfford: true, abilityReady: true, fallen: true, autoUnlocked: true)
        }
        #expect(next(seen: []) == .lowHealth)
        #expect(next(seen: [.lowHealth]) == .spendGold)
        #expect(next(seen: [.lowHealth, .spendGold]) == .ability)
        #expect(next(seen: [.lowHealth, .spendGold, .ability]) == .autoBattle)
        #expect(next(seen: [.lowHealth, .spendGold, .ability, .autoBattle]) == .awayClimb)
        #expect(next(seen: Set(GameHint.allCases)) == nil)
    }

    @Test func lowHealthTriggersAtTheThreshold() {
        #expect(pick(hp: GameHint.lowHealthFraction) == .lowHealth)
        #expect(pick(hp: GameHint.lowHealthFraction + 0.01) == nil)
    }

    @Test func spendGoldSkipsPlayersWhoAlreadyUpgrade() {
        #expect(pick(canAfford: true, bought: true) == nil)
        #expect(pick(canAfford: false) == nil)
    }

    @Test func theAutoHintWaitsUntilAutoIsUnlocked() {
        // Falling isn't enough: it would point at a locked switch.
        #expect(pick(fallen: true) != .autoBattle)
        #expect(pick(autoUnlocked: true) == .autoBattle)
    }

    @Test func theAwayHintWaitsForAFirstDeath() {
        #expect(pick(fallen: false) == nil)
        #expect(pick(fallen: true) == .awayClimb)
    }

    // MARK: - Hint helpers on the game

    @Test func aFreshHeroCanAffordTheFirstUpgradeOnlyWithGold() {
        let game = DungeonGame(character: CharacterClass.all[0], defaults: scratchDefaults())
        game.gold = 0
        #expect(!game.canAffordAnyUpgrade)
        game.gold = 3   // Sharpen Blade, level 1
        #expect(game.canAffordAnyUpgrade)
    }

    @Test func lockedUpgradesDontCountAsAffordable() {
        let game = DungeonGame(character: CharacterClass.all[0], defaults: scratchDefaults())
        game.deepestFloorEver = 1
        // Enough for Fortify Body (locked until floor 11) but not the
        // unlocked ones after they're levelled up past it.
        for i in game.upgrades.indices where game.upgrades[i].unlockFloor == 0 {
            game.upgrades[i].level = 10
        }
        game.gold = 5
        #expect(!game.canAffordAnyUpgrade)
    }

    // MARK: - Heavies during the tutorial

    @Test func heaviesWaitForTheTutorialToFinish() {
        #expect(!DungeonGame.heaviesAllowed(tutorialStep: .strike))
        #expect(!DungeonGame.heaviesAllowed(tutorialStep: .firstCamp))
        #expect(DungeonGame.heaviesAllowed(tutorialStep: .done))
    }

    // MARK: - First-boss grace

    @Test func graceAppliesOnlyToTheFirstBossUntilItFalls() {
        #expect(DungeonGame.appliesFirstBossGrace(floor: 10, deepestFloorEver: 10))
        // Beaten once (reached 11): never again, even back on floor 10.
        #expect(!DungeonGame.appliesFirstBossGrace(floor: 10, deepestFloorEver: 11))
        // Later bosses are always full strength.
        #expect(!DungeonGame.appliesFirstBossGrace(floor: 20, deepestFloorEver: 20))
        #expect(DungeonGame.firstBossHpScale < 1.0)
    }

    // MARK: - Tutorial drop

    @Test func theTutorialDropIsAlwaysARareWeapon() {
        for _ in 0..<50 {
            let item = EquipmentDrop.tutorialWeapon(floor: 3)
            #expect(item.slot == .weapon)
            #expect(item.rarity == .rare)
            // Big enough to feel: a Soldier starts on 9 ATK.
            #expect(item.atkBonus >= 6)
        }
    }

    // MARK: - Daily supply crate

    @Test func theCrateIsClaimableOncePerDay() {
        #expect(DungeonGame.canClaimSupplyCrate(lastClaimedDay: nil, today: "2026-12-11"))
        #expect(!DungeonGame.canClaimSupplyCrate(lastClaimedDay: "2026-12-11", today: "2026-12-11"))
        #expect(DungeonGame.canClaimSupplyCrate(lastClaimedDay: "2026-12-11", today: "2026-12-12"))
        // Missing days costs nothing: no streak, the next crate is just there.
        #expect(DungeonGame.canClaimSupplyCrate(lastClaimedDay: "2026-11-01", today: "2026-12-12"))
    }

    @Test func theCrateGrowsWithDepth() {
        let fresh = DungeonGame.supplyCrateGold(deepestFloorEver: 1)
        #expect(fresh >= 30)   // buys a new player's first few upgrades
        #expect(DungeonGame.supplyCrateGold(deepestFloorEver: 0) == fresh)
        #expect(DungeonGame.supplyCrateGold(deepestFloorEver: 50) > fresh)
    }

    @Test func theCrateCanBeDoubledOnceAfterOpeningIt() {
        let today = "2026-12-18"
        // Not before it's opened today (yesterday's claim doesn't count).
        #expect(!DungeonGame.canDoubleSupplyCrate(claimedDay: nil, doubledDay: nil, today: today))
        #expect(!DungeonGame.canDoubleSupplyCrate(claimedDay: "2026-12-17", doubledDay: nil, today: today))
        // Opened today, not doubled yet: offer the ad.
        #expect(DungeonGame.canDoubleSupplyCrate(claimedDay: today, doubledDay: nil, today: today))
        #expect(DungeonGame.canDoubleSupplyCrate(claimedDay: today, doubledDay: "2026-12-17", today: today))
        // Already doubled today: once is the limit.
        #expect(!DungeonGame.canDoubleSupplyCrate(claimedDay: today, doubledDay: today, today: today))
    }

    // MARK: - Quest reset countdown

    @Test func countdownToMidnight() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        func at(_ h: Int, _ m: Int) -> Date {
            cal.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: h, minute: m))!
        }
        #expect(QuestsTabView.timeUntilMidnight(from: at(18, 48), calendar: cal) == "5h 12m")
        #expect(QuestsTabView.timeUntilMidnight(from: at(23, 50), calendar: cal) == "10m")
        #expect(QuestsTabView.timeUntilMidnight(from: at(0, 0), calendar: cal) == "24h 0m")
    }

    // MARK: - Offline window

    @Test func offlineWindowIsFourHoursOrADayWithNightWatch() {
        #expect(DungeonGame.offlineCapSeconds(nightWatch: false) == 4 * 3600)
        #expect(DungeonGame.offlineCapSeconds(nightWatch: true) == 24 * 3600)
    }
}
