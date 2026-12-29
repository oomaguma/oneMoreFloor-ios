//
//  HordeGameTests.swift
//  oneMoreFloorTests
//
//  The horde's place in a run: when the drums start, and what the hero walks away
//  with. The two promises matter most: a horde never touches the unbanked pot,
//  and the waves you held are yours, even if the app closes in the middle.
//

import Testing
import Foundation
@testable import oneMoreFloor

struct HordeGameTests {

    // MARK: - Helpers

    private func game(floor: Int = 24, _ defaults: UserDefaults) -> DungeonGame {
        let game = DungeonGame(character: CharacterClass.all[0], defaults: defaults)
        game.currentFloor = floor
        return game
    }

    /// Standing in a horde with 300 gold unbanked and this much already done.
    private func gameInHorde(waves: Int, bossWaves: Int = 0, overrun: Bool = false, _ defaults: UserDefaults) -> DungeonGame {
        let game = game(defaults)
        game.atRiskGold = 300
        game.isHordeWaiting = true
        game.standAgainstHorde()
        game.horde?.wavesHeld = waves
        game.horde?.bossWavesHeld = bossWaves
        game.horde?.heroHp = overrun ? 0 : 40
        game.horde?.isOverrun = overrun
        return game
    }

    private func starts(floor: Int = 24, greed: Double = 1, since: Int = 20, due: Bool = false, roll: Double = 0) -> Bool {
        HordeDrums.shouldStart(floor: floor, greed: greed, floorsSinceHorde: since, isDue: due, roll: roll)
    }

    // MARK: - When the drums start

    @Test func greedAttractsTheHorde() {
        #expect(starts(greed: 1, roll: 0.079))
        #expect(!starts(greed: 1, roll: 0.081))
        #expect(starts(greed: 3, roll: 0.23))
    }

    @Test func neverTwoCloseTogether() {
        #expect(!starts(since: 7))
        #expect(!starts(since: 7, due: true))
        #expect(starts(since: 8))
    }

    @Test func neverArrivesAtABossOrJustAfterACamp() {
        for floor in 1...100 where starts(floor: floor) {
            let arrival = floor + HordeDrums.warning
            #expect(arrival % 10 != 0 && arrival % 10 != 1)
        }
    }

    @Test func theDrumsGiveTwoFloorsOfWarning() {
        let game = game(scratchDefaults())
        game.floorsSinceHorde = 20
        game.hordeFloorCleared(tutorialDone: true, roll: 0)
        #expect(game.hordeDrums == 2)
        game.hordeFloorCleared(tutorialDone: true, roll: 0)
        #expect(game.hordeDrums == 1)
        #expect(!game.isHordeWaiting)
        game.hordeFloorCleared(tutorialDone: true, roll: 0)
        #expect(game.hordeDrums == nil)
        #expect(game.isHordeWaiting)
    }

    @Test func newPlayersLearnTheGameFirst() {
        let game = game(scratchDefaults())
        game.floorsSinceHorde = 20
        game.hordeFloorCleared(tutorialDone: false, roll: 0)
        #expect(game.hordeDrums == nil)
    }

    @Test func hidingCostsNothing() {
        let game = game(scratchDefaults())
        game.atRiskGold = 300
        game.greedMultiplier = 2.5
        game.isHordeWaiting = true
        let hp = game.heroHp
        game.hideFromHorde()
        #expect(!game.isHordeInTheWay)
        #expect(game.atRiskGold == 300)
        #expect(game.greedMultiplier == 2.5)
        #expect(game.heroHp == hp)
        #expect(game.floorsSinceHorde == 0)
    }

    @Test func dyingSilencesTheDrums() {
        let game = game(scratchDefaults())
        game.hordeDrums = 1
        game.restart()
        #expect(game.hordeDrums == nil)
    }

    // MARK: - How it ends

    @Test func leavingPaysForTheWavesAndKeepsYourHealth() {
        let game = gameInHorde(waves: 5, scratchDefaults())
        let shards = game.soulShards
        let prize = game.horde?.prize
        game.endHorde()
        #expect(prize == 8)                          // floor 24 / 3, greed 1
        #expect(game.soulShards - shards == 8)
        #expect(game.heroHp == 40)
        #expect(game.hordeOutcome?.isOverrun == false)
        #expect(game.hordeOutcome?.newTrophy == .bronze)
    }

    @Test func beingOverrunKeepsTheWavesButCostsHealth() {
        let game = gameInHorde(waves: 7, overrun: true, scratchDefaults())
        let shards = game.soulShards
        game.endHorde()
        #expect(game.soulShards - shards == 15)
        #expect(game.heroHp == game.heroMaxHp / 3)
        #expect(!game.isGameOver)
    }

    @Test(arguments: [false, true]) func thePotIsNeverTouched(overrun: Bool) {
        let game = gameInHorde(waves: 2, overrun: overrun, scratchDefaults(test: "pot\(overrun)"))
        game.activeEffects = [ActiveEffect(name: "War Surge", icon: "💥", isBlessing: true, splashDamagePercent: 0.40)]
        game.greedMultiplier = 2
        game.endHorde()
        #expect(game.atRiskGold == 300)
        #expect(game.greedMultiplier == 2)
        #expect(game.activeEffects.count == 1)
    }

    @Test func everyBossWavePaysLoot() {
        let game = gameInHorde(waves: 10, bossWaves: 2, scratchDefaults())
        game.endHorde()
        #expect(game.hordeOutcome?.loot.count == 2)
    }

    @Test func onlyABetterHordeIsANewBest() {
        let defaults = scratchDefaults()
        let game = gameInHorde(waves: 6, defaults)
        game.endHorde()
        #expect(game.hordeOutcome?.isNewBest == true)

        game.isHordeWaiting = true
        game.standAgainstHorde()
        game.horde?.wavesHeld = 5
        game.endHorde()
        #expect(game.hordeOutcome?.isNewBest == false)
        #expect(game.hordeOutcome?.newTrophy == nil)     // bronze was already theirs
        #expect(game.codex.bestHorde(zone: game.currentZone.id) == 6)
    }

    @Test func hordeKillsCountInTheCodexAndTheBottle() {
        let game = game(scratchDefaults())
        let before = game.slainBottle
        game.recordHordeKill("skeleton", isBoss: false)
        #expect(game.codex.killCount("skeleton") == 1)
        #expect(game.slainBottle != before)
    }

    // MARK: - Closing the app

    @Test func closingTheAppMidHordeCountsAsLeaving() {
        let defaults = scratchDefaults()
        let game = gameInHorde(waves: 5, defaults)
        let shards = game.soulShards
        game.save()

        let relaunched = DungeonGame(character: CharacterClass.all[0], defaults: defaults)
        _ = relaunched.handleForeground()
        #expect(relaunched.horde == nil)
        #expect(relaunched.soulShards - shards == 8)
        #expect(relaunched.atRiskGold == 300)
        #expect(relaunched.hordeOutcome?.wavesHeld == 5)
    }

    @Test func quittingDuringTheFallIsStillAFall() {
        let defaults = scratchDefaults()
        gameInHorde(waves: 5, overrun: true, defaults).save()
        let relaunched = DungeonGame(character: CharacterClass.all[0], defaults: defaults)
        _ = relaunched.handleForeground()
        #expect(relaunched.heroHp == relaunched.heroMaxHp / 3)
        #expect(relaunched.hordeOutcome?.isOverrun == true)
    }

    @Test func aTripToTheHomeScreenKeepsTheHordeGoing() {
        let game = gameInHorde(waves: 3, scratchDefaults())
        game.save()
        _ = game.handleForeground()
        #expect(game.horde?.wavesHeld == 3)
        #expect(game.hordeOutcome == nil)
        #expect(game.atRiskGold == 300)
    }

    @Test func noHordesWhileAwayButOneIsDueAfterwards() {
        let game = game(scratchDefaults())
        game.hordeMissedWhileAway(seconds: 60)
        #expect(!game.isHordeDue)
        game.hordeMissedWhileAway(seconds: HordeDrums.longAway)
        #expect(game.isHordeDue)

        // One that was already on its way isn't lost either.
        let other = self.game(scratchDefaults(test: "other"))
        other.isHordeWaiting = true
        other.hordeMissedWhileAway(seconds: 60)
        #expect(!other.isHordeWaiting)
        #expect(other.isHordeDue)
    }

    // MARK: - Older saves

    /// An update can land in the middle of an old raid. It costs nothing.
    @Test func aSaveFromInsideAnOldRaidStillLoads() throws {
        let defaults = scratchDefaults()
        let game = game(defaults)
        game.atRiskGold = 300
        game.save()
        let key = "dungeonSave_v2"
        let data = try #require(defaults.data(forKey: key))
        var save = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        save["isRaidActive"] = true
        for new in ["isHordeWaiting", "isHordeDue", "floorsSinceHorde"] { save[new] = nil }
        defaults.set(try JSONSerialization.data(withJSONObject: save), forKey: key)

        let updated = DungeonGame(character: CharacterClass.all[0], defaults: defaults)
        _ = updated.handleForeground()
        #expect(updated.currentFloor == 24)
        #expect(updated.atRiskGold == 300)
        #expect(!updated.isHordeInTheWay)
    }

    /// The codex is years of collecting. A new field must never lose it.
    @Test func aCodexFromBeforeHordesKeepsItsKills() throws {
        let old = Data(#"{"kills":{"slime":12},"bossKills":{},"gear":{"Sword":["rare"]}}"#.utf8)
        let codex = try JSONDecoder().decode(Codex.self, from: old)
        #expect(codex.killCount("slime") == 12)
        #expect(codex.bestHorde(zone: "crypts") == 0)
    }
}
