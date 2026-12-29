//
//  RestCampTests.swift
//  oneMoreFloorTests
//
//  The camp after a boss: the right room, everything on screen, and no trouble
//  when the phone turns or folds.
//

import Testing
import SpriteKit
import UIKit
@testable import oneMoreFloor

struct RestCampTests {

    /// The open space for the fire on each screen, how tall the screen
    /// is, and whether the buttons are beside the space.
    static let areas: [(area: CGRect, height: CGFloat, isWide: Bool)] = [
        (CGRect(x: 0,  y: 140, width: 402,  height: 420),  874, false), // iPhone 18 Pro
        (CGRect(x: 0,  y: 100, width: 375,  height: 270),  667, false), // iPhone SE
        (CGRect(x: 0,  y: 110, width: 1032, height: 960), 1376, false), // iPad
        (CGRect(x: 0,  y: 110, width: 1036, height: 890), 1032, true), // iPad, sideways
        (CGRect(x: 0,  y: 110, width: 476,  height: 530),  669, true), // Duo open, sideways
        (CGRect(x: 0,  y: 110, width: 669,  height: 560),  951, false), // Duo open, upright
        (CGRect(x: 0,  y: 140, width: 466,  height: 230),  678, false), // Duo closed, upright
        (CGRect(x: 60, y: 80,  width: 314,  height: 350),  466, true), // Duo closed, sideways
    ]

    // MARK: - The right room

    @Test func theCampIsInTheRoomOfTheBossYouJustBeat() {
        #expect(RestCampScene.room(forCampOn: 11) == "camp_rest_entrance")
        #expect(RestCampScene.room(forCampOn: 21) == "camp_rest_crypts")
        #expect(RestCampScene.room(forCampOn: 141) == "camp_rest_hellgate")
        // A new player's first camp: no boss yet, so don't give the room away.
        #expect(RestCampScene.room(forCampOn: TutorialStep.firstCampFloor) == "camp_rest_hall")
    }

    @Test func everyLevelHasARoomAndALine() {
        #expect(UIImage(named: "camp_rest_hall") != nil)
        for zone in DungeonGame.zones {
            #expect(UIImage(named: "camp_rest_\(zone.id)") != nil, "\(zone.id) has no picture")
            #expect(CampLine.byLevel[zone.id] != nil, "\(zone.id) has no line")
        }
    }

    @Test func aCloseCallGetsItsOwnLine() {
        #expect(CampLine.text(floor: 11, hero: "Knight", health: 4, maxHealth: 120).hasPrefix("4 health left"))
        #expect(CampLine.text(floor: 11, hero: "Knight", health: 90, maxHealth: 120) == CampLine.byLevel["entrance"])
    }

    // MARK: - Fitting the screen

    /// The hero's body reaches about 12 pixels to each side of their middle, and
    /// the horse about 21. Weapons may poke out.
    @Test(arguments: areas, [false, true])
    func theHeroStaysOnScreen(place: (area: CGRect, height: CGFloat, isWide: Bool), isMounted: Bool) {
        let layout = RestCampLayout(area: place.area, screenHeight: place.height, isWide: place.isWide)
        for isResting in [false, true] {
            let shot = layout.shot(isResting: isResting, isMounted: isMounted)
            // Resting hides the buttons, so then there's room to the bottom.
            let bottom = isResting ? place.height : place.area.maxY
            #expect(shot.fire.x - (isMounted ? 71 : 57) * shot.scale >= place.area.minX - 1, "off the left edge")
            #expect(shot.fire.y + 14 * shot.scale <= bottom + 1, "under the buttons, or off the bottom")
            #expect(shot.fire.y - 44 * shot.scale >= place.area.minY - 1, "the flames reach the heading")
        }
    }

    /// The point of resting is the closer look. On every screen it should be one
    /// you notice.
    @Test(arguments: areas, [false, true])
    func restingMovesIn(place: (area: CGRect, height: CGFloat, isWide: Bool), isMounted: Bool) {
        let layout = RestCampLayout(area: place.area, screenHeight: place.height, isWide: place.isWide)
        let before = layout.shot(isResting: false, isMounted: isMounted)
        let after  = layout.shot(isResting: true,  isMounted: isMounted)
        #expect(after.scale >= before.scale * 1.25)
    }

    @Test func anEmptyAreaDoesNotBreakTheMath() {
        let layout = RestCampLayout(area: .zero, screenHeight: 0, isWide: false)
        for isResting in [false, true] {
            let shot = layout.shot(isResting: isResting, isMounted: false)
            #expect(shot.scale > 0 && shot.fire.y.isFinite)
        }
    }

    // MARK: - Turning and folding

    @Test @MainActor func thePictureFollowsEveryTurnAndFold() async throws {
        typealias Camp = ViewOnScreen<RestCampScene>
        let game = DungeonGame(character: .soldier, defaults: scratchDefaults())
        let view = RestCampView(game: game, adManager: .shared)
        let camp = Camp(view, in: .closed)
        for pose in Camp.Pose.tour {
            try await camp.turn(to: pose)
            let fresh = Camp(RestCampView(game: game, adManager: .shared), in: pose)
            try await fresh.settle()
            let moved    = try #require(camp.scene?.layout)
            let expected = try #require(fresh.scene?.layout)
            #expect(moved == expected, "\(pose.size): the fire is in the wrong place")
        }
    }
}
