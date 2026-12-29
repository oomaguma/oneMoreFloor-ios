//
//  SpriteFrameCacheTests.swift
//  oneMoreFloorTests
//
//  buildFrames renders a whole sprite sheet offscreen, which profiling showed
//  happening on every enemy spawn. It now caches by sheet; these tests make
//  sure a second request reuses the first result instead of re-rendering.
//

import Testing
import SpriteKit
@testable import oneMoreFloor

@MainActor
struct SpriteFrameCacheTests {

    @Test func theSameSheetIsOnlyBuiltOnce() {
        let spec = EnemyType.skeleton.idle
        let first  = buildFrames(spec)
        let second = buildFrames(spec)
        #expect(first.count == spec.frameCount)
        // Same texture objects back = it came from the cache.
        #expect(first.first === second.first)
    }

    @Test func differentSheetsGetTheirOwnFrames() {
        let idle = buildFrames(EnemyType.skeleton.idle)
        let hurt = buildFrames(EnemyType.skeleton.hurt)
        #expect(idle.first !== hurt.first)
    }

    /// The hero used to freeze for a moment on setting off toward a new enemy,
    /// because all of its art was built right then. It has to be ready before
    /// the walk starts.
    @Test func theNextEnemysArtIsReadyBeforeTheWalk() async throws {
        let boss  = EnemyType.furnaceGolem
        let scene = CombatScene(hero: .soldier, initialEnemy: .clockworkSpider,
                                initialZoneID: "citadel", initialFloor: 59)
        // The scene has to be on screen, or its clock doesn't run.
        let screen = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: screen)
        let view   = SKView(frame: CGRect(x: 0, y: 0, width: 402, height: 560))
        window.addSubview(view)
        window.isHidden = false
        defer { window.isHidden = true }
        view.presentScene(scene)

        scene.updateNextEnemy(boss, label: "BOSS", isBoss: true)

        // A moment on a phone. A busy Mac gets longer.
        let sheets = [boss.idle] + boss.attacks + [boss.hurt, boss.death]
        for _ in 0..<200 where !sheets.allSatisfy(framesAreReady) {
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(sheets.allSatisfy(framesAreReady))
    }
}
