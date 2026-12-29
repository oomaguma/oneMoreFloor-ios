//
//  VoiceOverUITests.swift
//  oneMoreFloorUITests
//
//  Checks the names VoiceOver reads for buttons that are only a picture.
//
//  Don't test .accessibilityHidden here: XCUITest also lists elements that
//  VoiceOver skips, so "is it hidden?" always fails.
//

import XCTest

final class VoiceOverUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Opens straight into the showcase hero's game, past the title screen.
    @MainActor
    private func launchGame() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-debugShowcase", "YES",
                               "-com.oneMoreFloor.prologueSeen", "YES",   // straight to the button
                               "-com.oneMoreFloor.tutorialStep", "99",
                               "-com.oneMoreFloor.autoBattleEnabled", "NO"]
        app.launch()
        let start = app.buttons["CONTINUE"]
        XCTAssertTrue(start.waitForExistence(timeout: 20), "No CONTINUE on the title screen")
        start.tap()
        // A save from an earlier run may greet us with the "while you were away" card.
        if app.staticTexts["WHILE YOU WERE AWAY"].waitForExistence(timeout: 3) {
            app.buttons["CONTINUE"].firstMatch.tap()
        }
        return app
    }

    /// Icon-only buttons need a name a person would use, not the symbol's.
    @MainActor
    func testBattleControlsHaveRealNames() throws {
        let app = launchGame()
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Store"].exists)
        XCTAssertEqual(app.buttons["Auto battle"].value as? String, "Off")
    }
}
