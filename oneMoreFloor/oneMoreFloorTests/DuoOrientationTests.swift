// DuoOrientationTests.swift
// An open iPhone Duo can be held any way up, and the game should follow.

import Foundation
import Testing
import UIKit
@testable import oneMoreFloor

@MainActor
struct DuoOrientationTests {

    /// UIRequiresFullScreen quietly stops an open Duo from turning upside
    /// down, whatever orientations we allow. iPads still need it, or they
    /// start rotating and resizing the game. So it must be off on phones and
    /// on on iPads. Bundle picks the right entry for the device we run on.
    @Test func onlyIPadsRequireFullScreen() throws {
        let required = try #require(
            Bundle.main.object(forInfoDictionaryKey: "UIRequiresFullScreen") as? Bool)
        #expect(required == (UIDevice.current.userInterfaceIdiom == .pad))
    }

    /// The Duo may turn every way. Every other iPhone stays portrait.
    @Test func onlyTheDuoMayTurn() {
        guard UIDevice.current.userInterfaceIdiom == .phone else { return }
        let allowed = AppDelegate().application(.shared, supportedInterfaceOrientationsFor: nil)
        #expect(allowed == (DuoDevice.isCurrent ? .all : .portrait))
    }
}
