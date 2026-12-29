//
//  BossDeathTests.swift
//  oneMoreFloorTests
//
//  A beaten boss dies in slow motion before ZONE CLEARED comes up. It has to
//  stay short, look right for every boss, and never put the rewards at risk.
//

import Testing
import Foundation
import SpriteKit
@testable import oneMoreFloor

@MainActor
struct BossDeathTests {

    private var bosses: [EnemyType] { Array(DungeonGame.zoneBossEnemies.values) }

    // MARK: - Timing

    @Test("Short enough for AUTO, and shorter still with Reduce Motion")
    func staysShort() {
        // 0.63 s is an arrow's flight, the longest wait before a blow lands.
        let full = BossDeathTiming(hitDelay: 0.63, frameCount: 4, calm: false)
        let calm = BossDeathTiming(hitDelay: 0.63, frameCount: 4, calm: true)
        #expect(full.end < 3)
        #expect(calm.end < full.end)
        #expect(full.impact < full.crumble && full.crumble < full.end)
    }

    // MARK: - Farewells

    @Test("No two bosses leave the same way")
    func everyBossIsDifferent() {
        #expect(Set(bosses.map { BossFarewell(enemyID: $0.id) }).count == bosses.count)
    }

    @Test("Pieces start exactly where the body was, and all of them are gone by the end",
          arguments: BossFarewell.allCases)
    func noSeamAndNothingLeft(farewell: BossFarewell) {
        for a in stride(from: CGFloat(0), through: 1, by: 0.25) {
            for b in stride(from: CGFloat(0), through: 1, by: 0.25) {
                for start in [CGPoint(x: -30, y: -15), CGPoint(x: 0, y: 10), CGPoint(x: 40, y: 55)] {
                    let first = farewell.pose(from: start, floor: -17, a: a, b: b, time: 0)
                    #expect(abs(first.position.x - start.x) < 0.01 && abs(first.position.y - start.y) < 0.01)
                    #expect(first.alpha == 1 && first.tint == 0)
                    #expect(farewell.pose(from: start, floor: -17, a: a, b: b, time: 1).alpha < 0.01)
                }
            }
        }
    }

    @Test("Every boss's art gives a body's worth of pieces")
    func artComesApart() {
        for boss in bosses {
            let frames = buildFrames(boss.death)
            let farewell = BossFarewell(enemyID: boss.id)
            let remains = BossRemains(frame: frames[farewell.crumblingFrame(of: frames.count)],
                                      scale: CGPoint(x: -2.5, y: 2.5), floorY: -17, farewell: farewell)
            #expect((100...2_000).contains(remains.count), "\(boss.name): \(remains.count) pieces")
        }
    }

    // MARK: - Taps

    @Test("Hammering STRIKE never skips; a tap after a pause does")
    func mashingIsNotSkipping() {
        var mash = MashGuard(now: 0)
        for tap in 1...20 {
            let skipped = mash.isDeliberate(now: Double(tap) * 0.2)
            #expect(!skipped, "tap \(tap)")
        }
        let afterAPause = mash.isDeliberate(now: 4.6)
        #expect(afterAPause)
    }

    // MARK: - Rewards

    @Test("Closing the app while the boss is still falling keeps the win")
    func rewardsAreSettledFirst() {
        let defaults = scratchDefaults()
        let game = DungeonGame(character: CharacterClass.all[0], defaults: defaults)
        game.currentFloor = 10
        game.heroAtk = 1_000_000
        game.immediateSpawn()
        var deaths = 0
        game.onMonsterDeath = { deaths += 1 }
        game.playerStrike()
        #expect(deaths == 1)
        game.save()   // what GameView does the moment the floor changes

        let relaunched = DungeonGame(character: CharacterClass.all[0], defaults: defaults)
        _ = relaunched.handleForeground()
        #expect(relaunched.currentFloor == 11)
        #expect(relaunched.pendingRestSite)
        #expect(relaunched.atRiskGold == game.atRiskGold && game.atRiskGold > 0)
    }
}
