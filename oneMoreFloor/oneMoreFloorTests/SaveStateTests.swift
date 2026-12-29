//
//  SaveStateTests.swift
//  oneMoreFloorTests
//
//  Mid-decision state must survive the app closing: a rest-site choice can't
//  be skipped by quitting, a raid can't be escaped by quitting, and a death
//  can't be dodged by quitting. Also covers how long the hero climbs while away.
//
//  These go through the real save()/handleForeground() path. Each test saves
//  into its own scratchDefaults(), so they can run in parallel and never
//  touch the simulator's real save.
//

import Testing
import Foundation
@testable import oneMoreFloor

struct SaveStateTests {

    // MARK: - Helpers

    /// A new game instance on `defaults`. A second one on the same defaults
    /// is what a relaunch looks like: it finds the first one's save.
    private func freshGame(_ defaults: UserDefaults) -> DungeonGame {
        DungeonGame(character: CharacterClass.all[0], defaults: defaults)
    }

    /// A game mid-raid with something on the line, saved to disk.
    private func savedMidRaid(_ defaults: UserDefaults) -> DungeonGame {
        let game = freshGame(defaults)
        game.currentFloor = 10
        game.atRiskGold = 80
        game.activeEffects = [ActiveEffect(name: "War Surge", icon: "💥",
                                           isBlessing: true, splashDamagePercent: 0.40)]
        game.launchRaid()
        game.save()
        return game
    }

    // MARK: - Raids

    @Test func closingTheAppMidRaidCountsAsALoss() {
        let defaults = scratchDefaults()
        _ = savedMidRaid(defaults)

        // A brand-new game instance = a fresh launch after the app was closed.
        let relaunched = freshGame(defaults)
        _ = relaunched.handleForeground()

        #expect(relaunched.isRaidActive == false)
        #expect(relaunched.atRiskGold == 0)
        #expect(relaunched.activeEffects.isEmpty)
        #expect(relaunched.abandonedRaid == DungeonGame.AbandonedRaid(blessingsLost: 1, goldLost: 80))
        // The alert explains it — no raid result screen should be left up.
        #expect(relaunched.raidOutcome == nil)
    }

    @Test func backgroundingMidRaidKeepsTheRaidGoing() {
        // Same instance coming back = the app was only backgrounded.
        let game = savedMidRaid(scratchDefaults())
        _ = game.handleForeground()

        #expect(game.isRaidActive == true)
        #expect(game.atRiskGold == 80)
        #expect(game.abandonedRaid == nil)
    }

    // MARK: - Rest sites

    @Test func restSiteChoiceSurvivesARelaunch() {
        let defaults = scratchDefaults()
        let game = freshGame(defaults)
        game.pendingRestSite = true
        game.save()

        let relaunched = freshGame(defaults)
        _ = relaunched.handleForeground()
        #expect(relaunched.pendingRestSite == true)
    }

    // MARK: - Dying, then leaving the app

    /// Rewind the save's clock, so the next handleForeground() believes the
    /// app has been closed for that long. JSONEncoder writes a Date as plain
    /// seconds, so shifting it is one subtraction.
    private func pretendAway(_ seconds: TimeInterval, in defaults: UserDefaults) throws {
        let key  = "dungeonSave_v2"
        let data = try #require(defaults.data(forKey: key))
        var save = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let savedAt = try #require(save["savedAt"] as? Double)
        save["savedAt"] = savedAt - seconds
        defaults.set(try JSONSerialization.data(withJSONObject: save), forKey: key)
    }

    private func setLevel(_ level: Int, of id: String, in game: DungeonGame) throws {
        let index = try #require(game.prestigeUpgrades.firstIndex { $0.id == id })
        game.prestigeUpgrades[index].level = level
    }

    /// A hero who just died on floor 27 with 500 gold unbanked.
    private func fallenGame(_ defaults: UserDefaults) -> DungeonGame {
        let game = freshGame(defaults)
        game.gold = 100
        game.currentFloor = 27
        game.atRiskGold = 500
        game.greedMultiplier = 3.0
        game.heroHp = 0
        game.isGameOver = true
        return game
    }

    @Test func leavingAfterADeathDoesNotBankThePot() throws {
        let defaults = scratchDefaults()
        let game = fallenGame(defaults)
        game.save()
        try pretendAway(60, in: defaults)

        #expect(game.handleForeground() == nil)
        #expect(game.gold == 100)
        // The game-over screen is exactly as it was: revive still saves the
        // pot at its old greed, restart still loses it.
        #expect(game.isGameOver)
        #expect(game.atRiskGold == 500)
        #expect(game.greedMultiplier == 3.0)
        #expect(game.currentFloor == 27)
    }

    @Test func relaunchingAfterADeathDoesNotBankThePot() throws {
        let defaults = scratchDefaults()
        fallenGame(defaults).save()
        try pretendAway(3600, in: defaults)

        let relaunched = freshGame(defaults)
        _ = relaunched.handleForeground()
        #expect(relaunched.gold == 100)
        #expect(relaunched.isGameOver)
        #expect(relaunched.atRiskGold == 500)
    }

    /// The killing blow lands one turn before the game-over screen appears.
    /// Leaving inside that gap has to count as a death too.
    @Test func leavingBetweenTheKillingBlowAndGameOverIsStillADeath() throws {
        let defaults = scratchDefaults()
        let game = fallenGame(defaults)
        game.isGameOver = false
        game.save()
        try pretendAway(60, in: defaults)

        _ = game.handleForeground()
        #expect(game.gold == 100)
        #expect(game.isGameOver)
        #expect(game.atRiskGold == 500)
    }

    /// Undying Will farms on after a death, but the death still costs the pot,
    /// minus Soul Anchor's share, and is remembered in the Hall of the Fallen.
    @Test func undyingWillAcceptsTheDeathBeforeFarmingOn() throws {
        let defaults = scratchDefaults()
        let game = fallenGame(defaults)
        try setLevel(1, of: "autorestart", in: game)
        try setLevel(1, of: "soulanchor", in: game)   // keeps 15%: 75 of 500
        game.save()
        try pretendAway(3600, in: defaults)

        let summary = try #require(game.handleForeground())
        #expect(summary.goldEarned > 0)
        #expect(game.gold == 100 + 75 + summary.goldEarned)
        #expect(game.atRiskGold == 0)
        #expect(!game.isGameOver)
        #expect(game.fallenHeroes.first?.floor == 27)
        #expect(game.fallenHeroes.first?.goldLost == 425)
    }

    /// Tapping a Second Wind ad can open the App Store. Undying Will must not
    /// restart the run while the player is still earning that revive.
    @Test func aSecondWindAdOnScreenKeepsTheDeathOpen() throws {
        let defaults = scratchDefaults()
        let game = fallenGame(defaults)
        try setLevel(1, of: "autorestart", in: game)
        game.save()
        try pretendAway(60, in: defaults)

        #expect(game.handleForeground(adIsShowing: true) == nil)
        #expect(game.isGameOver)
        #expect(game.atRiskGold == 500)
        #expect(game.gold == 100)
    }

    /// A Phoenix Charm still works in that one-turn gap: the hero lives, so
    /// this is an ordinary trip away and the pot is banked.
    @Test func aPhoenixCharmStillSavesAHeroInThatGap() throws {
        let defaults = scratchDefaults()
        let game = fallenGame(defaults)
        game.isGameOver = false
        game.usableItems = [UsableItem(id: UUID(), name: "Phoenix Charm", icon: "🔮", kind: .revive)]
        game.save()
        try pretendAway(11, in: defaults)

        let earned = game.handleForeground()?.goldEarned ?? 0
        #expect(game.usableItems.isEmpty)
        #expect(game.gold == 600 + earned)
    }

    /// What was earned while away is on disk before anything else can happen.
    @Test func awayEarningsAreSavedStraightAway() throws {
        let defaults = scratchDefaults()
        let game = freshGame(defaults)
        game.save()
        try pretendAway(3600, in: defaults)
        _ = game.handleForeground()

        let relaunched = freshGame(defaults)
        _ = relaunched.handleForeground()
        #expect(game.gold > 0)
        #expect(relaunched.gold == game.gold)
    }

    /// The other side of the rule: a living hero still makes camp.
    @Test func leavingAliveStillBanksThePot() throws {
        let defaults = scratchDefaults()
        let game = freshGame(defaults)
        game.gold = 100
        game.atRiskGold = 500
        game.save()
        try pretendAway(60, in: defaults)

        let earned = game.handleForeground()?.goldEarned ?? 0
        #expect(game.gold == 600 + earned)
        #expect(game.atRiskGold == 0)
    }

    // MARK: - How long the hero climbs while away

    /// An unbeatable hero at top speed clears a floor every 3 turns, so floors
    /// cleared show exactly how much time was really played out. It is also
    /// the most work a catch-up can ever be, so it prints how long that took.
    private func floorsClimbed(nightWatch: Bool, awayHours: Double, defaults: UserDefaults) throws -> Int {
        defaults.set(nightWatch, forKey: "com.oneMoreFloor.nightWatch")
        let game = freshGame(defaults)
        game.heroMaxHp = 1_000_000_000_000
        game.heroHp    = 1_000_000_000_000
        game.heroAtk   = 1_000_000_000_000
        try setLevel(3, of: "speed", in: game)
        let run = try #require(game.upgrades.firstIndex { $0.id == "speed" })
        game.upgrades[run].level = 10
        #expect(game.tickInterval == 0.30)
        game.save()
        try pretendAway(awayHours * 3600, in: defaults)

        let start = ContinuousClock.now
        let summary = try #require(game.handleForeground())
        print("CATCHUP \(awayHours)h: \(ContinuousClock.now - start), \(summary.floorsCleared) floors")
        let estimateStart = ContinuousClock.now
        _ = game.estimatedSecondsUntilFirstDeath()
        print("ESTIMATE: \(ContinuousClock.now - estimateStart)")
        return summary.floorsCleared
    }

    @Test func nightWatchPlaysOutAllTwentyFourHours() throws {
        let floors = try floorsClimbed(nightWatch: true, awayHours: 24, defaults: scratchDefaults())
        // 24 h at 0.30 s a turn is 288,000 turns, 3 to a floor.
        #expect(abs(floors - 96_000) <= 1)
    }

    @Test func nightWatchStopsAtTwentyFourHours() throws {
        let floors = try floorsClimbed(nightWatch: true, awayHours: 72, defaults: scratchDefaults())
        #expect(abs(floors - 96_000) <= 1)
    }

    @Test func withoutNightWatchTheClimbStillStopsAtFourHours() throws {
        let floors = try floorsClimbed(nightWatch: false, awayHours: 24, defaults: scratchDefaults())
        #expect(abs(floors - 16_000) <= 1)
    }
}
