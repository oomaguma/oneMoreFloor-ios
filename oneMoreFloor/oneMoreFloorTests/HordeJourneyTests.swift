//
//  HordeJourneyTests.swift
//  oneMoreFloorTests
//
//  Where hordes and journeys meet: old saves with a horde in them, the last
//  floor, and what a horde's shards do for a hero who started with nothing.
//

import Testing
import Foundation
@testable import oneMoreFloor

@MainActor
struct HordeJourneyTests {

    /// A save from a build that had hordes but not journeys yet, closed mid-fight.
    @Test func aHordeSaveFromBeforeJourneysKeepsItsWaves() throws {
        let defaults = scratchDefaults()
        let old = DungeonGame(character: .knight, defaults: defaults)
        old.currentFloor = 34
        old.deepestFloor = 34
        old.gold = 500
        old.floorsSinceHorde = 3
        old.horde = HordeProgress(prize: 20, wavesHeld: 5, heroHp: 40)
        old.save()
        defaults.removeObject(forKey: JourneyRecord.storageKey)

        let key = "dungeonSave_v2"
        let saved = try #require(defaults.data(forKey: key))
        var json = try #require(JSONSerialization.jsonObject(with: saved) as? [String: Any])
        for newer in ["runMode", "isEndingPending", "usesCarriedPower", "vault", "runFalls"] { json[newer] = nil }
        defaults.set(try JSONSerialization.data(withJSONObject: json), forKey: key)

        let new = DungeonGame(character: .knight, defaults: defaults)
        _ = new.handleForeground(adIsShowing: false)
        #expect(new.currentFloor == 34)
        #expect(new.gold == 500)
        #expect(new.usesCarriedPower)
        #expect(new.horde == nil)
        #expect(new.hordeOutcome?.wavesHeld == 5)
        #expect(new.soulShards == HordeRewards.shards(prize: 20, wavesHeld: 5))
    }

    @Test func noHordeEverArrivesOnTheLastFloor() {
        for greed in [1.0, 5.0, 9.0] {
            #expect(!HordeDrums.shouldStart(floor: Journey.lastFloor - HordeDrums.warning, greed: greed,
                                            floorsSinceHorde: 50, isDue: true, roll: 0))
        }
    }

    /// Hordes pay in shards, and shards wait for Endless.
    @Test func hordeShardsDoNotStrengthenAJourney() {
        let game = DungeonGame(character: .knight, defaults: scratchDefaults())
        let attack = game.heroAtk, health = game.heroMaxHp
        game.horde = HordeProgress(prize: 400, wavesHeld: 4, heroHp: game.heroHp)   // 4: no boss wave, so no loot
        game.endHorde()
        #expect(game.soulShards > 0)
        #expect(game.heroAtk == attack && game.heroMaxHp == health)
        game.changeCharacter(to: .wizard)
        #expect(game.heroAtk == CharacterClass.wizard.baseATK)
        #expect(game.hordeOutcome == nil)
    }
}
