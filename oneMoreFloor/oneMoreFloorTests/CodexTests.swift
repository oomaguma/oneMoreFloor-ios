//
//  CodexTests.swift
//  oneMoreFloorTests
//
//  The codex remembers every monster slain and every gear rarity found, and
//  it outlives the run. The in-game tests store it in their own
//  scratchDefaults(), so they can run in parallel.
//

import Testing
import Foundation
@testable import oneMoreFloor

struct CodexTests {

    // MARK: - Recording

    @Test func killsCountPerMonsterAndBossesPerZone() {
        var codex = Codex()
        codex.recordKill(enemyID: "slime", bossOfZone: nil)
        codex.recordKill(enemyID: "slime", bossOfZone: nil)
        codex.recordKill(enemyID: "elderTreant", bossOfZone: "entrance")

        #expect(codex.killCount("slime") == 2)
        #expect(codex.killCount("elderTreant") == 1)
        #expect(codex.bossKillCount(zone: "entrance") == 1)
        #expect(codex.bossKillCount(zone: "crypts") == 0)
    }

    /// Before each level had its own boss, a Skeleton guarded the Entrance.
    /// Beating it back then mustn't reveal the Elder Treant now.
    @Test func beatingAnOldBossDoesNotRevealTheNewOne() {
        var codex = Codex()
        codex.recordKill(enemyID: "skeleton", bossOfZone: "entrance")
        #expect(codex.bossKillCount(zone: "entrance") == 0)
        codex.recordKill(enemyID: "elderTreant", bossOfZone: "entrance")
        #expect(codex.bossKillCount(zone: "entrance") == 1)
    }

    @Test func slayingEveryoneOnceFillsTheBestiary() {
        var codex = Codex()
        for zone in DungeonGame.zones {
            for enemy in DungeonGame.zoneEnemyPools[zone.id] ?? [] { codex.recordKill(enemyID: enemy.id, bossOfZone: nil) }
            if let boss = DungeonGame.zoneBossEnemies[zone.id] { codex.recordKill(enemyID: boss.id, bossOfZone: zone.id) }
        }
        #expect(codex.bestiaryProgress.found == codex.bestiaryProgress.total)
        #expect(codex.bestiaryProgress.total == EnemyType.all.count)
    }

    @Test func gearIsTrackedByBaseNameAndRarity() {
        var codex = Codex()
        let item = EquipmentDrop.debugItem(rarity: .epic, floor: 10)
        codex.recordGear(item)

        #expect(codex.hasFound(item.baseName, rarity: .epic))
        #expect(!codex.hasFound(item.baseName, rarity: .common))
        #expect(codex.gearProgress.found == 1)
    }

    @Test func baseNameDropsTheRarityPrefix() {
        let item = EquipmentDrop.debugItem(rarity: .legendary, floor: 1)
        #expect(!item.baseName.hasPrefix("Legendary"))
        #expect(EquipmentDrop.codexEntries.contains { $0.baseName == item.baseName })
    }

    // MARK: - In the game

    @Test func aDropIsRecordedInTheCodex() {
        let game = DungeonGame(character: CharacterClass.all[0], defaults: scratchDefaults())
        let item = EquipmentDrop.debugItem(rarity: .rare, floor: 5)
        game.receiveDrop(item)
        #expect(game.codex.hasFound(item.baseName, rarity: .rare))
    }

    @Test func theCodexSurvivesStartingANewHero() {
        let defaults = scratchDefaults()
        let game = DungeonGame(character: CharacterClass.all[0], defaults: defaults)
        game.receiveDrop(EquipmentDrop.debugItem(rarity: .uncommon, floor: 3))
        game.save()
        DungeonGame.clearSave(in: defaults)           // what ERASE PROGRESS does
        let fresh = DungeonGame(character: CharacterClass.all[1], defaults: defaults)
        #expect(fresh.codex.gearProgress.found == 1)
    }
}
