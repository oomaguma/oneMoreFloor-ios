//
//  StatisticsRegionTests.swift
//  oneMoreFloorTests
//
//  Statistics stay off in the EU, the UK, Norway, Iceland, Liechtenstein and
//  Switzerland, and whatever an older version stored there is deleted.
//

import Foundation
import Testing
@testable import oneMoreFloor

@MainActor
struct StatisticsRegionTests {

    private func allows(_ region: String?, _ zone: String) -> Bool {
        StatisticsRegion.allowsStatistics(region: region, timeZone: zone)
    }

    /// All 32 countries, even when the time zone points somewhere else.
    @Test(arguments: ["AT", "BE", "BG", "HR", "CY", "CZ", "DK", "EE", "FI", "FR", "DE", "GR", "HU", "IE",
                      "IT", "LV", "LT", "LU", "MT", "NL", "PL", "PT", "RO", "SK", "SI", "ES", "SE",
                      "GB", "NO", "IS", "LI", "CH"])
    func theRegionAloneIsEnough(region: String) {
        #expect(!allows(region, "America/New_York"))
    }

    /// An American phone in Paris counts as being there.
    @Test(arguments: ["Europe/Paris", "Europe/London", "Europe/Dublin", "Europe/Oslo", "Europe/Zurich",
                      "Europe/Vaduz", "Atlantic/Reykjavik", "Asia/Nicosia", "Atlantic/Canary", "Indian/Reunion"])
    func theTimeZoneAloneIsEnough(zone: String) {
        #expect(!allows("US", zone))
    }

    @Test(arguments: [("US", "America/New_York"), ("CA", "America/Toronto"), ("BR", "America/Sao_Paulo"),
                      ("JP", "Asia/Tokyo"), ("AU", "Australia/Sydney"), ("IN", "Asia/Kolkata"),
                      // In Europe, but not on the list.
                      ("TR", "Europe/Istanbul"), ("UA", "Europe/Kyiv"), ("RS", "Europe/Belgrade")])
    func everyoneElseKeepsStatistics(region: String, zone: String) {
        #expect(allows(region, zone))
    }

    @Test func inDoubtMeansOff() {
        #expect(!allows(nil, "America/New_York"))
        #expect(!allows("US", "GMT"))
        #expect(!allows("US", "Etc/UTC"))
        #expect(!allows("US", "Europe/Atlantis"))
    }

    /// The ID and unsent events go; nothing else in the app's folder does.
    @Test func forgettingDeletesOnlyStatistics() throws {
        let files = FileManager.default
        let folder = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? files.removeItem(at: folder) }
        let current = folder.appendingPathComponent(Analytics.projectToken)
        try files.createDirectory(at: current.appendingPathComponent("posthog.queueFolder.uuid"),
                                  withIntermediateDirectories: true)
        try Data("id".utf8).write(to: current.appendingPathComponent("posthog.anonymousId"))
        // Early versions of PostHog kept their files one level up.
        try Data("id".utf8).write(to: folder.appendingPathComponent("posthog.distinctId"))
        try Data("keep".utf8).write(to: folder.appendingPathComponent("something-else"))

        Analytics.forgetPlayer(in: folder)

        #expect(try files.contentsOfDirectory(atPath: folder.path) == ["something-else"])
        // Nothing left to delete is fine too: this runs at every launch there.
        Analytics.forgetPlayer(in: folder)
    }
}
