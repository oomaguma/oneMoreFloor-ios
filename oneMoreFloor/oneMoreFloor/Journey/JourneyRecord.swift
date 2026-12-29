// JourneyRecord.swift
// Which heroes have finished their journey, and whether Endless is open.
//
// Stored under its own key, like the codex and the Hall of the Fallen, and
// NOT inside the run save. An ending takes hours to earn, so nothing that
// resets a run (or erases the save) may take one away.

import Foundation

struct JourneyRecord: Codable, Equatable {

    /// In the order they finished. Each hero appears once, however many times
    /// they've been down.
    private(set) var finishedHeroIDs: [String] = []
    private(set) var endlessUnlocked = false
    /// What each of them was wearing when they finished. Their portrait keeps it,
    /// and so will the Keeper they become (step 3 of the plan).
    private(set) var looks: [String: HeroLook] = [:]

    func hasFinished(_ heroID: String) -> Bool { finishedHeroIDs.contains(heroID) }

    /// Any ending opens Endless, for every hero.
    mutating func finish(_ heroID: String, wearing look: HeroLook? = nil) {
        if let look { looks[heroID] = look }
        if !hasFinished(heroID) { finishedHeroIDs.append(heroID) }
        endlessUnlocked = true
    }

    /// For players who had already gone past floor 70 before journeys existed,
    /// when we can't tell which hero did it.
    mutating func unlockEndless() { endlessUnlocked = true }

    // MARK: - Storage

    static let storageKey = "com.oneMoreFloor.journeyRecord"

    /// The saved record. The first time ever, there isn't one, so it's built
    /// from the Hall of the Fallen instead: a hero who fell deeper than
    /// THE LAST FLOOR had clearly made it past the end.
    ///
    /// That only happens once, and it has to. From now on, a deep fall can be
    /// an Endless run by a hero who never finished their own journey.
    static func load(from defaults: UserDefaults = .standard) -> JourneyRecord {
        if let data = defaults.data(forKey: storageKey),
           let record = try? JSONDecoder().decode(JourneyRecord.self, from: data) {
            return record
        }
        var record = JourneyRecord()
        // The Hall is newest first; endings are kept oldest first.
        for fall in HallOfTheFallen.load(from: defaults).reversed() {
            if fall.floor > Journey.lastFloor { record.finish(fall.characterID) }
            if fall.floor > Journey.numberedFloors { record.unlockEndless() }
        }
        record.save(to: defaults)
        return record
    }

    func save(to defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}
