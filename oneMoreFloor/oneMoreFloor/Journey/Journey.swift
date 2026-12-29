// Journey.swift
// The two ways to go down: a JOURNEY, which ends, and ENDLESS, which doesn't.
//
// A journey is 70 numbered floors (seven levels of ten) and then one more:
// THE LAST FLOOR. It has no number, and somebody is waiting on it: the Keeper.
// Beat the Keeper and that hero's story is finished. The first ending, with
// any hero, opens Endless for good.
//
// Inside the code THE LAST FLOOR is simply floor 71 of a journey. That keeps all
// the "one floor deeper" math working. Players must never see that number, so
// anything on screen goes through DungeonGame.floorLabel instead of printing
// currentFloor.

import Foundation

// MARK: - Run Mode

/// Which kind of run this is. Saved by name, so never rename these.
enum RunMode: String, Codable {
    case journey, endless
}

// MARK: - The map

enum Journey {
    /// Seven levels of ten floors.
    static let numberedFloors = 70
    /// THE LAST FLOOR's place in the count (see the note at the top).
    static let lastFloor = numberedFloors + 1
    static let lastFloorName = "THE LAST FLOOR"

    /// The first journey's Keeper has no name and borrows a monster's body.
    /// (Later Keepers will be your own finished heroes: step 3 of the plan.)
    static let keeperName = "The Keeper"
    static let keeperBody = EnemyType.armoredSkeleton

    /// Which level a floor belongs to. The seven levels take turns forever, so
    /// Endless floor 71 is back at the Dungeon Entrance. The exception is a
    /// journey's THE LAST FLOOR, which is the far end of Hell's Gate.
    static func zone(forFloor floor: Int, mode: RunMode) -> Zone {
        let zones = DungeonGame.zones
        if mode == .journey && floor >= lastFloor { return zones[zones.count - 1] }
        return zones[(max(1, floor) - 1) / 10 % zones.count]
    }

    /// Whose numbers an enemy fights with.
    ///
    /// Usually its own. But past floor 70 the levels start over, and a Slime on
    /// floor 71 with Slime numbers has less than half the strength of what the
    /// hero just beat on floor 70. Endless would get *easier* as it began. So
    /// deeper down, enemies only look like themselves: they fight with the
    /// strength of Hell's Gate, exactly as deep floors always have.
    static func strength(of enemy: EnemyType, floor: Int, isBoss: Bool) -> EnemyType {
        guard floor > numberedFloors else { return enemy }
        if isBoss { return DungeonGame.zoneBossEnemies["hellgate"] ?? enemy }
        let pool = DungeonGame.zoneEnemyPools["hellgate"] ?? [enemy]
        // The same monster always borrows from the same Hell's Gate monster, so
        // a kind of enemy that hits hard keeps hitting hard.
        let place = EnemyType.all.firstIndex { $0.id == enemy.id } ?? 0
        return pool[place % pool.count]
    }
}

// MARK: - Away Forecast

/// What's going to happen first while the app is closed. It decides which
/// notification to schedule.
enum AwayForecast: Equatable {
    case falls(after: TimeInterval)
    case reachesLastDoor(after: TimeInterval)
    /// Still climbing when the offline window runs out.
    case keepsClimbing
}
