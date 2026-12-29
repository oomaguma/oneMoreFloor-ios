// HordeGame.swift
// The horde's place in a run: when the drums start, the stand or hide choice,
// and what the hero walks away with. The fight itself is HordeFight.
//
// Two promises hold everywhere in here:
//   • A horde never touches the unbanked pot. It wasn't the player's choice to
//     meet one, so it can't cost them gold.
//   • Whatever waves you held are yours, however it ends: walking away, being
//     overrun, or closing the app.

import Foundation

// MARK: - When the drums start

enum HordeDrums {
    /// Chance per floor cleared, multiplied by greed. Greed attracts the horde.
    static let chancePerFloor = 0.08
    /// At least this many floors from one horde to the next roll.
    static let quietFloors = 8
    /// Floors of warning, so there's time to rest (or to get greedy).
    static let warning = 2
    /// Come back after this long away and a horde is on its way.
    static let longAway: TimeInterval = 4 * 3600
    /// On AUTO the choice makes itself after this long, so AUTO never gets stuck.
    static let autoHideSeconds = 15

    /// Should the drums start now that the hero stands on `floor`?
    /// `roll` is a random number from 0 up to 1.
    static func shouldStart(floor: Int, greed: Double, floorsSinceHorde: Int, isDue: Bool, roll: Double) -> Bool {
        guard floorsSinceHorde >= quietFloors else { return false }
        // Look at where it would arrive: never in a boss room, and never on the
        // floor right after one, because that's where the camp is.
        let arrival = floor + warning
        guard !DungeonGame.isBoss(floor: arrival), !DungeonGame.isBoss(floor: arrival - 1) else { return false }
        return isDue || roll < chancePerFloor * greed
    }
}

// MARK: - A horde in progress, and how it ended

/// Saved with the run, so closing the app keeps the waves you held.
struct HordeProgress: Codable, Equatable {
    /// What five waves are worth. Fixed when the horde arrives.
    let prize: Int
    var wavesHeld = 0
    var bossWavesHeld = 0
    var kills = 0
    var heroHp: Int
    /// The hero fell. Saved right away, so quitting during the fall can't undo it.
    var isOverrun = false

    var shards: Int { HordeRewards.shards(prize: prize, wavesHeld: wavesHeld) }
}

/// For the result card. Everything in it has already been paid.
struct HordeOutcome: Equatable {
    let isOverrun: Bool
    let wavesHeld: Int
    let kills: Int
    let shards: Int
    let loot: [Equipment]
    let best: Int
    let isNewBest: Bool
    /// Only when this horde earned it, not when the player already had it.
    let newTrophy: HordeRewards.Trophy?
}

// MARK: - In the run

extension DungeonGame {

    /// The card, the fight or its result is up, so the dungeon waits.
    var isHordeInTheWay: Bool { isHordeWaiting || horde != nil || hordeOutcome != nil }

    /// Five waves pay what a whole raid used to: a third of the floor, times greed.
    var hordePrize: Int { Int((Double(max(5, currentFloor / 3)) * greedMultiplier).rounded()) }

    /// Called once for every floor cleared while playing. The offline climb never
    /// calls it: there are no hordes while the player isn't looking.
    func hordeFloorCleared(tutorialDone: Bool = TutorialStep.current == .done,
                           roll: Double = .random(in: 0..<1)) {
        floorsSinceHorde += 1
        if let left = hordeDrums {
            hordeDrums = left > 1 ? left - 1 : nil
            if left <= 1 {
                isHordeWaiting = true
                log("🥁 The horde is here.")
            }
        } else if tutorialDone, HordeDrums.shouldStart(floor: currentFloor, greed: greedMultiplier,
                                                       floorsSinceHorde: floorsSinceHorde,
                                                       isDue: isHordeDue, roll: roll) {
            hordeDrums = HordeDrums.warning
            isHordeDue = false
            log("🥁 Drums in the deep. A horde is \(HordeDrums.warning) floors away.")
        }
    }

    // MARK: Stand or hide

    func hideFromHorde(onItsOwn: Bool = false) {
        guard isHordeWaiting else { return }
        Analytics.hordeChoice(onItsOwn ? "auto_hide" : "hide", floor: currentFloor, greed: greedMultiplier)
        isHordeWaiting = false
        floorsSinceHorde = 0
        log("You hold your breath. The horde passes by.")
    }

    func standAgainstHorde() {
        guard isHordeWaiting else { return }
        Analytics.hordeChoice("stand", floor: currentFloor, greed: greedMultiplier)
        isHordeWaiting = false
        floorsSinceHorde = 0
        horde = HordeProgress(prize: hordePrize, heroHp: heroHp)
        save()
        log("⚔️ You stand your ground.")
    }

    /// The fight, set up with this hero and this floor's enemies.
    func makeHordeFight() -> HordeFight {
        let floor = currentFloor
        func kind(_ type: EnemyType, isBoss: Bool = false) -> HordeFoeKind {
            // Past floor 70 enemies borrow deeper numbers, here as everywhere.
            let strength = Journey.strength(of: type, floor: floor, isBoss: isBoss)
            return HordeFoeKind(id: type.id, hp: strength.hp(floor: floor), atk: strength.atk(floor: floor))
        }
        let pool = DungeonGame.zoneEnemyPools[currentZone.id] ?? [.skeleton]
        let ability = character.signatureAbility
        return HordeFight(
            hero: HordeHero(maxHp: heroMaxHp, atk: heroAtk, def: heroDef, critChance: heroCritChance,
                            ability: ability.effect, abilityCooldown: ability.cooldown * abilityCooldownScale,
                            splash: splashFraction, thorns: thornsFraction, killHeal: killHealFraction),
            heroHp: horde?.heroHp ?? heroHp,
            pool: pool.map { kind($0) },
            boss: kind(DungeonGame.zoneBossEnemies[currentZone.id] ?? pool[0], isBoss: true))
    }

    // MARK: While it runs

    func recordHorde(_ fight: HordeFight, saving: Bool) {
        guard horde != nil else { return }
        horde?.wavesHeld = fight.wavesHeld
        horde?.bossWavesHeld = fight.bossWavesHeld
        horde?.kills = fight.kills
        horde?.heroHp = fight.heroHp
        horde?.isOverrun = fight.ending == .overrun
        if saving { save() }
    }

    // MARK: How it ends

    /// Pays for every wave held. The result card only shows what happened here.
    func endHorde() {
        guard let run = horde else { return }
        horde = nil
        heroHp = run.isOverrun ? max(1, heroMaxHp / 3) : max(1, min(heroMaxHp, run.heroHp))
        soulShards += run.shards

        // Boss loot for every boss wave held. Greed improves the odds, as always.
        let loot = (0..<run.bossWavesHeld).compactMap { _ in
            EquipmentDrop.rollBoss(floor: currentFloor, luck: greedMultiplier)
        }
        loot.forEach { receiveDrop($0) }
        // The result card shows the loot, so it doesn't need its banner as well.
        if !loot.isEmpty { pendingDrop = nil }

        let previous = codex.bestHorde(zone: currentZone.id)
        recordBestHorde(run.wavesHeld)
        let trophy = HordeRewards.trophy(wavesHeld: run.wavesHeld)
        hordeOutcome = HordeOutcome(
            isOverrun: run.isOverrun, wavesHeld: run.wavesHeld, kills: run.kills, shards: run.shards, loot: loot,
            best: max(previous, run.wavesHeld), isNewBest: run.wavesHeld > previous,
            newTrophy: trophy == HordeRewards.trophy(wavesHeld: previous) || run.wavesHeld <= previous ? nil : trophy)
        Analytics.hordeEnded(overrun: run.isOverrun, waves: run.wavesHeld, kills: run.kills,
                             floor: currentFloor, shards: run.shards)
        log("🥁 Horde over: \(run.wavesHeld) wave\(run.wavesHeld == 1 ? "" : "s") held, +\(run.shards) shards.")
        save()
    }

    func dismissHordeOutcome() { hordeOutcome = nil }

    /// A new run starts quiet.
    func clearHorde() {
        hordeDrums = nil
        isHordeWaiting = false
        isHordeDue = false
        floorsSinceHorde = 0
        horde = nil
        hordeOutcome = nil
    }

    /// The hero makes camp when the app closes, so a horde on its way gives up
    /// and comes back later. After a long time away one is due soon anyway,
    /// which gives the player something to do when they return.
    func hordeMissedWhileAway(seconds: TimeInterval) {
        if hordeDrums != nil || isHordeWaiting || seconds >= HordeDrums.longAway { isHordeDue = true }
        hordeDrums = nil
        isHordeWaiting = false
    }
}
