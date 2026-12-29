//
//  AdPromptTests.swift
//  oneMoreFloorTests
//
//  The consent and tracking prompts mustn't cover the title screen, and ads mustn't
//  start before they're answered. Both hang on knowing whether a prompt may come up.
//

import AppTrackingTransparency
import Testing
import UserMessagingPlatform
@testable import oneMoreFloor

struct AdPromptTests {

    @Test func anUnansweredPromptWaitsForTheButton() {
        #expect(GameViewController.mayAsk(tracking: .notDetermined, consent: .notRequired))
        #expect(GameViewController.mayAsk(tracking: .notDetermined, consent: .unknown))
        // Europe: the consent form is due, even if tracking was settled before.
        #expect(GameViewController.mayAsk(tracking: .denied, consent: .required))
    }

    /// Nothing left to ask means ads load at launch, in time for the first offer.
    @Test func answeredPlayersDontWait() {
        for tracking in [ATTrackingManager.AuthorizationStatus.authorized, .denied, .restricted] {
            #expect(!GameViewController.mayAsk(tracking: tracking, consent: .notRequired))
            #expect(!GameViewController.mayAsk(tracking: tracking, consent: .obtained))
        }
    }
}
