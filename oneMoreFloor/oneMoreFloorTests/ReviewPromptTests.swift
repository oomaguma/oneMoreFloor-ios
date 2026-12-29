//
//  ReviewPromptTests.swift
//  oneMoreFloorTests
//
//  We ask for a review once per app version. Apple allows about 3 dialogs a
//  year per player, so asking on every boss win would waste them.
//

import Testing
import Foundation
@testable import oneMoreFloor

struct ReviewPromptTests {

    @Test func asksSomeoneWhoHasNeverBeenAsked() {
        #expect(ReviewPrompt.shouldAsk(lastAskedVersion: nil, currentVersion: "2.1.0"))
    }

    @Test func asksOnlyOncePerVersion() {
        #expect(!ReviewPrompt.shouldAsk(lastAskedVersion: "2.1.0", currentVersion: "2.1.0"))
        #expect(ReviewPrompt.shouldAsk(lastAskedVersion: "2.1.0", currentVersion: "2.2.0"))
    }

    @Test func rememberingTheAskStopsTheNextOne() {
        let defaults = scratchDefaults()
        #expect(ReviewPrompt.shouldAsk(defaults: defaults))
        ReviewPrompt.markAsked(defaults: defaults)
        #expect(!ReviewPrompt.shouldAsk(defaults: defaults))
    }
}
