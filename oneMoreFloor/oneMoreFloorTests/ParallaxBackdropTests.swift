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

    /// The room has to be standing there before anyone can see that far, or it
    /// pops in. 300 art pixels is more than half the widest screen shows.
    @Test func theBossRoomIsInPlaceBeforeItCanBeSeen() {
        let windowsAway = CGFloat(ParallaxBackdrop.bossStop - ParallaxBackdrop.roomReadyStop)
        #expect(windowsAway * ParallaxBackdrop.bay - 240 > 300)

        let zone = DungeonGame.zones[0].id
        #expect(!ParallaxBackdrop(zoneID: zone, floor: 1, brightness: 1).isRoomReady)
        for floor in ParallaxBackdrop.roomReadyStop...10 {
            #expect(ParallaxBackdrop(zoneID: zone, floor: floor, brightness: 1).isRoomReady)
        }
    }

    /// The hall's view turns into the room's behind the wall. If someone paints a
    /// gap there, the change would show as a hard line in the sky.
    @Test func everyBossRoomHidesWhereTheViewChanges() throws {
        for zone in DungeonGame.zones {
            let image = try #require(UIImage(named: "\(zone.id)_boss_wall")?.cgImage)
            // Draw just that column, squeezed to one pixel wide, and read how solid it is.
            let scale = CGFloat(image.width) / 480
            let strip = try #require(image.cropping(to: CGRect(x: (ParallaxBackdrop.viewEdge - 2) * scale, y: 0,
                                                               width: 4 * scale, height: 190 * scale)))
            var solid = [UInt8](repeating: 0, count: strip.width * strip.height)
            let canvas = try #require(CGContext(data: &solid, width: strip.width, height: strip.height,
                                                bitsPerComponent: 8, bytesPerRow: strip.width,
                                                space: CGColorSpaceCreateDeviceGray(),
                                                bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue))
            canvas.draw(strip, in: CGRect(x: 0, y: 0, width: strip.width, height: strip.height))
            #expect(solid.allSatisfy { $0 == 255 }, "\(zone.id) has a gap in the wall")
        }
    }

    /// Levels are laid out by floor within the level, so deeper ones match.
    @Test func everyLevelIsLaidOutTheSameWay() {
        for floor in 1...10 {
            #expect(ParallaxBackdrop.stop(forFloor: floor) == ParallaxBackdrop.stop(forFloor: floor + 60))
        }
    }
}
