//
//  LevelRosterTests.swift
//  oneMoreFloorTests
//
//  Every level has its own enemies and its own boss. These tests catch the
//  easy mistakes when adding one: putting it in two levels, forgetting it in
//  EnemyType.all (old saves and bottles look enemies up there), mistyping a
//  sheet name or frame count, or making a level harder by accident.
//

import Testing
import Foundation
import SpriteKit
@testable import oneMoreFloor

struct LevelRosterTests {

    // MARK: - Who lives where

    @Test func everyEnemyLivesInExactlyOneLevel() {
        let placed = DungeonGame.zones.flatMap { zone in
            (DungeonGame.zoneEnemyPools[zone.id] ?? []).map(\.id)
                + [DungeonGame.zoneBossEnemies[zone.id]?.id ?? "no boss in \(zone.id)"]
        }
        #expect(Set(placed).count == placed.count, "someone is in two places")
        #expect(placed == EnemyType.all.map(\.id))
    }

    @Test func everyLevelHasAtLeastFourOrdinaryEnemies() {
        for zone in DungeonGame.zones {
            #expect((DungeonGame.zoneEnemyPools[zone.id] ?? []).count >= 4, "\(zone.id)")
        }
    }

    // MARK: - Art

    /// Frames are 100x100. A wrong frame count slices a sheet into frames of
    /// some other width, and a wrong name gives SpriteKit's placeholder.
    @Test @MainActor func everySheetIsThereAndSlicesIntoSquareFrames() {
        for enemy in EnemyType.all {
            for sheet in [enemy.idle, enemy.hurt, enemy.death] + enemy.attacks {
                let size = buildFrames(sheet)[0].size()
                #expect(abs(size.width - 100) < 0.5 && abs(size.height - 100) < 0.5,
                        "\(sheet.imageName) is \(size)")
            }
        }
    }

    // MARK: - Balance

    /// The average enemy of each level, halfway through it, as it was when the
    /// levels still shared enemies (HP, ATK). New enemies change how a level
    /// looks, not how hard it is. If you mean to retune a level, change these.
    @Test func levelsAreAsHardAsTheyWereBeforeTheNewEnemies() {
        let before: [String: (hp: Double, atk: Double)] = [
            "entrance": (23.5, 6.5), "crypts": (67.7, 21.7), "orc": (136.5, 40),
            "sunken": (243.5, 73.5), "abyss": (380, 94), "citadel": (431.5, 115),
            "hellgate": (518.7, 134.3),
        ]
        for zone in DungeonGame.zones {
            let pool  = DungeonGame.zoneEnemyPools[zone.id] ?? []
            let floor = zone.minFloor + 4
            let hp    = Double(pool.map { $0.hp(floor: floor) }.reduce(0, +)) / Double(pool.count)
            let atk   = Double(pool.map { $0.atk(floor: floor) }.reduce(0, +)) / Double(pool.count)
            let old   = before[zone.id]!
            #expect(abs(hp / old.hp - 1) < 0.06, "\(zone.id) HP \(hp), was \(old.hp)")
            #expect(abs(atk / old.atk - 1) < 0.06, "\(zone.id) ATK \(atk), was \(old.atk)")
        }
    }
}
