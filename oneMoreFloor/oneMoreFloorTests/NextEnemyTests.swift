//
//  NextEnemyTests.swift
//  oneMoreFloorTests
//
//  An unfolded iPhone Duo shows the next enemy watching the fight. Whoever
//  stands there has to be who the hero really meets, even after a relaunch.
//

import Testing
import Foundation
@testable import oneMoreFloor

@MainActor
struct NextEnemyTests {

    /// A hero who wins every fight in one blow and never gets hurt.
    private func strongGame(defaults: UserDefaults = scratchDefaults()) -> DungeonGame {
        let game = DungeonGame(character: CharacterClass.all[0], defaults: defaults)
        game.heroAtk = 1_000_000
        game.immediateSpawn()
        return game
    }

    /// Kill what's there and walk on, answering whatever pops up on the way.
    private func clearFloor(_ game: DungeonGame) {
        game.playerStrike()
        game.pendingFloorEvent = nil
        game.pendingRestSite = false
        game.heroHp = game.heroMaxHp
        game.immediateSpawn()
    }

    // MARK: - The promise

    @Test("Whoever was waiting is who you fight next, bosses included")
    func theOneWaitingIsTheOneYouMeet() {
        // All seven levels and then some, so every kind of floor comes up.
        // In Endless, because a journey stops at THE LAST FLOOR. And counting, not
        // waiting for a floor: if the hero ever gets stuck, the test ends anyway.
        let defaults = scratchDefaults()
        var record = JourneyRecord()
        record.unlockEndless()
        record.save(to: defaults)
        let game = strongGame(defaults: defaults)
        game.startRun(.endless)
        game.heroAtk = 1_000_000
        game.immediateSpawn()
        for floor in 1...75 {
            guard game.currentFloor == floor else { return }   // already reported below
            let waiting = game.nextEnemyType
            #expect((waiting == nil) == DungeonGame.isBoss(floor: floor), "floor \(floor)")
            #expect(game.nextEnemyIsBoss == (floor % 10 == 9), "floor \(floor)")
            clearFloor(game)
            #expect(game.currentFloor == floor + 1)
            if let waiting { #expect(game.currentEnemyType?.id == waiting.id, "floor \(floor)") }
        }
    }

    @Test("On a boss floor the plate names the next level")
    func bossFloorNamesTheNextLevel() {
        let game = strongGame()
        while game.currentFloor < 10 { clearFloor(game) }
        #expect(game.nextEnemyType == nil)
        #expect(game.nextEnemyLabel == "The Crypts")
    }

    // MARK: - Saving

    @Test("The same enemy is still waiting after a relaunch")
    func survivesARelaunch() {
        let defaults = scratchDefaults()
        let game = strongGame(defaults: defaults)
        game.save()
        // Several times over, since a fresh pick could match by luck.
        for _ in 0..<8 {
            let relaunched = DungeonGame(character: CharacterClass.all[0], defaults: defaults)
            _ = relaunched.handleForeground()
            #expect(relaunched.nextEnemyType?.id == game.nextEnemyType?.id)
            #expect(relaunched.nextEnemyType != nil)
        }
    }

    @Test("A save from before this existed loads, and someone turns up")
    func oldSavesGetSomeoneNew() throws {
        let defaults = scratchDefaults()
        strongGame(defaults: defaults).save()
        // Take the two new fields out, which is what an old save looks like.
        let key = "dungeonSave_v2"
        let data = try #require(defaults.data(forKey: key))
        var json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        json["nextEnemyID"] = nil
        json["nextEnemyFloor"] = nil
        defaults.set(try JSONSerialization.data(withJSONObject: json), forKey: key)

        let game = DungeonGame(character: CharacterClass.all[0], defaults: defaults)
        _ = game.handleForeground()
        #expect(game.currentEnemyType != nil)
        #expect(DungeonGame.residents(ofFloor: 2).contains { $0.id == game.nextEnemyType?.id })
    }

    // MARK: - Dialog

    @Test("Every enemy has its own lines, and they fit the bubble")
    func dialogIsComplete() {
        var seen: Set<String> = []
        for enemy in EnemyType.all {
            let lines = NextEnemyDialog.lines[enemy.id]
            #expect(lines?.hyped.count == 3 && lines?.scared.count == 3, "\(enemy.name)")
            for line in (lines?.hyped ?? []) + (lines?.scared ?? []) {
                #expect(line.count <= 30, "too long: \(line)")
                #expect(seen.insert(line).inserted, "used twice: \(line)")
            }
        }
        #expect(NextEnemyDialog.lines.count == EnemyType.all.count)
    }
}
