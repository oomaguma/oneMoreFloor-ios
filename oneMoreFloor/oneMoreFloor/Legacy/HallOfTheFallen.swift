// HallOfTheFallen.swift
// A memorial of every run that ended in death.
//
// Why: death used to be a pure loss — the run vanished. Remembering each
// fallen hero turns it into a story ("Ser Soldier fell on floor 23 carrying
// 1,240 gold at ×3.4 greed") and gives players something to look back on and
// share (engagement chart: identity + investment, and social for the card).
//
// Stored under its own UserDefaults key, NOT inside the run save: erasing
// progress (Settings) wipes the run save, and a memorial that disappears when you start over
// would defeat the point.

import Foundation

// MARK: - Fallen Hero

/// One ended run, captured at the moment the player accepts the death (RESTART).
struct FallenHero: Codable, Identifiable, Equatable {
    var id = UUID()
    let heroName: String
    let characterID: String
    let floor: Int
    /// At-risk gold lost with the run (after any Soul Anchor salvage).
    let goldLost: Int
    let greed: Double
    /// The enemy that landed the final blow; nil when it happened while away.
    let slainBy: String?
    let date: Date
    /// Fell to the Keeper on THE LAST FLOOR, which has no number to show.
    /// Missing (nil) on every fall from before journeys existed.
    var onLastFloor: Bool? = nil
    /// Retired before the end of their story, alive and well.
    var turnedBack: Bool? = nil
    /// What they were wearing when they turned back, for the goodbye.
    var look: HeroLook? = nil

    /// "fell on floor 23" / "fell on THE LAST FLOOR".
    var placeLine: String {
        (turnedBack == true ? "turned back on " : "fell on ")
            + (onLastFloor == true ? Journey.lastFloorName : "floor \(floor)")
    }

    /// "slain by a Skeleton" / "fell while you were away".
    var causeLine: String {
        if turnedBack == true { return "turned back and lived" }
        if let slainBy, !slainBy.isEmpty { return "slain by \(slainBy)" }
        return "fell while you were away"
    }

    // MARK: Sharing

    /// No country in the link, so the App Store opens each person's own store.
    static let appStoreLink = "https://apps.apple.com/app/id6772283575"

    /// The text that travels with the shared card. Without the link, a friend
    /// who liked the picture had no way to get to the game.
    var shareMessage: String {
        "My \(heroName) \(placeLine). Think you can get deeper? \(Self.appStoreLink)"
    }
}

// MARK: - Store

enum HallOfTheFallen {
    static let storageKey = "com.oneMoreFloor.hallOfTheFallen"
    /// Keep the most recent runs; older ones fall off the end.
    static let capacity = 50

    // `defaults` is where it's stored: the app's own (.standard) in play,
    // a throwaway suite in tests so they never touch the real memorial.

    /// All recorded falls, newest first.
    static func load(from defaults: UserDefaults = .standard) -> [FallenHero] {
        guard let data = defaults.data(forKey: storageKey),
              let list = try? JSONDecoder().decode([FallenHero].self, from: data)
        else { return [] }
        return list
    }

    /// Adds a fall to the front of the list (trimming to `capacity`) and saves.
    @discardableResult
    static func record(_ fall: FallenHero, in defaults: UserDefaults = .standard) -> [FallenHero] {
        let list = Array(([fall] + load(from: defaults)).prefix(capacity))
        if let data = try? JSONEncoder().encode(list) {
            defaults.set(data, forKey: storageKey)
        }
        return list
    }

    /// Wipes the memorial (tests only).
    static func clear(in defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
    }
}
