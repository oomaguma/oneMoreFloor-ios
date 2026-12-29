//
//  CampPotTests.swift
//  oneMoreFloorTests
//
//  Doubling the pot at camp: by itself for Remove Ads owners, once per camp,
//  and never twice by quitting and coming back.
//
//  The camps here are earned the real way, by a boss falling in tick(), so the
//  tests also notice if that moment ever stops opening one.
//

import Testing
import Foundation
@testable import oneMoreFloor

@MainActor struct CampPotTests {

    // MARK: - Helpers

    private let saveKey = "dungeonSave_v2"

    private func newGame(_ defaults: UserDefaults, removeAds: Bool) -> DungeonGame {
        defaults.set(removeAds, forKey: StoreManager.removeAdsID)
        return DungeonGame(character: CharacterClass.all[0], defaults: defaults)
    }

    /// Fell the boss on `floor` with `pot` already at risk. Returns what the pot
    /// should hold before any doubling: the old pot plus the boss's own gold.
    private func beatBoss(on floor: Int, pot: Int, in game: DungeonGame) throws -> Int {
        game.currentFloor = floor
        game.atRiskGold   = pot
        game.heroHp       = game.heroMaxHp
        game.heroAtk      = 1_000_000   // one hit is all it takes
        game.autoBattle   = true        // otherwise tick() waits for a tap
        game.immediateSpawn()
        game.tick()
        let victory = try #require(game.pendingBossVictory)
        #expect(game.pendingRestSite)
        return pot + victory.goldEarned
    }

    /// Change the save on disk the way an older version, or a clock, would have.
    private func editSave(in defaults: UserDefaults, _ change: (inout [String: Any]) -> Void) throws {
        let data = try #require(defaults.data(forKey: saveKey))
        var save = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        change(&save)
        defaults.set(try JSONSerialization.data(withJSONObject: save), forKey: saveKey)
    }

    // MARK: - Once per camp

    @Test func removeAdsDoublesThePotWhenCampOpens() throws {
        let game = newGame(scratchDefaults(), removeAds: true)
        let plain = try beatBoss(on: 10, pot: 500, in: game)
        #expect(game.atRiskGold == plain * 2)
        #expect(game.isCampPotDoubled)

        // REST banks all of it.
        let banked = game.gold
        game.rest()
        #expect(game.gold == banked + plain * 2)
        #expect(game.atRiskGold == 0)
    }

    @Test func withoutRemoveAdsThePotWaitsForTheAd() throws {
        let game = newGame(scratchDefaults(), removeAds: false)
        let plain = try beatBoss(on: 10, pot: 500, in: game)
        #expect(game.atRiskGold == plain)
        #expect(!game.isCampPotDoubled)

        game.doubleCampPot()   // the ad's reward...
        game.doubleCampPot()   // ...which only counts once
        #expect(game.atRiskGold == plain * 2)
    }

    // MARK: - DESCEND

    @Test func descendingKeepsTheDoubleAndTheNextCampDoublesAgain() throws {
        let game = newGame(scratchDefaults(), removeAds: true)
        let first = try beatBoss(on: 10, pot: 500, in: game)
        game.descendPastRestSite()
        #expect(game.atRiskGold == first * 2)

        // Between camps there is nothing to double.
        game.doubleCampPot()
        #expect(game.atRiskGold == first * 2)

        game.dismissBossVictory()
        let second = try beatBoss(on: 20, pot: game.atRiskGold, in: game)
        #expect(game.atRiskGold == second * 2)
    }

    // MARK: - Quitting and coming back

    @Test(arguments: [true, false])
    func reopeningAtCampCannotDoubleTwice(removeAds: Bool) throws {
        let defaults = scratchDefaults(test: "reopening-\(removeAds)")
        let game = newGame(defaults, removeAds: removeAds)
        let plain = try beatBoss(on: 10, pot: 500, in: game)
        game.doubleCampPot()   // the ad; for owners it's already done
        game.save()

        let relaunched = DungeonGame(character: CharacterClass.all[0], defaults: defaults)
        _ = relaunched.handleForeground()
        #expect(relaunched.pendingRestSite)
        #expect(relaunched.isCampPotDoubled)
        relaunched.doubleCampPot()
        #expect(relaunched.atRiskGold == plain * 2)
    }

    /// Away for longer, the hero makes camp alone and banks the pot. For owners
    /// that's the doubled one now, even if they never touched the screen.
    @Test func leavingAtCampBanksTheDoubledPot() throws {
        let defaults = scratchDefaults()
        let game = newGame(defaults, removeAds: true)
        let plain = try beatBoss(on: 10, pot: 500, in: game)
        let banked = game.gold
        game.save()
        try editSave(in: defaults) { save in
            save["savedAt"] = (save["savedAt"] as? Double ?? 0) - 60
        }

        let earned = game.handleForeground()?.goldEarned ?? 0
        #expect(game.gold == banked + plain * 2 + earned)
    }

    // MARK: - Old saves

    /// A save from before this existed, made while standing at camp. It has to
    /// load whole, untouched, with the double still on offer.
    @Test func anOlderSaveAtCampStillLoads() throws {
        let defaults = scratchDefaults()
        let game = newGame(defaults, removeAds: true)
        game.gold = 100
        game.currentFloor = 11
        game.atRiskGold = 500
        game.pendingRestSite = true
        game.save()
        try editSave(in: defaults) { save in
            #expect(save.removeValue(forKey: "isCampPotDoubled") != nil)
        }

        let updated = DungeonGame(character: CharacterClass.all[0], defaults: defaults)
        _ = updated.handleForeground()
        #expect(updated.gold == 100)
        #expect(updated.currentFloor == 11)
        #expect(updated.pendingRestSite)
        #expect(updated.atRiskGold == 500)
        #expect(!updated.isCampPotDoubled)

        updated.doubleCampPot()
        #expect(updated.atRiskGold == 1000)
    }

    // MARK: - A pot that never stops growing

    @Test func endlessDoublingNeverOverflows() {
        let game = newGame(scratchDefaults(), removeAds: true)
        game.atRiskGold = 500
        for _ in 0..<200 {
            game.openCamp()
            game.descendPastRestSite()
        }
        #expect(game.atRiskGold == DungeonGame.potDoublingCeiling)
    }
}
