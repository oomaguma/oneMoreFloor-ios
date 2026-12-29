//
//  AutoUnlockTests.swift
//  oneMoreFloorTests
//
//  AUTO opens when the first boss falls, once per player. It's worked out from
//  the best floor ever, so these check the two ways that could go wrong: someone
//  who earned it losing it again, and progress while away starting to depend on it.
//

import Foundation
import Testing
@testable import oneMoreFloor

struct AutoUnlockTests {

    private func freshGame(_ defaults: UserDefaults) -> DungeonGame {
        DungeonGame(character: CharacterClass.all[0], defaults: defaults)
    }

    /// Change the save on disk, the way an older version or a clock would have.
    private func editSave(in defaults: UserDefaults, _ change: (inout [String: Any]) throws -> Void) throws {
        let key  = "dungeonSave_v2"
        let data = try #require(defaults.data(forKey: key))
        var save = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        try change(&save)
        defaults.set(try JSONSerialization.data(withJSONObject: save), forKey: key)
    }

    // MARK: - Earning it

    @Test func autoOpensOnceTheFirstBossIsBeaten() {
        let game = freshGame(scratchDefaults())
        #expect(!game.isAutoUnlocked)
        game.deepestFloorEver = 10          // standing in front of the boss
        #expect(!game.isAutoUnlocked)
        game.deepestFloorEver = 11          // past it
        #expect(game.isAutoUnlocked)
    }

    /// The real fight, not just the number: strike the floor-10 boss down.
    @Test func beatingTheBossByHandOpensIt() {
        let game = freshGame(scratchDefaults())
        game.currentFloor     = 10
        game.deepestFloorEver = 10
        game.immediateSpawn()
        game.heroHp    = 1_000_000          // this is about the win, not the odds
        game.heroMaxHp = 1_000_000
        game.heroAtk   = 1_000_000
        for _ in 0..<50 where !game.isAutoUnlocked { game.playerStrike() }
        #expect(game.currentFloor == 11)
        #expect(game.isAutoUnlocked)
    }

    // MARK: - Keeping it

    @Test func aNewHeroKeepsIt() {
        let game = freshGame(scratchDefaults())
        game.deepestFloorEver = 11
        game.changeCharacter(to: CharacterClass.all[1])
        #expect(game.currentFloor == 1)
        #expect(game.isAutoUnlocked)
    }

    @Test func aFallKeepsIt() {
        let game = freshGame(scratchDefaults())
        game.currentFloor     = 12
        game.deepestFloorEver = 12
        game.isGameOver       = true
        game.restart()
        #expect(game.isAutoUnlocked)
    }

    // MARK: - Older saves

    /// The first saves had none of the fields added since. All that counts is
    /// the best floor, and every save ever written has that one.
    @Test(arguments: [(best: 10, unlocked: false), (best: 11, unlocked: true), (best: 34, unlocked: true)])
    func anOlderSaveUnlocksByItsBestFloor(best: Int, unlocked: Bool) throws {
        let defaults = scratchDefaults()
        freshGame(defaults).save()
        try editSave(in: defaults) { save in
            // A new run on floor 3: where the hero is now doesn't matter.
            save["currentFloor"]     = 3
            save["deepestFloorEver"] = best
            for newer in ["runMode", "vault", "runFalls", "isCampPotDoubled", "horde",
                          "nextEnemyFloor", "usesCarriedPower"] {
                save.removeValue(forKey: newer)
            }
        }
        let relaunched = freshGame(defaults)
        _ = relaunched.handleForeground()
        #expect(relaunched.deepestFloorEver >= best)   // proves the save really loaded
        #expect(relaunched.isAutoUnlocked == unlocked)
    }

    // MARK: - While away

    /// The climb while away belongs to everyone, locked or not.
    @Test func aHeroStillClimbsWhileAwayWithAutoLocked() throws {
        let defaults = scratchDefaults()
        let game = freshGame(defaults)
        game.save()
        try editSave(in: defaults) { save in
            let savedAt = try #require(save["savedAt"] as? Double)
            save["savedAt"] = savedAt - 3600
        }
        #expect(!game.isAutoUnlocked)
        let summary = try #require(game.handleForeground())
        #expect(summary.floorsCleared > 0)
    }

    // MARK: - The old hint, split in two

    /// What counts as seen after the update: the AUTO hint, then the away hint.
    private func splitHints(in defaults: UserDefaults, sawOldHint: Bool, unlocked: Bool, autoOn: Bool = false) -> [Bool] {
        defaults.set(sawOldHint, forKey: GameHint.autoBattle.storageKey)
        GameHint.splitOldAutoHint(autoUnlocked: unlocked, autoBattle: autoOn, in: defaults)
        return [GameHint.autoBattle, .awayClimb].map { defaults.bool(forKey: $0.storageKey) }
    }

    @Test func playersWhoSawTheOldHintArentToldAgain() {
        #expect(splitHints(in: scratchDefaults(), sawOldHint: true, unlocked: true) == [true, true])
    }

    @Test func aPlayerItLocksForStillGetsTheUnlockMoment() {
        #expect(splitHints(in: scratchDefaults(), sawOldHint: true, unlocked: false) == [false, true])
    }

    @Test func autoAlreadyRunningNeedsNoIntroduction() {
        #expect(splitHints(in: scratchDefaults(), sawOldHint: false, unlocked: true, autoOn: true) == [true, false])
    }

    @Test func theSplitHappensOnlyOnce() {
        let defaults = scratchDefaults()
        GameHint.splitOldAutoHint(autoUnlocked: false, autoBattle: false, in: defaults)
        // Later: AUTO opened and its moment was seen. A relaunch must not undo that.
        defaults.set(true, forKey: GameHint.autoBattle.storageKey)
        GameHint.splitOldAutoHint(autoUnlocked: false, autoBattle: false, in: defaults)
        #expect(defaults.bool(forKey: GameHint.autoBattle.storageKey))
    }
}
