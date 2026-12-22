import Testing
@testable import oneMoreFloor

// MARK: - Ad retry timing
//
// The ad loading itself needs AdMob and a network, so it's checked in the
// simulator rather than here. What can be pinned down is the retry
// schedule: it must back off (AdMob asks for that), and it must never stop
// retrying, or a button would sit on "LOADING AD…" for the whole session.

struct AdManagerTests {

    @Test func retryBacksOffByDoubling() {
        #expect(AdManager.retryDelay(afterFailures: 1) == 10)
        #expect(AdManager.retryDelay(afterFailures: 2) == 20)
        #expect(AdManager.retryDelay(afterFailures: 3) == 40)
        #expect(AdManager.retryDelay(afterFailures: 4) == 80)
        #expect(AdManager.retryDelay(afterFailures: 5) == 160)
    }

    @Test func retryLevelsOffAtFiveMinutesAndKeepsGoing() {
        #expect(AdManager.retryDelay(afterFailures: 6) == 300)
        #expect(AdManager.retryDelay(afterFailures: 50) == 300)
    }

    @Test func retryDelayIsNeverZeroOrNegative() {
        // A bad count must not turn into "retry instantly, forever".
        #expect(AdManager.retryDelay(afterFailures: 0) == 10)
        #expect(AdManager.retryDelay(afterFailures: -3) == 10)
    }

    @Test func staleAdsAreRefreshedBeforeTheHourIsUp() {
        // AdMob's rewarded ads expire after about an hour.
        #expect(AdManager.refreshAfter < 60 * 60)
    }
}

// MARK: - Analytics names
//
// The placement names are what PostHog charts filter on. Renaming a case
// would silently split every ad chart into "before" and "after", so they're
// pinned here.

struct AdPlacementTests {

    @Test func placementNamesAreStable() {
        #expect(AdPlacement.offline.rawValue == "offline")
        #expect(AdPlacement.revive.rawValue == "revive")
        #expect(AdPlacement.bonus.rawValue == "bonus")
        #expect(AdPlacement.crate.rawValue == "crate")
        #expect(AdPlacement.chest.rawValue == "chest")
    }
}
