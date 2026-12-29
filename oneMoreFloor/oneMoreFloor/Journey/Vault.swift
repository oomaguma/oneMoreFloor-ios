// Vault.swift
// Where everything a hero has waits while another hero starts from nothing.
//
// Every journey begins with nothing: no gold, no gear, no soul shard power, no
// legacy bonuses. The next hero has to earn their own way down. But nothing is
// ever taken away. Starting a journey carries it all in here, and the next run in
// Endless carries it all back out.
//
// Only gold and gear need a place to wait. Shards, shard upgrades and legacy
// bonuses are never spent by a journey, so they stay where they are and simply
// don't count until then (DungeonGame.usesCarriedPower).
//
// The vault is part of the run save, on purpose: gear moves between the hero and
// the vault, and both halves of that move have to be saved in the same moment, or a
// crash in between could lose it or copy it.

import Foundation

struct Vault: Codable, Equatable {
    private(set) var gold = 0
    private(set) var gear: [Equipment] = []

    var isEmpty: Bool { gold == 0 && gear.isEmpty }

    mutating func store(gold: Int, gear: [Equipment]) {
        self.gold += gold
        self.gear += gear
    }

    /// Hands everything over and leaves the vault empty.
    mutating func takeAll() -> (gold: Int, gear: [Equipment]) {
        defer { self = Vault() }
        return (gold, gear)
    }
}
