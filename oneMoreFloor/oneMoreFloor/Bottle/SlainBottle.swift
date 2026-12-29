// SlainBottle.swift
// The bottle being filled right now. Pure data: no drawing, no physics, and
// no effect on gameplay. DungeonGame owns one and saves it with the run. When
// it's full it hands over a SealedBottle, which goes to the cellar (Cellar.swift).

import Foundation

/// `nonisolated`: plain data, safe to compare from any thread.
nonisolated struct SlainBottle: Codable, Equatable {

    /// How many enemies fit before the bottle is full.
    static let capacity = 50

    /// Enemies in the bottle (EnemyType ids), oldest first.
    private(set) var enemyIDs: [String] = []
    /// Which of those were bosses, as positions in `enemyIDs`. Bosses share
    /// their looks with ordinary monsters, so the id alone can't tell.
    private(set) var bossSlots: Set<Int> = []
    /// The shallowest and deepest floors in this bottle. Not first and last:
    /// a bottle outlives its hero, so one can hold floors 38, 39, then 1, 2, 3.
    private(set) var lowestFloor: Int?
    private(set) var deepestFloor: Int?

    init() {}

    var isFull: Bool { enemyIDs.count >= Self.capacity }

    // MARK: - Filling

    /// Drop one more enemy in. The enemy that fills the bottle also returns it,
    /// sealed, for the cellar. The full bottle stays on show until the next
    /// kill, which starts a fresh one, so you get to see it corked.
    mutating func add(_ enemyID: String, isBoss: Bool, floor: Int) -> SealedBottle? {
        if isFull { self = SlainBottle() }
        if isBoss { bossSlots.insert(enemyIDs.count) }
        enemyIDs.append(enemyID)
        lowestFloor  = min(lowestFloor ?? floor, floor)
        deepestFloor = max(deepestFloor ?? floor, floor)
        guard isFull else { return nil }
        return SealedBottle(enemyIDs: enemyIDs, bossSlots: bossSlots,
                            lowestFloor: lowestFloor ?? floor, deepestFloor: deepestFloor ?? floor)
    }

    // MARK: - Loading older saves

    /// Every field may be missing. This matters more than it looks: Swift's
    /// automatic decoder throws on a missing field, and a throw in here would
    /// make the *whole* run save fail to load, not just the bottle.
    init(from decoder: any Decoder) throws {
        let saved = try decoder.container(keyedBy: CodingKeys.self)
        enemyIDs     = try saved.decodeIfPresent([String].self, forKey: .enemyIDs) ?? []
        bossSlots    = try saved.decodeIfPresent(Set<Int>.self, forKey: .bossSlots) ?? []
        lowestFloor  = try saved.decodeIfPresent(Int.self, forKey: .lowestFloor)
        deepestFloor = try saved.decodeIfPresent(Int.self, forKey: .deepestFloor)
    }
}
