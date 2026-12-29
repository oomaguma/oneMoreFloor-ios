//
//  BlessingCombatTests.swift
//  oneMoreFloorTests
//
//  Covers the special-blessing math (Thorn Mantle thorns, Blood Rush kill-heal)
//  that both the dungeon and hordes share. War Surge only matters in a crowd, so
//  it's checked in HordeFightTests, by playing hordes with and without it.
//

import Testing
import Foundation
@testable import oneMoreFloor

struct BlessingCombatTests {

    // MARK: - Thorn Mantle (reflect)

    @Test func thornsReflectAShareOfTheHit() {
        // 20% of a 30-damage hit → 6.
        #expect(BlessingCombat.thornsReflect(incoming: 30, fraction: 0.20, attackerHp: 100) == 6)
    }

    @Test func thornsNeverLandTheKillingBlow() {
        // Attacker at 4 HP would take 6 — capped to 3 so it survives at 1.
        #expect(BlessingCombat.thornsReflect(incoming: 30, fraction: 0.20, attackerHp: 4) == 3)
        // Already at 1 HP: nothing to reflect.
        #expect(BlessingCombat.thornsReflect(incoming: 30, fraction: 0.20, attackerHp: 1) == 0)
    }

    @Test func noThornsWithoutTheBlessing() {
        #expect(BlessingCombat.thornsReflect(incoming: 30, fraction: 0, attackerHp: 100) == 0)
    }

    // MARK: - Blood Rush (heal on kill)

    @Test func killHealIsAShareOfMaxHp() {
        // 8% of 150 max HP → 12.
        #expect(BlessingCombat.killHeal(maxHp: 150, fraction: 0.08) == 12)
    }

    @Test func noKillHealWithoutTheBlessing() {
        #expect(BlessingCombat.killHeal(maxHp: 150, fraction: 0) == 0)
    }
}
