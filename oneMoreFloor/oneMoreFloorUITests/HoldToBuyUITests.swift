//
//  HoldToBuyUITests.swift
//  oneMoreFloorUITests
//
//  Real fingers on the HERO tab's buy buttons. The unit tests cover the pace
//  and the math; only a real touch can show that a tap buys one, a hold buys
//  many, and that sliding off or scrolling doesn't keep buying.
//
//  Swift Strikes is the test subject: the showcase hero owns 8 levels of it
//  and can afford around 20 more.
//

import XCTest

final class HoldToBuyUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Getting there

    /// The showcase hero's HERO tab, on the UPGRADES page.
    @MainActor
    private func openUpgrades() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-debugShowcase", "YES",
                               "-debugSkipPrologue", "YES",   // straight to the button
                               "-com.oneMoreFloor.tutorialStep", "99",
                               "-com.oneMoreFloor.heroTabPage", "UPGRADES",
                               "-com.oneMoreFloor.autoBattleEnabled", "NO"]
        app.launch()
        let start = app.buttons["CONTINUE"]
        XCTAssertTrue(start.waitForExistence(timeout: 20), "No CONTINUE on the title screen")
        start.tap()
        // A save from an earlier run may greet us with the "while you were away" card.
        if app.staticTexts["WHILE YOU WERE AWAY"].waitForExistence(timeout: 3) {
            app.buttons["CONTINUE"].firstMatch.tap()
        }
        let hero = app.buttons["Hero"]
        XCTAssertTrue(hero.waitForExistence(timeout: 10))
        hero.tap()
        XCTAssertTrue(buyButton(app).waitForExistence(timeout: 10))
        return app
    }

    @MainActor
    private func buyButton(_ app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Upgrade Swift Strikes for'")).firstMatch
    }

    /// The level, worked out from the price on the button: 5 × (level + 1)².
    @MainActor
    private func level(_ app: XCUIApplication) -> Int {
        let price = Double(buyButton(app).label.filter(\.isNumber)) ?? 0
        return Int((price / 5).squareRoot().rounded()) - 1
    }

    // MARK: - Tests

    @MainActor
    func testATapBuysExactlyOne() throws {
        let app = openUpgrades()
        let before = level(app)
        buyButton(app).tap()
        sleep(1)
        XCTAssertEqual(level(app), before + 1)
    }

    @MainActor
    func testAHoldBuysManyAndStopsOnRelease() throws {
        let app = openUpgrades()
        let before = level(app)
        buyButton(app).press(forDuration: 2)
        let after = level(app)
        XCTAssertGreaterThan(after, before + 4)
        sleep(1)
        XCTAssertEqual(level(app), after, "Kept buying after the finger lifted")
    }

    /// Slides off sideways and keeps the finger down. If sliding off didn't
    /// stop it, two more seconds at speed would buy everything affordable.
    @MainActor
    func testSlidingOffStopsTheHold() throws {
        let app = openUpgrades()
        let before = level(app)
        let start = buyButton(app).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.8, thenDragTo: start.withOffset(CGVector(dx: -250, dy: 0)),
                    withVelocity: .fast, thenHoldForDuration: 2)
        let bought = level(app) - before
        XCTAssertGreaterThan(bought, 0)
        XCTAssertLessThan(bought, 8, "Kept buying after the finger slid off")
    }

    /// A scroll that happens to start on the button.
    @MainActor
    func testScrollingFromTheButtonBuysNothing() throws {
        let app = openUpgrades()
        let before = level(app)
        let start = buyButton(app).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -250)),
                    withVelocity: .slow, thenHoldForDuration: 1)
        sleep(1)
        XCTAssertEqual(level(app), before)
    }
}
