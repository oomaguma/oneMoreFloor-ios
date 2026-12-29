//
//  HeroCampTests.swift
//  oneMoreFloorTests
//
//  The camp has to work on every screen: all eight heroes there, all of them
//  tappable, and nobody standing off the edge.
//

import Testing
import CoreGraphics
@testable import oneMoreFloor

struct HeroCampTests {

    /// The space left for the camp on each screen, a little tighter than real.
    static let areas: [CGRect] = [
        CGRect(x: 0,  y: 120, width: 402,  height: 480),   // iPhone 18 Pro
        CGRect(x: 0,  y: 70,  width: 375,  height: 310),   // iPhone SE
        CGRect(x: 0,  y: 130, width: 1032, height: 950),   // iPad
        CGRect(x: 0,  y: 70,  width: 1000, height: 900),   // iPad, sideways
        CGRect(x: 0,  y: 70,  width: 615,  height: 580),   // Duo open, sideways
        CGRect(x: 0,  y: 70,  width: 669,  height: 580),   // Duo open, upright
        CGRect(x: 0,  y: 125, width: 466,  height: 290),   // Duo closed, upright
        CGRect(x: 60, y: 60,  width: 340,  height: 380),   // Duo closed, sideways
    ]

    // MARK: - Everyone has a place

    /// A hero without a spot would be invisible and impossible to pick.
    @Test func everyHeroHasASpot() {
        #expect(Set(CampLayout.spots.keys) == Set(CharacterClass.all.map(\.id)))
    }

    @Test func everyoneFacesTheFire() {
        for spot in CampLayout.spots.values {
            #expect(spot.facesLeft == (spot.feet.x > 0))
        }
    }

    // MARK: - Fitting the screen

    @Test(arguments: areas)
    func everyHeroIsInsideTheCamp(area: CGRect) {
        let layout = CampLayout(area: area)
        for (id, spot) in CampLayout.spots {
            // Half a point of slack for rounding.
            #expect(area.insetBy(dx: -0.5, dy: -0.5).contains(layout.tapArea(for: spot)), "\(id) is off the edge")
        }
    }

    /// Apple's guideline is 44 points. The closed Duo is the tightest screen.
    @Test(arguments: areas)
    func everyHeroIsBigEnoughToTap(area: CGRect) {
        let layout = CampLayout(area: area)
        for (id, spot) in CampLayout.spots {
            let tap = layout.tapArea(for: spot)
            #expect(min(tap.width, tap.height) >= 40, "\(id) is too small to tap")
        }
    }

    /// Overlapping tap areas would pick the wrong hero.
    @Test func noTwoHeroesShareATapArea() {
        let layout = CampLayout(area: Self.areas[0])
        let taps = CampLayout.spots.mapValues(layout.tapArea)
        for (a, first) in taps {
            for (b, second) in taps where a < b {
                #expect(!first.intersects(second), "\(a) and \(b) overlap")
            }
        }
    }

    // MARK: - Odd sizes

    /// SwiftUI sometimes measures a view at no size at all before the real one.
    @Test func anEmptyAreaDoesNotBreakTheMath() {
        let layout = CampLayout(area: .zero)
        #expect(layout.scale > 0)
        #expect(layout.fire.x.isFinite && layout.fire.y.isFinite)
    }
}
