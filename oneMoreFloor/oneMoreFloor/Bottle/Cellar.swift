// Cellar.swift
// Every bottle the player has filled, corked and kept.
//
// Like the Codex and the Hall of the Fallen it lives under its own
// UserDefaults key, not in the run save: "New Hero" wipes the run, and
// trophies shouldn't vanish with it.

import Foundation

// MARK: - Sealed Bottle

/// One full bottle. Never changes once it's corked, apart from its number.
nonisolated struct SealedBottle: Codable, Equatable, Identifiable {
    /// Its place in the player's history: the first bottle ever is No. 1.
    /// The cellar hands these out.
    fileprivate(set) var number = 0
    let enemyIDs: [String]
    let bossSlots: Set<Int>
    let lowestFloor: Int
    let deepestFloor: Int

    var id: Int { number }

    var floorsLine: String {
        lowestFloor == deepestFloor ? "Floor \(deepestFloor)" : "Floors \(lowestFloor)–\(deepestFloor)"
    }

    var contentsLine: String {
        let bosses = bossSlots.count
        guard bosses > 0 else { return "\(enemyIDs.count) slain" }
        return "\(enemyIDs.count) slain, \(bosses) \(bosses == 1 ? "boss" : "bosses")"
    }

    /// The text that travels with a shared bottle.
    var shareMessage: String {
        "I bottled \(enemyIDs.count) monsters from as deep as floor \(deepestFloor). Fill your own: \(FallenHero.appStoreLink)"
    }

    init(enemyIDs: [String], bossSlots: Set<Int>, lowestFloor: Int, deepestFloor: Int) {
        self.enemyIDs = enemyIDs
        self.bossSlots = bossSlots
        self.lowestFloor = lowestFloor
        self.deepestFloor = deepestFloor
    }
}

// MARK: - Cellar

nonisolated struct Cellar: Codable, Equatable {
    /// The shelves hold this many; after that the oldest bottle makes room.
    /// A busy night offline can fill several, so it can't grow forever.
    static let capacity = 60
    static let storageKey = "com.oneMoreFloor.cellar"

    /// Newest first.
    private(set) var bottles: [SealedBottle] = []
    /// Every bottle ever filled, including ones that made room.
    private(set) var totalFilled = 0

    mutating func store(_ bottle: SealedBottle) {
        totalFilled += 1
        var numbered = bottle
        numbered.number = totalFilled
        bottles = Array(([numbered] + bottles).prefix(Self.capacity))
    }

    // MARK: Storage

    // `defaults` is the app's own (.standard) in play and a throwaway suite in
    // tests, so they never touch the real cellar.

    static func load(from defaults: UserDefaults) -> Cellar {
        guard let data = defaults.data(forKey: storageKey),
              let cellar = try? JSONDecoder().decode(Cellar.self, from: data)
        else { return Cellar() }
        return cellar
    }

    func save(to defaults: UserDefaults) {
        if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}
