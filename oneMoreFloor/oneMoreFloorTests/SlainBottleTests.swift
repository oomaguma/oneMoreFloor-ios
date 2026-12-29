//
//  SlainBottleTests.swift
//  oneMoreFloorTests
//
//  The bottle of slain enemies: how it fills, the cellar full ones go to,
//  that shelved bodies stay inside the glass, which way the pile slides,
//  that it all survives a relaunch, and that the live bottle only ever shows
//  on an unfolded, sideways iPhone Duo.
//

import CoreGraphics
import Testing
import Foundation
import UIKit
@testable import oneMoreFloor

struct SlainBottleTests {

    // MARK: - Filling

    /// Fills a bottle to the brim and returns the sealed one it hands over.
    private func fill(_ bottle: inout SlainBottle, bossAt bossSlot: Int? = nil, from floor: Int = 1) -> SealedBottle? {
        var sealed: SealedBottle?
        for slot in 0..<SlainBottle.capacity {
            sealed = bottle.add("slime", isBoss: slot == bossSlot, floor: floor + slot)
        }
        return sealed
    }

    @Test func aFullBottleStaysUntilTheNextKillStartsANewOne() throws {
        var bottle = SlainBottle()
        let sealed = try #require(fill(&bottle, bossAt: 9))
        #expect(bottle.isFull)
        #expect(sealed.enemyIDs.count == SlainBottle.capacity)
        #expect(sealed.floorsLine == "Floors 1–50")
        #expect(sealed.contentsLine == "50 slain, 1 boss")

        // The next bottle starts clean: no boss or floors left over.
        #expect(bottle.add("orc", isBoss: false, floor: 7) == nil)
        #expect(bottle.enemyIDs == ["orc"])
        #expect(bottle.bossSlots.isEmpty)
        #expect(bottle.lowestFloor == 7 && bottle.deepestFloor == 7)
    }

    @Test func aBottleThatOutlivesItsHeroKeepsTheDeepestFloor() {
        var bottle = SlainBottle()
        for floor in [38, 39, 1, 2] { _ = bottle.add("slime", isBoss: false, floor: floor) }
        #expect(bottle.lowestFloor == 1 && bottle.deepestFloor == 39)
    }

    /// If this ever throws, players lose their whole run, not just the bottle.
    @Test func aBottleSavedBeforeBossesAndFloorsStillLoads() throws {
        let old = Data(#"{"enemyIDs":["slime","orc"],"bottlesFilled":2}"#.utf8)
        let bottle = try JSONDecoder().decode(SlainBottle.self, from: old)
        #expect(bottle.enemyIDs == ["slime", "orc"])
        #expect(bottle.bossSlots.isEmpty)
    }

    // MARK: - The cellar

    @Test func theCellarNumbersBottlesAndMakesRoomForNewOnes() throws {
        var bottle = SlainBottle(), cellar = Cellar()
        for _ in 0..<(Cellar.capacity + 2) { cellar.store(try #require(fill(&bottle))) }
        #expect(cellar.totalFilled == Cellar.capacity + 2)
        #expect(cellar.bottles.count == Cellar.capacity)
        #expect(cellar.bottles.first?.number == Cellar.capacity + 2)
        #expect(cellar.bottles.last?.number == 3)
    }

    @Test func aFilledBottleSurvivesARelaunchAndANewHero() throws {
        let defaults = scratchDefaults()
        let game = DungeonGame(character: CharacterClass.all[0], defaults: defaults)
        game.debugFillBottle(SlainBottle.capacity)
        #expect(game.cellar.totalFilled == 1)
        #expect(game.cellar.bottles.first?.bossSlots.count == 5)
        game.save()

        DungeonGame.clearSave(in: defaults)   // what ERASE PROGRESS does
        let next = DungeonGame(character: CharacterClass.all[1], defaults: defaults)
        #expect(next.cellar == game.cellar)
        #expect(next.slainBottle.enemyIDs.isEmpty)
    }

    @Test func theSharedMessageLinksToTheAppStore() throws {
        var bottle = SlainBottle()
        let message = try #require(fill(&bottle)).shareMessage
        #expect(message.contains("floor 50"))
        #expect(message.contains(FallenHero.appStoreLink))
    }

    // MARK: - On the shelf

    /// No body may poke through the glass of a cellar bottle, whichever enemy
    /// it is, boss or not, and wherever in the pile it landed.
    /// On the main thread because it slices sprite sheets (see buildFrames); off
    /// it, SpriteKit can crash when another test is slicing at the same time.
    @MainActor
    @Test func shelvedBodiesStayInsideTheGlass() throws {
        let glass = CGMutablePath()
        glass.addLines(between: BottleArt.outline.map {
            CGPoint(x: $0.x * BottleArt.pixel, y: $0.y * BottleArt.pixel)
        })
        glass.closeSubpath()

        for enemy in EnemyType.all {
            let art = try #require(BottleArt.body(enemy.id))
            for isBoss in [false, true] {
                let size = BottleArt.bodySize(art, isBoss: isBoss)
                for slot in 0..<SlainBottle.capacity {
                    let angle = StillBottleView.angle(slot)
                    let center = StillBottleView.insideGlass(StillBottleView.spot(slot), size: size, angle: angle)
                    // The body's four corners, turned the way it's drawn.
                    let turned = CGAffineTransform(translationX: center.x, y: center.y).rotated(by: angle)
                    for x in [-size.width / 2, size.width / 2] {
                        for y in [-size.height / 2, size.height / 2] {
                            let corner = CGPoint(x: x, y: y).applying(turned)
                            #expect(glass.contains(corner), "\(enemy.id) boss:\(isBoss) slot \(slot)")
                        }
                    }
                }
            }
        }
    }

    // MARK: - Tilting

    /// The phone's edge that points at the ground, in each orientation, must
    /// pull toward the bottom of the screen, and leaning must slide the pile.
    @Test func thePileSlidesDownhillHoweverThePhoneIsHeld() {
        func pull(_ x: Double, _ y: Double, _ way: UIInterfaceOrientation) -> CGVector {
            SlainBottleScene.downhill(x: x, y: y, orientation: way)
        }
        #expect(pull(0, -1, .portrait) == CGVector(dx: 0, dy: -1))
        #expect(pull(-1, 0, .landscapeRight).dy == -1)
        #expect(pull(1, 0, .landscapeLeft).dy == -1)
        // Leaning the right side down slides everything right.
        #expect(pull(0.5, -0.8, .portrait).dx > 0)
        #expect(pull(-0.8, -0.5, .landscapeRight).dx > 0)
        #expect(pull(0.8, 0.5, .landscapeLeft).dx > 0)
        // Real readings from an unfolded iPhone Duo on iOS 27, which arrive
        // already matched to the screen: held upright, then leaned each way.
        #expect(pull(0, -0.82, .portrait) == CGVector(dx: 0, dy: -1))
        #expect(pull(0.75, -0.58, .portrait).dx > 0.5)
        #expect(pull(-0.74, -0.65, .portrait).dx < -0.5)
        // Flat on a table or upside down, nothing floats or pours out.
        #expect(pull(0, 0, .portrait) == CGVector(dx: 0, dy: -1))
        #expect(pull(0, 1, .portrait) == CGVector(dx: 0, dy: -1))
        // Reclined, the pull changes direction but never gets weaker.
        let reclined = pull(0.2, -0.4, .portrait)
        #expect(abs(hypot(reclined.dx, reclined.dy) - 1) < 0.0001)
    }

    // MARK: - In the game

    @Test func aKillGoesInTheBottleAndSurvivesARelaunch() throws {
        let defaults = scratchDefaults()
        let game = DungeonGame(character: CharacterClass.all[0], defaults: defaults)
        game.immediateSpawn()
        let enemy = try #require(game.currentEnemyType)
        game.heroAtk = 10_000
        game.playerStrike()
        #expect(game.slainBottle.enemyIDs == [enemy.id])

        game.save()
        let relaunched = DungeonGame(character: CharacterClass.all[0], defaults: defaults)
        _ = relaunched.handleForeground()
        #expect(relaunched.slainBottle == game.slainBottle)
    }

    // MARK: - Where it shows

    @Test func onlyShowsOnAnUnfoldedSidewaysDuo() {
        let sideways = CGSize(width: 951, height: 669)
        #expect(DuoDevice.showsNextEnemy(in: sideways, isDuo: true))
        // Unfolded upright, folded upright, folded sideways.
        #expect(!DuoDevice.showsNextEnemy(in: CGSize(width: 669, height: 951), isDuo: true))
        #expect(!DuoDevice.showsNextEnemy(in: CGSize(width: 466, height: 678), isDuo: true))
        #expect(!DuoDevice.showsNextEnemy(in: CGSize(width: 678, height: 466), isDuo: true))
        // An iPad or a big iPhone of the same shape.
        #expect(!DuoDevice.showsNextEnemy(in: sideways, isDuo: false))
        #expect(DuoDevice.isDuo(model: "iPhone19,4"))
        #expect(!DuoDevice.isDuo(model: "iPhone19,1"))
    }

    @Test("The Gear page scrolls as one piece only where it's short")
    @MainActor
    func gearPageScrolling() {
        // The closed, sideways Duo is 466 pt tall even before the sheet's top
        // edge and the UPGRADES / GEAR switcher take their share.
        #expect(ItemsTabView.scrollsAsOnePage(height: 466))
        #expect(ItemsTabView.scrollsAsOnePage(height: 390))
        // Closed and upright (678 pt, less about 100), and an ordinary iPhone.
        #expect(!ItemsTabView.scrollsAsOnePage(height: 570))
        #expect(!ItemsTabView.scrollsAsOnePage(height: 700))
    }

    @Test func foldedSidewaysIsOnlyTheOuterScreenOnItsSide() {
        #expect(DuoDevice.isFoldedSideways(in: CGSize(width: 678, height: 466), isDuo: true))
        // Its arena, once the camera margin and the buttons are taken off.
        #expect(DuoDevice.isFoldedSideways(in: CGSize(width: 608, height: 290), isDuo: true))
        // Upright, even when the arena is squeezed until it's wider than tall.
        #expect(!DuoDevice.isFoldedSideways(in: CGSize(width: 466, height: 678), isDuo: true))
        #expect(!DuoDevice.isFoldedSideways(in: CGSize(width: 466, height: 440), isDuo: true))
        // Unfolded, either way up, and every other iPhone.
        #expect(!DuoDevice.isFoldedSideways(in: CGSize(width: 951, height: 669), isDuo: true))
        #expect(!DuoDevice.isFoldedSideways(in: CGSize(width: 669, height: 951), isDuo: true))
        #expect(!DuoDevice.isFoldedSideways(in: CGSize(width: 678, height: 466), isDuo: false))
    }

    @Test func theHUDShrinksWhereverItWouldCoverTheFighters() {
        // Closed (either way up), and open and sideways.
        #expect(DuoDevice.needsCompactHUD(in: CGSize(width: 466, height: 608), isDuo: true))
        #expect(DuoDevice.needsCompactHUD(in: CGSize(width: 608, height: 445), isDuo: true))
        #expect(DuoDevice.needsCompactHUD(in: CGSize(width: 951, height: 669), isDuo: true))
        // Unfolded and upright there's plenty of room.
        #expect(!DuoDevice.needsCompactHUD(in: CGSize(width: 669, height: 951), isDuo: true))
        // A normal iPhone is narrow too, but keeps the full HUD.
        #expect(!DuoDevice.needsCompactHUD(in: CGSize(width: 402, height: 874), isDuo: false))
    }

    @Test func theFightMovesAsideOnlyForTheNextEnemy() {
        let arena = CGSize(width: 951, height: 480)
        #expect(DuoDevice.fightArea(in: arena, isDuo: true)
                == CGRect(x: 0, y: 0, width: 475.5, height: 480))
        #expect(DuoDevice.fightArea(in: arena, isDuo: false) == CGRect(origin: .zero, size: arena))
    }
}
