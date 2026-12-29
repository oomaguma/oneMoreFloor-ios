// Codex.swift
// The bestiary and gear codex: a permanent record of every monster you've
// slain and every piece of gear you've found, at every rarity.
//
// Why: collection is one of the strongest "come back tomorrow" loops in the
// engagement chart. Blank silhouettes and empty rarity pips are goals the
// player sets for themselves ("I still haven't found a Legendary Bow"), and
// unlike a timer or a streak, there's no punishment for missing a day.
//
// Like the Hall of the Fallen it lives under its own UserDefaults key, NOT in
// the run save — "New Hero" wipes the run, and a collection that resets when
// you start over isn't a collection.

import Foundation

// MARK: - Codex Data

struct Codex: Codable, Equatable {
    /// Kills per monster type, keyed by `EnemyType.id`.
    var kills: [String: Int] = [:]
    /// Boss kills per zone, keyed by `Zone.id`. Saves from before each level got
    /// its own boss (2026-12-28) counted other monsters here, so ask
    /// `bossKillCount(zone:)` rather than reading this directly.
    var bossKills: [String: Int] = [:]
    /// Rarities found per gear piece, keyed by the piece's base name
    /// ("Sword", "Ring of Life"), stored as `ItemRarity` raw values.
    var gear: [String: Set<String>] = [:]
    /// Most horde waves held in each level, keyed by `Zone.id`. Optional on
    /// purpose: a codex saved before hordes doesn't have it, and a missing value
    /// that isn't optional would make the whole collection fail to load.
    var hordeBest: [String: Int]?

    // MARK: Recording

    mutating func recordKill(enemyID: String, bossOfZone zoneID: String?) {
        kills[enemyID, default: 0] += 1
        if let zoneID { bossKills[zoneID, default: 0] += 1 }
    }

    mutating func recordGear(_ item: Equipment) {
        gear[item.baseName, default: []].insert(item.rarity.rawValue)
    }

    /// Keeps the best. Holding no waves isn't a record.
    mutating func recordHorde(waves: Int, zone zoneID: String) {
        guard waves > bestHorde(zone: zoneID) else { return }
        hordeBest = (hordeBest ?? [:]).merging([zoneID: waves]) { _, new in new }
    }

    // MARK: Questions the views ask

    func bestHorde(zone zoneID: String) -> Int { hordeBest?[zoneID] ?? 0 }

    func killCount(_ enemyID: String) -> Int { kills[enemyID] ?? 0 }

    /// How many times this zone's current boss has been slain. A player who beat
    /// the old boss there hasn't met the new one, so its card must stay a
    /// silhouette: every boss kill also counts in `kills`, and the smaller of
    /// the two numbers can't include anyone else.
    func bossKillCount(zone zoneID: String) -> Int {
        guard let boss = DungeonGame.zoneBossEnemies[zoneID] else { return 0 }
        return min(bossKills[zoneID] ?? 0, killCount(boss.id))
    }

    func hasFound(_ baseName: String, rarity: ItemRarity) -> Bool {
        gear[baseName]?.contains(rarity.rawValue) ?? false
    }

    /// How many gear + rarity combinations have been found, out of how many exist.
    var gearProgress: (found: Int, total: Int) {
        let total = EquipmentDrop.codexEntries.count * ItemRarity.allCases.count
        let found = EquipmentDrop.codexEntries.reduce(0) { sum, entry in
            sum + ItemRarity.allCases.filter { hasFound(entry.baseName, rarity: $0) }.count
        }
        return (found, total)
    }

    /// Monsters + zone bosses discovered, out of how many exist.
    var bestiaryProgress: (found: Int, total: Int) {
        // Bosses only ever fight as bosses, so each one counts once, as a boss.
        let ordinary = DungeonGame.zoneEnemyPools.values.flatMap { $0 }
        let monsters = ordinary.filter { killCount($0.id) > 0 }.count
        let bosses   = DungeonGame.zones.filter { bossKillCount(zone: $0.id) > 0 }.count
        return (monsters + bosses, ordinary.count + DungeonGame.zones.count)
    }
}

// MARK: - Store

extension Codex {
    static let storageKey = "com.oneMoreFloor.codex"

    // `defaults` is where it's stored: the app's own (.standard) in play,
    // a throwaway suite in tests so they never touch the real collection.

    static func load(from defaults: UserDefaults = .standard) -> Codex {
        guard let data = defaults.data(forKey: storageKey),
              let codex = try? JSONDecoder().decode(Codex.self, from: data)
        else { return Codex() }
        return codex
    }

    func save(to defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: Codex.storageKey)
        }
    }

    /// Wipes the collection (tests only).
    static func clear(in defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
    }
}
