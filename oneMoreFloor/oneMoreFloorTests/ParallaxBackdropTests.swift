//
//  ParallaxBackdropTests.swift
//  oneMoreFloorTests
//
//  A missing picture doesn't crash the game, it just leaves a blank layer, and a
//  boss room in the wrong spot only shows as mismatched bricks. Both are easy to
//  miss by eye across seven levels, so these tests look instead.
//

import Testing
import UIKit
@testable import oneMoreFloor

@MainActor
struct ParallaxBackdropTests {

    @Test func everyLevelHasAllItsPicturesAndABossRoom() {
        for zone in DungeonGame.zones {
            for place in [zone.id, "\(zone.id)_boss"] {
                for layer in ["sky", "clouds", "far", "mid", "near", "mist", "wall", "floor", "veil"] {
                    #expect(UIImage(named: "\(place)_\(layer)") != nil, "missing \(place)_\(layer)")
                }
            }
        }
    }

    @Test func ordinaryFloorsAreOneWindowApart() {
        for floor in 1..<9 {
            #expect(ParallaxBackdrop.stop(forFloor: floor + 1) == ParallaxBackdrop.stop(forFloor: floor) + 1)
        }
    }

    @Test func theBossRoomIsAheadOfTheLastFightAndItsBricksLineUp() {
        #expect(ParallaxBackdrop.stop(forFloor: 10) > ParallaxBackdrop.stop(forFloor: 9))
        #expect(ParallaxBackdrop.bossStop % 4 == 0)
    }

    /// Levels are laid out by floor within the level, so deeper ones match.
    @Test func everyLevelIsLaidOutTheSameWay() {
        for floor in 1...10 {
            #expect(ParallaxBackdrop.stop(forFloor: floor) == ParallaxBackdrop.stop(forFloor: floor + 60))
        }
    }
}
