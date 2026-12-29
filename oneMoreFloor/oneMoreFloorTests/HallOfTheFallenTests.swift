//
//  HallOfTheFallenTests.swift
//  oneMoreFloorTests
//
//  Every run that ends in death is remembered — and only those. Each test
//  keeps its Hall in its own scratchDefaults(), so they can run in parallel.
//

import Testing
import Foundation
@testable import oneMoreFloor

struct HallOfTheFallenTests {

    // MARK: - Helpers

    /// A Soldier who just died on `floor` carrying `pot` gold, stored in `defaults`.
    private func deadHero(floor: Int, pot: Int, in defaults: UserDefaults) -> DungeonGame {
        let game = DungeonGame(character: CharacterClass.all[0], defaults: defaults)
        game.currentFloor = floor
        game.atRiskGold = pot
        game.isGameOver = true
        return game
    }

    // MARK: - Recording

    @Test func restartingAfterDeathRecordsTheFall() {
        let defaults = scratchDefaults()
        let game = deadHero(floor: 23, pot: 120, in: defaults)
        game.restart()

        let fall = try? #require(game.fallenHeroes.first)
        #expect(game.fallenHeroes.count == 1)
        #expect(fall?.floor == 23)
        #expect(fall?.goldLost == 120)
        #expect(fall?.heroName == CharacterClass.all[0].name)
        // Persisted, not just in memory.
        #expect(HallOfTheFallen.load(from: defaults).count == 1)
    }

    @Test func aReviveIsNotAFall() {
        let defaults = scratchDefaults()
        let game = deadHero(floor: 12, pot: 50, in: defaults)
        game.revive()
        #expect(game.fallenHeroes.isEmpty)
        #expect(HallOfTheFallen.load(from: defaults).isEmpty)
    }

    @Test func restartingWithoutDyingRecordsNothing() {
        let game = deadHero(floor: 8, pot: 0, in: scratchDefaults())
        game.isGameOver = false
        game.restart()
        #expect(game.fallenHeroes.isEmpty)
    }

    @Test func theCurrentFallShowsWhatWillBeRecorded() {
        let game = deadHero(floor: 17, pot: 90, in: scratchDefaults())
        #expect(game.currentFall?.floor == 17)
        game.isGameOver = false
        #expect(game.currentFall == nil)
    }

    // MARK: - Sharing

    @Test func theShareMessageSaysHowDeepAndLinksToTheGame() {
        let game = deadHero(floor: 23, pot: 0, in: scratchDefaults())
        let message = game.currentFall?.shareMessage ?? ""
        #expect(message.contains("floor 23"))
        #expect(message.hasSuffix("https://apps.apple.com/app/id6772283575"))
    }

    // MARK: - Persistence

    @Test func theHallSurvivesStartingANewHero() {
        let defaults = scratchDefaults()
        deadHero(floor: 30, pot: 10, in: defaults).restart()
        DungeonGame.clearSave(in: defaults)           // what ERASE PROGRESS does
        let fresh = DungeonGame(character: CharacterClass.all[1], defaults: defaults)
        #expect(fresh.fallenHeroes.count == 1)
        #expect(fresh.fallenHeroes.first?.floor == 30)
    }

    @Test func theHallKeepsTheMostRecentFifty() {
        let defaults = scratchDefaults()
        for floor in 1...60 {
            HallOfTheFallen.record(FallenHero(heroName: "Test", characterID: "soldier", floor: floor,
                                              goldLost: 0, greed: 1, slainBy: nil, date: .now),
                                   in: defaults)
        }
        let hall = HallOfTheFallen.load(from: defaults)
        #expect(hall.count == HallOfTheFallen.capacity)
        #expect(hall.first?.floor == 60)   // newest first
    }
}
