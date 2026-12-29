// HordeFight.swift
// The rules of a horde, with no drawing in them.
//
// Why it's separate: the old raid mixed the rules with the sprites, so the
// only way to check the balance was a Python copy of it. Here the fight is plain
// data that moves forward when you call step(). The scene draws what it finds and
// plays the events; tests can run a whole horde in a blink.
//
// The numbers come from a playable mockup Josh approved on 2026-12-28. The plan is
// OVERHAUL.md 3q, and HordeFightTests checks the balance by playing whole hordes.

import Foundation

// MARK: - Tuning knobs

enum HordeKnobs {
    // A horde enemy gets a share of a normal floor enemy's stats, because they
    // come in crowds. Every wave is then 14% stronger than the last, which is
    // what makes sure the horde always wins in the end.
    static let hpShare = 0.36
    static let atkShare = 0.56
    static let growth = 1.14
    static let bossHp = 4.0
    static let bossAtk = 1.5

    static let firstWaveSize = 4
    static let biggestWave = 12
    static let bossEvery = 5

    /// Seconds between waves, whether or not the last one is dead.
    static let drum = 13.0
    /// Emptying the room early brings the next drum forward to this.
    static let drumAfterClear = 2.4
    static let clearHeal = 0.06

    static let onScreen = 10
    /// Only the first six places can reach the hero.
    static let attackers = 6
    /// A swing also clips the enemy beside its target for this share.
    static let cleave = 0.5
    static let burstTargets = 3

    static let heavyChance = 0.10
    static let bossHeavyChance = 0.35
    static let heavyMultiplier = 1.5
    static let heavyWindup = 0.9
    static let dodgeWindow = 0.5
    static let dodgeCooldown = 1.2

    static let swing = 0.9
    static let tapGap = 0.25
    static let reach = 170.0
    static let walkSpeed = 80.0
    static let doorX = 285.0
    static let gateGap = 0.3

    /// Where the crowd stands, in the scene's units: x, and rank (0 back, 2 front).
    static let spots: [(x: Double, rank: Int)] = [
        (90, 1), (103, 0), (103, 2), (126, 1), (139, 0),
        (139, 2), (162, 1), (176, 0), (176, 2), (200, 1),
    ]
}

// MARK: - Rewards

enum HordeRewards {
    /// Shards for holding `waves`. `prize` is what a full three-wave raid used to
    /// pay, and five waves pay exactly that. Each wave is worth more than the last.
    static func shards(prize: Int, wavesHeld: Int) -> Int {
        Int((Double(prize * wavesHeld * (wavesHeld + 1)) / 30).rounded())
    }

    /// Each level's trophies, by waves held.
    enum Trophy: Int, CaseIterable {
        case bronze = 5, silver = 10, gold = 15
        var name: String {
            switch self {
            case .bronze: return "Bronze"
            case .silver: return "Silver"
            case .gold:   return "Gold"
            }
        }
    }
    static func trophy(wavesHeld: Int) -> Trophy? { Trophy.allCases.last { wavesHeld >= $0.rawValue } }
    static func nextTrophy(after waves: Int) -> Trophy? { Trophy.allCases.first { waves < $0.rawValue } }
}

// MARK: - Who is fighting

/// The hero's numbers, copied in when the horde starts.
struct HordeHero {
    var maxHp: Int, atk: Int, def: Int
    var critChance: Double
    var ability: AbilityEffect
    var abilityCooldown: Double

    // Blessings that do something in a crowd (formulas in BlessingCombat).
    var splash = 0.0      // War Surge: the enemy beside the target takes this much more
    var thorns = 0.0      // Thorn Mantle: share of a hit thrown back at the attacker
    var killHeal = 0.0    // Blood Rush: share of max HP restored per kill
}

/// One kind of enemy, already scaled to the floor (a normal enemy's full stats).
struct HordeFoeKind: Equatable { var id: String; var hp: Int; var atk: Int }

/// One enemy in the crowd. A class, so the scene can hold on to "this one".
final class HordeFoe {
    let id: Int, kind: String, isBoss: Bool, wave: Int, maxHp: Int, atk: Double
    fileprivate(set) var hp: Int
    fileprivate(set) var x = HordeKnobs.doorX
    fileprivate(set) var spot = -1
    fileprivate(set) var rank = 1
    fileprivate(set) var isWalking = true
    /// Seconds left before a heavy lands; 0 when it isn't winding one up.
    fileprivate(set) var windup = 0.0
    fileprivate var timer: Double

    init(id: Int, kind: String, isBoss: Bool, wave: Int, hp: Int, atk: Double, timer: Double) {
        self.id = id; self.kind = kind; self.isBoss = isBoss; self.wave = wave
        self.hp = hp; self.maxHp = hp; self.atk = atk; self.timer = timer
    }
}

// MARK: - The fight

final class HordeFight {
    enum Ending { case left, overrun }

    /// What just happened, for the scene to animate. Collected by takeEvents().
    enum Event {
        case waveArrived(Int, boss: Bool), waveHeld(Int), roomCleared(healed: Int)
        case heroSwung, foeHit(HordeFoe, damage: Int, crit: Bool), foeDied(HordeFoe)
        case foeSwung(HordeFoe), windup(HordeFoe), heroHurt(Int, heavy: Bool), dodged(heavy: Bool)
        case abilityUsed, healed(Int), ended(Ending)
    }

    let hero: HordeHero
    private let pool: [HordeFoeKind]
    private let boss: HordeFoeKind
    private var random: () -> Double

    private(set) var heroHp: Int
    private(set) var wave = 0
    private(set) var wavesHeld = 0
    private(set) var kills = 0
    /// Waves held that a boss was leading. Each one pays a piece of boss loot.
    private(set) var bossWavesHeld = 0
    private(set) var ending: Ending?
    private(set) var foes: [HordeFoe] = []      // in the room
    private(set) var door: [HordeFoe] = []      // waiting outside
    private(set) var upcoming: [HordeFoe] = []  // the next wave; the Duo shows it
    private(set) var focus: HordeFoe?

    // Every clock counts down to zero.
    private(set) var drum = 1.2
    private(set) var abilityRemaining = 0.0
    private(set) var guardRemaining = 0.0
    private(set) var dodgeRemaining = 0.0
    private var dodgeCooldown = 0.0, swing = 0.4, tapGap = 0.0, gate = 0.0
    private var leftInWave: [Int: Int] = [:]
    private var roomWasCleared = false
    private var nextID = 0
    private var events: [Event] = []

    /// `random` returns 0..<1. Tests pass a seeded one so a fight can be repeated.
    init(hero: HordeHero, heroHp: Int, pool: [HordeFoeKind], boss: HordeFoeKind,
         random: @escaping () -> Double = { Double.random(in: 0..<1) }) {
        precondition(!pool.isEmpty, "A horde needs at least one kind of enemy")
        self.hero = hero; self.heroHp = min(hero.maxHp, max(1, heroHp))
        self.pool = pool; self.boss = boss; self.random = random
        upcoming = lineup(for: 1)
    }

    var crowd: Int { foes.count + door.count }
    var isHeavyComing: Bool { foes.contains { $0.windup > 0 } }
    func takeEvents() -> [Event] { defer { events = [] }; return events }

    // MARK: What the player can do

    /// Tap an enemy to focus it, or anywhere to strike whoever is closest.
    func tap(_ foe: HordeFoe? = nil) {
        guard ending == nil else { return }
        if let foe, foes.contains(where: { $0 === foe }) { focus = foe }
        if tapGap == 0, strike() { tapGap = HordeKnobs.tapGap }
    }

    @discardableResult func dodge() -> Bool {
        guard ending == nil, dodgeCooldown == 0 else { return false }
        dodgeRemaining = HordeKnobs.dodgeWindow
        dodgeCooldown = HordeKnobs.dodgeCooldown
        return true
    }

    /// Returns false, and keeps the cooldown, when a burst has nobody to hit.
    @discardableResult func useAbility() -> Bool {
        guard ending == nil, abilityRemaining == 0 else { return false }
        switch hero.ability {
        case .burst(let hits):
            guard !inReach().isEmpty else { return false }
            for _ in 0..<hits { inReach().prefix(HordeKnobs.burstTargets).forEach { hit($0) } }
        case .heal(let fraction):
            events.append(.healed(heal(fraction)))
        case .guardUp(let seconds, _):
            guardRemaining = seconds
        }
        abilityRemaining = hero.abilityCooldown
        events.append(.abilityUsed)
        return true
    }

    func leave() { end(.left) }

    // MARK: Time

    func step(_ dt: Double) {
        guard ending == nil else { return }
        func tick(_ clock: inout Double) { clock = max(0, clock - dt) }
        tick(&drum); tick(&swing); tick(&tapGap); tick(&gate)
        tick(&abilityRemaining); tick(&guardRemaining); tick(&dodgeRemaining); tick(&dodgeCooldown)

        if drum == 0 { startWave() }
        admitFromDoor()
        if swing == 0 { strike() }
        for foe in foes {
            advance(foe, dt)
            if ending != nil { return }
        }
        breatherIfCleared()
    }

    // MARK: Waves

    private func lineup(for wave: Int) -> [HordeFoe] {
        let size = min(HordeKnobs.biggestWave, HordeKnobs.firstWaveSize + wave - 1)
        let hasBoss = wave % HordeKnobs.bossEvery == 0
        let strength = pow(HordeKnobs.growth, Double(wave - 1))
        // The boss brings two fewer friends.
        return (0..<(hasBoss ? size - 2 : size)).map { i in
            let isBoss = hasBoss && i == 0
            let kind = isBoss ? boss : pool[min(pool.count - 1, Int(random() * Double(pool.count)))]
            nextID += 1
            let hp = Double(kind.hp) * HordeKnobs.hpShare * strength * (isBoss ? HordeKnobs.bossHp : 1)
            let atk = Double(kind.atk) * HordeKnobs.atkShare * strength * (isBoss ? HordeKnobs.bossAtk : 1)
            return HordeFoe(id: nextID, kind: kind.id, isBoss: isBoss, wave: wave,
                            hp: max(1, Int(hp.rounded())), atk: atk, timer: 0.6 + random() * 0.9)
        }
    }

    private func startWave() {
        wave += 1
        leftInWave[wave] = upcoming.count
        door += upcoming
        events.append(.waveArrived(wave, boss: upcoming.contains { $0.isBoss }))
        upcoming = lineup(for: wave + 1)
        drum = HordeKnobs.drum
        roomWasCleared = false
    }

    private func isFree(_ spot: Int) -> Bool { !foes.contains { $0.spot == spot } }

    /// Whoever is behind an empty place in their own rank steps up, then one more
    /// comes in from the door.
    private func admitFromDoor() {
        let spots = HordeKnobs.spots
        for foe in foes {
            if let closer = (0..<foe.spot).first(where: { spots[$0].rank == foe.rank && isFree($0) }) { foe.spot = closer }
        }
        guard gate == 0, !door.isEmpty, foes.count < HordeKnobs.onScreen,
              let spot = spots.indices.first(where: isFree) else { return }
        let foe = door.removeFirst()
        foe.spot = spot; foe.rank = spots[spot].rank
        foes.append(foe)
        gate = HordeKnobs.gateGap
    }

    private func breatherIfCleared() {
        guard wave > 0, crowd == 0, !roomWasCleared else { return }
        roomWasCleared = true
        drum = min(drum, HordeKnobs.drumAfterClear)
        events.append(.roomCleared(healed: heal(HordeKnobs.clearHeal)))
    }

    // MARK: Hero

    private func inReach() -> [HordeFoe] { foes.filter { $0.x <= HordeKnobs.reach }.sorted { $0.x < $1.x } }

    @discardableResult private func strike() -> Bool {
        let near = inReach()
        guard let target = near.first(where: { $0 === focus }) ?? near.first else { return false }
        swing = HordeKnobs.swing
        events.append(.heroSwung)
        func gap(_ foe: HordeFoe) -> Double { hypot(foe.x - target.x, Double(foe.rank - target.rank) * 14) }
        let beside = near.filter { $0 !== target }.min { gap($0) < gap($1) }
        hit(target)
        if let beside { hit(beside, share: HordeKnobs.cleave + hero.splash) }
        return true
    }

    private func hit(_ foe: HordeFoe, share: Double = 1) {
        let crit = random() < hero.critChance
        let damage = max(1, Int((Double(hero.atk) * share * (crit ? 2 : 1)).rounded()))
        foe.hp = max(0, foe.hp - damage)
        events.append(.foeHit(foe, damage: damage, crit: crit))
        guard foe.hp == 0 else { return }

        foes.removeAll { $0 === foe }
        if focus === foe { focus = nil }
        kills += 1
        events.append(.foeDied(foe))
        let bloodRush = BlessingCombat.killHeal(maxHp: hero.maxHp, fraction: hero.killHeal)
        if bloodRush > 0 {
            heroHp = min(hero.maxHp, heroHp + bloodRush)
            events.append(.healed(bloodRush))
        }
        // A wave is held once everyone who came with it is dead.
        leftInWave[foe.wave, default: 0] -= 1
        if leftInWave[foe.wave] == 0 {
            wavesHeld += 1
            if foe.wave % HordeKnobs.bossEvery == 0 { bossWavesHeld += 1 }
            events.append(.waveHeld(foe.wave))
        }
    }

    @discardableResult private func heal(_ fraction: Double) -> Int {
        let amount = Int((Double(hero.maxHp) * fraction).rounded())
        heroHp = min(hero.maxHp, heroHp + amount)
        return amount
    }

    // MARK: Enemies

    private func advance(_ foe: HordeFoe, _ dt: Double) {
        let far = foe.x - HordeKnobs.spots[foe.spot].x
        foe.x -= min(max(far, 0), HordeKnobs.walkSpeed * dt)
        foe.isWalking = far > 1

        if foe.windup > 0 {
            foe.windup = max(0, foe.windup - dt)
            if foe.windup == 0 { attack(foe, heavy: true) }
            return
        }
        guard !foe.isWalking, foe.spot < HordeKnobs.attackers else { return }
        foe.timer -= dt
        guard foe.timer <= 0 else { return }
        foe.timer = foe.isBoss ? 2.2 : 1.6

        // One heavy at a time, or nobody could tell which "!" to answer.
        let chance = foe.isBoss ? HordeKnobs.bossHeavyChance : HordeKnobs.heavyChance
        if !isHeavyComing, random() < chance {
            foe.windup = HordeKnobs.heavyWindup
            events.append(.windup(foe))
        } else {
            attack(foe, heavy: false)
        }
    }

    private func attack(_ foe: HordeFoe, heavy: Bool) {
        events.append(.foeSwung(foe))
        if dodgeRemaining > 0 { events.append(.dodged(heavy: heavy)); return }
        var damage = max(1, foe.atk * (heavy ? HordeKnobs.heavyMultiplier : 1) - Double(hero.def))
        if guardRemaining > 0, case .guardUp(_, let reduction) = hero.ability { damage *= 1 - reduction }
        let whole = max(1, Int(damage.rounded()))
        heroHp = max(0, heroHp - whole)
        events.append(.heroHurt(whole, heavy: heavy))
        // Thorns can't land the killing blow, same as in the dungeon.
        foe.hp -= BlessingCombat.thornsReflect(incoming: whole, fraction: hero.thorns, attackerHp: foe.hp)
        if heroHp == 0 { end(.overrun) }
    }

    private func end(_ how: Ending) {
        guard ending == nil else { return }
        ending = how
        events.append(.ended(how))
    }
}
