//
//  HordeFightTests.swift
//  oneMoreFloorTests
//
//  The horde's rules, checked by playing whole hordes. HordeFight has no drawing
//  in it, so a one-minute fight takes a few milliseconds here.
//
//  The balance test is the important one: if someone changes a knob, it says what
//  that did to a player who taps lazily, and to one who taps like mad.
//

import Testing
import Foundation
@testable import oneMoreFloor

struct HordeFightTests {

    // MARK: - Helpers

    /// Repeatable random numbers (SplitMix64), so a failing fight fails again.
    private func seeded(_ seed: UInt64) -> () -> Double {
        var state = seed
        return {
            state &+= 0x9E3779B97F4A7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return Double((z ^ (z >> 31)) >> 11) / 9007199254740992
        }
    }

    /// A Soldier who belongs on floor 16 of the Crypts, against the real roster.
    private func fight(_ seed: UInt64, power: Double = 1,
                       tweak: (inout HordeHero) -> Void = { _ in }) throws -> HordeFight {
        func kind(_ type: EnemyType) -> HordeFoeKind {
            HordeFoeKind(id: type.id, hp: type.hp(floor: 16), atk: type.atk(floor: 16))
        }
        var hero = HordeHero(maxHp: Int(278 * power), atk: Int(16 * power), def: Int(8 * power),
                             critChance: 0.1, ability: .burst(hits: 3), abilityCooldown: 12)
        tweak(&hero)
        return HordeFight(hero: hero, heroHp: hero.maxHp,
                          pool: try #require(DungeonGame.zoneEnemyPools["crypts"]).map(kind),
                          boss: kind(try #require(DungeonGame.zoneBossEnemies["crypts"])),
                          random: seeded(seed))
    }

    /// Plays to the end. `taps` per second, and how often a heavy gets dodged.
    /// `watch` sees every frame.
    private func play(_ fight: HordeFight, seed: UInt64, taps: Double, dodges: Double,
                      watch: (HordeFight) -> Void = { _ in }) {
        let roll = seeded(seed &+ 999)
        let frame = 1 / 30.0
        var untilTap = 0.0, answered = 0, time = 0.0
        while fight.ending == nil && time < 900 {
            fight.step(frame)
            time += frame
            watch(fight)
            guard taps > 0 else { continue }
            untilTap -= frame
            if untilTap <= 0 { untilTap = 1 / taps; fight.tap() }
            if let heavy = fight.foes.first(where: { $0.windup > 0 }) {
                if heavy.windup < 0.3, answered != heavy.id {
                    answered = heavy.id
                    if roll() < dodges { fight.dodge() }
                }
            } else {
                answered = 0
            }
            fight.useAbility()
        }
    }

    private func medianWaves(taps: Double, dodges: Double, power: Double = 1) throws -> Int {
        let waves: [Int] = try (1...60).map { (seed: UInt64) in
            let fight = try fight(seed, power: power)
            play(fight, seed: seed, taps: taps, dodges: dodges)
            #expect(fight.ending == .overrun)   // nobody lasts forever
            return fight.wavesHeld
        }
        return waves.sorted()[waves.count / 2]
    }

    // MARK: - Balance

    @Test func tappingIsWorthIt() throws {
        #expect(try (2...4).contains(medianWaves(taps: 0, dodges: 0)))
        #expect(try (4...6).contains(medianWaves(taps: 2, dodges: 0.6)))
        #expect(try (6...8).contains(medianWaves(taps: 4, dodges: 0.9)))
    }

    @Test func evenAGiantIsOverrunInTheEnd() throws {
        #expect(try (15...24).contains(medianWaves(taps: 4, dodges: 0.9, power: 5)))
    }

    // MARK: - The crowd

    @Test func theRoomNeverOverflowsAndHeaviesComeOneAtATime() throws {
        for seed: UInt64 in 1...20 {
            let fight = try fight(seed, power: 2)
            play(fight, seed: seed, taps: 4, dodges: 0.9) { fight in
                #expect(fight.foes.count <= HordeKnobs.onScreen)
                #expect(fight.foes.filter { $0.windup > 0 }.count <= 1)
                #expect(Set(fight.foes.map(\.spot)).count == fight.foes.count)   // no one shares a place
            }
        }
    }

    @Test func theNextWaveIsTheOneThatWasWaiting() throws {
        let fight = try fight(5)
        let waiting = fight.upcoming.map(\.id)
        while fight.wave == 0 { fight.step(1 / 30.0) }
        #expect((fight.foes + fight.door).map(\.id) == waiting)
    }

    @Test func aBossLeadsEveryFifthWaveAndIsCounted() throws {
        let fight = try fight(7, power: 5)
        play(fight, seed: 7, taps: 4, dodges: 0.9)
        #expect(fight.wavesHeld >= 10)
        #expect(fight.bossWavesHeld >= 2)
        #expect(fight.bossWavesHeld <= fight.wave / HordeKnobs.bossEvery)
    }

    // MARK: - Leaving

    @Test func leavingStopsEverything() throws {
        let fight = try fight(3)
        for _ in 0..<200 { fight.step(1 / 30.0) }
        let hp = fight.heroHp
        fight.leave()
        for _ in 0..<200 { fight.step(1 / 30.0); fight.tap() }
        #expect(fight.ending == .left)
        #expect(fight.heroHp == hp)
    }

    // MARK: - Abilities and blessings

    @Test func aBurstWithNobodyInReachKeepsItsCooldown() throws {
        let fight = try fight(4)
        #expect(fight.useAbility() == false)
        #expect(fight.abilityRemaining == 0)
    }

    /// Same fight, same dice, with and without the blessing.
    private func waves(with tweak: @escaping (inout HordeHero) -> Void) throws -> Int {
        try (1...40).reduce(0) { (sum: Int, seed: UInt64) in
            let fight = try fight(seed, tweak: tweak)
            play(fight, seed: seed, taps: 2, dodges: 0.6)
            return sum + fight.wavesHeld
        }
    }

    @Test func everyCrowdBlessingHelps() throws {
        let plain = try waves { _ in }
        #expect(try waves { $0.splash = 0.40 } > plain)
        #expect(try waves { $0.thorns = 0.20 } > plain)
        #expect(try waves { $0.killHeal = 0.08 } > plain)
    }

    // MARK: - Rewards

    @Test func fiveWavesPayWhatAWholeRaidDid() {
        #expect(HordeRewards.shards(prize: 10, wavesHeld: 0) == 0)
        #expect(HordeRewards.shards(prize: 10, wavesHeld: 5) == 10)
        #expect(HordeRewards.shards(prize: 10, wavesHeld: 10) == 37)
    }

    @Test func trophiesComeAtFiveTenAndFifteen() {
        #expect(HordeRewards.trophy(wavesHeld: 4) == nil)
        #expect(HordeRewards.trophy(wavesHeld: 5) == .bronze)
        #expect(HordeRewards.trophy(wavesHeld: 14) == .silver)
        #expect(HordeRewards.trophy(wavesHeld: 40) == .gold)
        #expect(HordeRewards.nextTrophy(after: 5) == .silver)
        #expect(HordeRewards.nextTrophy(after: 15) == nil)
    }
}
