//
//  StatisticsRegion.swift
//  oneMoreFloor
//
//  Where the game keeps no statistics.
//
//  In the EU, the UK, Norway, Iceland, Liechtenstein and Switzerland, storing even a
//  random ID for statistics needs the player's permission first. We don't ask, so
//  there PostHog never starts: no ID, no events, no requests (see Analytics.setup).
//
//  The phone has to answer this by itself, because asking a server would already be
//  a request. It has two hints: the region from Settings, and the time zone. One of
//  them pointing there is enough, and when a hint says nothing useful we stay off.
//

import Foundation

enum StatisticsRegion {

    /// May statistics run for a phone with these settings?
    nonisolated static func allowsStatistics(region: String?, timeZone: String) -> Bool {
        guard let region else { return false }
        return !protectedRegions.contains(region.uppercased()) && !isProtected(timeZone: timeZone)
    }

    // MARK: - Regions

    nonisolated private static let protectedRegions: Set<String> = [
        // The EU's 27.
        "AT", "BE", "BG", "HR", "CY", "CZ", "DK", "EE", "FI", "FR", "DE", "GR", "HU", "IE",
        "IT", "LV", "LT", "LU", "MT", "NL", "PL", "PT", "RO", "SK", "SI", "ES", "SE",
        // The UK, Norway, Iceland, Liechtenstein, Switzerland.
        "GB", "NO", "IS", "LI", "CH",
        // Parts of those countries that have a region code of their own: Åland, the
        // Canaries, Ceuta and Melilla, France overseas, Svalbard, Gibraltar, and the
        // Channel Islands and Isle of Man.
        "AX", "IC", "EA", "GF", "GP", "MQ", "RE", "YT", "MF", "BL", "PM", "SJ", "GI", "GG", "JE", "IM"
    ]

    // MARK: - Time zones

    /// Time zones are named after cities ("Europe/Paris"). Everything under "Europe/"
    /// counts, except the cities below, so a new or unusual name lands on the safe side.
    /// Names without a place ("GMT", "Etc/UTC") could be anywhere, so they count too.
    nonisolated private static func isProtected(timeZone: String) -> Bool {
        guard timeZone.contains("/"), !timeZone.hasPrefix("Etc/") else { return true }
        if timeZone.hasPrefix("Europe/") { return !europeElsewhere.contains(timeZone) }
        return protectedZonesOutsideEurope.contains(timeZone)
    }

    /// European cities in countries that aren't on the list, such as Turkey and Serbia.
    nonisolated private static let europeElsewhere: Set<String> = [
        "Europe/Istanbul", "Europe/Kiev", "Europe/Kyiv", "Europe/Uzhgorod", "Europe/Zaporozhye",
        "Europe/Simferopol", "Europe/Chisinau", "Europe/Tiraspol", "Europe/Minsk",
        "Europe/Belgrade", "Europe/Sarajevo", "Europe/Skopje", "Europe/Podgorica", "Europe/Tirane",
        "Europe/Moscow", "Europe/Kaliningrad", "Europe/Kirov", "Europe/Volgograd",
        "Europe/Saratov", "Europe/Astrakhan", "Europe/Ulyanovsk", "Europe/Samara"
    ]

    /// The other way round: on the list, but filed under another part of the world.
    nonisolated private static let protectedZonesOutsideEurope: Set<String> = [
        "Asia/Nicosia", "Asia/Famagusta", "Atlantic/Reykjavik", "Atlantic/Canary", "Africa/Ceuta",
        "Atlantic/Madeira", "Atlantic/Azores", "Arctic/Longyearbyen",
        "America/Cayenne", "America/Guadeloupe", "America/Martinique", "America/Marigot",
        "America/St_Barthelemy", "America/Miquelon", "Indian/Reunion", "Indian/Mayotte"
    ]
}
