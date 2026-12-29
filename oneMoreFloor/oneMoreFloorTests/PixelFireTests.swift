//
//  PixelFireTests.swift
//  oneMoreFloorTests
//
//  The fire behind the endings: burning at the bottom, out near the top, and a
//  loop with no visible seam.
//

import Testing
@testable import oneMoreFloor

struct PixelFireTests {

    /// The share of a row that's on fire.
    private func burning(_ heat: [Double], width: Int, row: Int) -> Double {
        let squares = heat[(row * width)..<((row + 1) * width)]
        return Double(squares.count { $0 > 0 }) / Double(width)
    }

    @Test(arguments: [(98, 211), (130, 175), (120, 60)])
    func burnsBelowAndDiesOutAbove(width: Int, height: Int) {
        let heat = FireField(width: width, height: height, reach: 0.7).heat(frame: 5)
        #expect(burning(heat, width: width, row: height - 1) == 1)
        #expect(burning(heat, width: width, row: height * 9 / 10) > 0.8)
        #expect(burning(heat, width: width, row: 0) == 0)
        #expect(heat.allSatisfy { (0...1).contains($0) })
    }

    /// The step from the last frame back to the first must look like any other.
    @Test func theLoopHasNoSeam() {
        let fire = FireField(width: 60, height: 90, reach: 0.9)
        func changed(_ a: Int, _ b: Int) -> Double {
            zip(fire.heat(frame: a), fire.heat(frame: b)).reduce(0) { $0 + abs($1.0 - $1.1) }
        }
        let usual = changed(10, 11)
        #expect(usual > 0)
        #expect(changed(FireLook.frameCount - 1, 0) < usual * 1.5)
    }

    @Test func aTinyFireDoesNotCrash() {
        #expect(FireField(width: 0, height: 0, reach: 0).image(frame: 0) != nil)
    }
}
