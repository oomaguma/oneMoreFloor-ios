import Foundation

struct AnimationSpec {
    let imageName: String
    let frameCount: Int
    /// Heroes only: which gear to draw them in (see HeroLook). Enemies have none.
    var look: HeroLook? = nil
}

struct CharacterClass: Identifiable {
    let id: String
    let name: String
    let role: String
    let description: String
    let baseHP: Int
    let baseATK: Int
    let baseDEF: Int
    let baseRegen: Int
    // These change only through `wearing(_:)`, which returns a dressed copy.
    var idle: AnimationSpec
    var attacks: [AnimationSpec]
    var hurt: AnimationSpec
    var death: AnimationSpec
    var block: AnimationSpec?
    var heal: AnimationSpec?
    let projectile: String?
    let critChance: Double
    let blockChance: Double
    let healChance: Double

    init(id: String, name: String, role: String, description: String,
         baseHP: Int, baseATK: Int, baseDEF: Int, baseRegen: Int,
         idle: AnimationSpec, attacks: [AnimationSpec],
         hurt: AnimationSpec, death: AnimationSpec,
         block: AnimationSpec?, heal: AnimationSpec?,
         projectile: String? = nil,
         critChance: Double = 0.08, blockChance: Double = 0.0, healChance: Double = 0.0) {
        self.id = id; self.name = name; self.role = role; self.description = description
        self.baseHP = baseHP; self.baseATK = baseATK; self.baseDEF = baseDEF; self.baseRegen = baseRegen
        // Every hero sheet holds all the outfits, so everyone starts out in one.
        self.idle = idle.wearing(.plain); self.attacks = attacks.map { $0.wearing(.plain) }
        self.hurt = hurt.wearing(.plain); self.death = death.wearing(.plain)
        self.block = block?.wearing(.plain); self.heal = heal?.wearing(.plain)
        self.projectile = projectile
        self.critChance = critChance; self.blockChance = blockChance; self.healChance = healChance
    }
}

// MARK: - Active Ability
//
// Phase 2 gives every class one signature active ability on a cooldown — the
// tactical layer on top of tapping. Each leans into the class's identity (the
// Wizard nukes, the Priest heals, the Knight turtles), which is what finally
// makes the eight classes *play* differently, not just start differently.

enum AbilityEffect {
    /// Fire N immediate hero strikes at the enemy. Reuses the normal strike
    /// path, so each hit can crit and any of them can land the killing blow.
    case burst(hits: Int)
    /// Heal a fraction (0–1) of max HP.
    case heal(fraction: Double)
    /// Cut incoming damage by `reduction` (0–1) for a number of seconds.
    case guardUp(seconds: Double, reduction: Double)
}

struct Ability {
    let name: String
    let icon: String       // SF Symbol name
    let cooldown: Double    // seconds
    let effect: AbilityEffect
    let blurb: String       // one-line description for the UI
}

struct EnemyType: Identifiable {
    let id: String
    let name: String
    let hpBase: Int
    let hpPerFloor: Int
    let atkBase: Int
    let atkPerFloor: Int
    let idle: AnimationSpec
    let attacks: [AnimationSpec]
    let hurt: AnimationSpec
    let death: AnimationSpec
    let projectile: String?

    init(id: String, name: String,
         hpBase: Int, hpPerFloor: Int, atkBase: Int, atkPerFloor: Int,
         idle: AnimationSpec, attacks: [AnimationSpec],
         hurt: AnimationSpec, death: AnimationSpec,
         projectile: String? = nil) {
        self.id = id; self.name = name
        self.hpBase = hpBase; self.hpPerFloor = hpPerFloor
        self.atkBase = atkBase; self.atkPerFloor = atkPerFloor
        self.idle = idle; self.attacks = attacks; self.hurt = hurt; self.death = death
        self.projectile = projectile
    }

    func hp(floor: Int) -> Int { max(1, hpBase + floor * hpPerFloor) }
    func atk(floor: Int) -> Int { max(1, atkBase + floor * atkPerFloor) }

    // MARK: Boss scaling
    //
    // A boss is just a normal enemy on a multiple-of-10 floor with its stats
    // inflated. These two multipliers used to be written out by hand in three
    // different places (live combat, the offline simulation, and the
    // death-timing estimate). Keeping them here means a boss can never
    // accidentally be "2.5x as tough" in one place and "3x" in another.
    static let bossHpMultiplier  = 2.5
    static let bossAtkMultiplier = 1.5

    /// HP for this enemy on a given floor, already inflated if it's a boss fight.
    func scaledHp(floor: Int, isBoss: Bool) -> Int {
        isBoss ? Int(Double(hp(floor: floor)) * EnemyType.bossHpMultiplier) : hp(floor: floor)
    }

    /// ATK for this enemy on a given floor, already inflated if it's a boss fight.
    func scaledAtk(floor: Int, isBoss: Bool) -> Int {
        isBoss ? Int(Double(atk(floor: floor)) * EnemyType.bossAtkMultiplier) : atk(floor: floor)
    }
}

// MARK: - Legacy Bonus

struct LegacyBonus {
    let hp: Int
    let atk: Int
    let def: Int
    let regen: Int
    let critChance: Double

    var description: String {
        var parts: [String] = []
        if atk > 0        { parts.append("+\(atk) ATK") }
        if def > 0        { parts.append("+\(def) DEF") }
        if hp > 0         { parts.append("+\(hp) MaxHP") }
        if regen > 0      { parts.append("+\(regen) Regen/s") }
        if critChance > 0 { parts.append("+\(Int(critChance * 100))% Crit") }
        return parts.isEmpty ? "—" : parts.joined(separator: ", ")
    }
}

// MARK: - Characters

extension CharacterClass {
    static let all: [CharacterClass] = [
        soldier, knight, knightTemplar, swordsman, lancer, archer, wizard, priest
    ]

    var legacyBonus: LegacyBonus {
        switch id {
        case "soldier":       return LegacyBonus(hp: 0,  atk: 0, def: 0, regen: 0, critChance: 0.02)
        case "knight":        return LegacyBonus(hp: 0,  atk: 0, def: 1, regen: 0, critChance: 0.00)
        case "knightTemplar": return LegacyBonus(hp: 0,  atk: 0, def: 0, regen: 1, critChance: 0.00)
        case "swordsman":     return LegacyBonus(hp: 0,  atk: 1, def: 0, regen: 0, critChance: 0.00)
        case "lancer":        return LegacyBonus(hp: 0,  atk: 1, def: 0, regen: 0, critChance: 0.00)
        case "archer":        return LegacyBonus(hp: 0,  atk: 0, def: 0, regen: 0, critChance: 0.03)
        case "wizard":        return LegacyBonus(hp: 0,  atk: 2, def: 0, regen: 0, critChance: 0.00)
        case "priest":        return LegacyBonus(hp: 20, atk: 0, def: 0, regen: 0, critChance: 0.00)
        default:              return LegacyBonus(hp: 0,  atk: 0, def: 0, regen: 0, critChance: 0.00)
        }
    }

    /// The class's signature active ability (Phase 2). Numbers are first-draft
    /// and meant to be tuned in playtest.
    var signatureAbility: Ability {
        switch id {
        case "soldier":       return Ability(name: "Power Strike", icon: "burst.fill",             cooldown: 12, effect: .burst(hits: 3),                     blurb: "Unleash 3 rapid strikes")
        case "knight":        return Ability(name: "Shield Wall",  icon: "shield.lefthalf.filled", cooldown: 18, effect: .guardUp(seconds: 5, reduction: 0.7), blurb: "Block 70% of damage for 5s")
        case "knightTemplar": return Ability(name: "Lay on Hands", icon: "cross.fill",             cooldown: 16, effect: .heal(fraction: 0.40),               blurb: "Heal 40% of max HP")
        case "swordsman":     return Ability(name: "Blade Flurry", icon: "wind",                   cooldown: 14, effect: .burst(hits: 5),                     blurb: "A flurry of 5 strikes")
        case "lancer":        return Ability(name: "Impale",       icon: "arrow.up.forward",       cooldown: 13, effect: .burst(hits: 4),                     blurb: "A 4-hit reaching thrust")
        case "archer":        return Ability(name: "Arrow Volley", icon: "arrow.up.and.down",      cooldown: 13, effect: .burst(hits: 4),                     blurb: "Rain down 4 arrows")
        case "wizard":        return Ability(name: "Fireball",     icon: "flame.fill",             cooldown: 16, effect: .burst(hits: 6),                     blurb: "Incinerate for 6 hits")
        case "priest":        return Ability(name: "Divine Light", icon: "sparkles",               cooldown: 15, effect: .heal(fraction: 0.50),               blurb: "Heal 50% of max HP")
        default:              return Ability(name: "Power Strike", icon: "burst.fill",             cooldown: 12, effect: .burst(hits: 3),                     blurb: "Unleash 3 rapid strikes")
        }
    }

    static let soldier = CharacterClass(
        id: "soldier", name: "Soldier", role: "Warrior",
        description: "Balanced fighter with powerful three-hit combos.",
        baseHP: 120, baseATK: 9, baseDEF: 1, baseRegen: 0,
        idle:    AnimationSpec(imageName: "Soldier-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Soldier-Attack01", frameCount: 6),
                  AnimationSpec(imageName: "Soldier-Attack02", frameCount: 6),
                  AnimationSpec(imageName: "Soldier-Attack03", frameCount: 9)],
        hurt:  AnimationSpec(imageName: "Soldier-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Soldier-Death", frameCount: 4),
        block: nil, heal: nil,
        critChance: 0.10
    )

    static let knight = CharacterClass(
        id: "knight", name: "Knight", role: "Tank",
        description: "High HP and defense. Blocks some incoming strikes.",
        baseHP: 150, baseATK: 7, baseDEF: 3, baseRegen: 0,
        idle:    AnimationSpec(imageName: "Knight-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Knight-Attack01", frameCount: 7),
                  AnimationSpec(imageName: "Knight-Attack02", frameCount: 10),
                  AnimationSpec(imageName: "Knight-Attack03", frameCount: 11)],
        hurt:  AnimationSpec(imageName: "Knight-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Knight-Death", frameCount: 4),
        block: AnimationSpec(imageName: "Knight-Block", frameCount: 4),
        heal: nil,
        critChance: 0.07, blockChance: 0.25
    )

    static let knightTemplar = CharacterClass(
        id: "knightTemplar", name: "Knight Templar", role: "Paladin",
        description: "Holy warrior with innate regeneration.",
        baseHP: 160, baseATK: 7, baseDEF: 4, baseRegen: 1,
        idle:    AnimationSpec(imageName: "Knight Templar-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Knight Templar-Attack01", frameCount: 7),
                  AnimationSpec(imageName: "Knight Templar-Attack02", frameCount: 8),
                  AnimationSpec(imageName: "Knight Templar-Attack03", frameCount: 11)],
        hurt:  AnimationSpec(imageName: "Knight Templar-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Knight Templar-Death", frameCount: 4),
        block: AnimationSpec(imageName: "Knight Templar-Block", frameCount: 4),
        heal: nil,
        critChance: 0.07, blockChance: 0.20
    )

    static let swordsman = CharacterClass(
        id: "swordsman", name: "Swordsman", role: "Duelist",
        description: "Devastatingly fast combos with high burst damage.",
        baseHP: 100, baseATK: 11, baseDEF: 1, baseRegen: 0,
        idle:    AnimationSpec(imageName: "Swordsman-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Swordsman-Attack01", frameCount: 7),
                  AnimationSpec(imageName: "Swordsman-Attack02", frameCount: 15),
                  AnimationSpec(imageName: "Swordsman-Attack3",  frameCount: 12)],
        hurt:  AnimationSpec(imageName: "Swordsman-Hurt",  frameCount: 5),
        death: AnimationSpec(imageName: "Swordsman-Death", frameCount: 4),
        block: nil, heal: nil,
        critChance: 0.18
    )

    static let lancer = CharacterClass(
        id: "lancer", name: "Lancer", role: "Skirmisher",
        description: "Long-reach attacks and aggressive multi-hit combinations.",
        baseHP: 110, baseATK: 10, baseDEF: 1, baseRegen: 0,
        idle:    AnimationSpec(imageName: "Lancer-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Lancer-Attack01", frameCount: 6),
                  AnimationSpec(imageName: "Lancer-Attack02", frameCount: 9),
                  AnimationSpec(imageName: "Lancer-Attack03", frameCount: 8)],
        hurt:  AnimationSpec(imageName: "Lancer-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Lancer-Death", frameCount: 4),
        block: nil, heal: nil,
        critChance: 0.12
    )

    static let archer = CharacterClass(
        id: "archer", name: "Archer", role: "Ranger",
        description: "High attack damage. Fragile but deadly from range.",
        baseHP: 90, baseATK: 12, baseDEF: 0, baseRegen: 0,
        idle:    AnimationSpec(imageName: "Archer-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Archer-Attack01", frameCount: 9),
                  AnimationSpec(imageName: "Archer-Attack02", frameCount: 12)],
        hurt:  AnimationSpec(imageName: "Archer-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Archer-Death", frameCount: 4),
        block: nil, heal: nil, projectile: "Arrow02",
        critChance: 0.15
    )

    static let wizard = CharacterClass(
        id: "wizard", name: "Wizard", role: "Mage",
        description: "Devastating magical damage but extremely fragile.",
        baseHP: 80, baseATK: 14, baseDEF: 0, baseRegen: 0,
        idle:    AnimationSpec(imageName: "Wizard-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Wizard-Attack01", frameCount: 6),
                  AnimationSpec(imageName: "Wizard-Attack02", frameCount: 6)],
        hurt:  AnimationSpec(imageName: "Wizard-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Wizard-DEATH", frameCount: 4),
        block: nil, heal: nil,
        critChance: 0.22
    )

    static let priest = CharacterClass(
        id: "priest", name: "Priest", role: "Healer",
        description: "Powerful regen sustains through prolonged battles.",
        baseHP: 100, baseATK: 7, baseDEF: 1, baseRegen: 2,
        idle:    AnimationSpec(imageName: "Priest-Idle",   frameCount: 6),
        attacks: [AnimationSpec(imageName: "Priest-Attack", frameCount: 9)],
        hurt:  AnimationSpec(imageName: "Priest-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Priest-Death", frameCount: 4),
        block: nil,
        heal:  AnimationSpec(imageName: "Priest-Heal",  frameCount: 6),
        critChance: 0.05, healChance: 0.40
    )
}

// MARK: - Enemies
//
// Every enemy lives in exactly one level, and each level's boss appears only
// in its boss room. Who lives where is set in DungeonGame (zoneEnemyPools and
// zoneBossEnemies); this file holds their stats and art.
//
// A level's difficulty is the AVERAGE of its enemies' stats. When you add or
// move one, keep that average where it was: give a tough enemy a softer
// neighbor. LevelRosterTests checks the averages.
//
// The art for the enemies that weren't in the original sprite pack is drawn by
// Tools/enemy_art; change the scripts there, not the PNGs.

extension EnemyType {
    /// Everyone, in level order, with each level's boss last.
    static let all: [EnemyType] = [
        slime, werewolf, werebear, sporecap, elderTreant,
        skeleton, skeletonArcher, armoredSkeleton, graveWisp, gravedigger, greatswordSkeleton,
        orc, orcRider, armoredOrc, goblinBomber, eliteOrc,
        reefCrab, tidefolk, gloomJelly, spinepuff, anchorShark,
        riftling, voidEye, voidAcolyte, shardSentinel, starEater,
        armoredAxeman, clockworkSpider, cogDrone, foundryWelder, furnaceGolem,
        magmaCrawler, imp, cinderHound, ashKnight, pitLord
    ]

    // MARK: Level 1: Dungeon Entrance

    static let slime = EnemyType(
        id: "slime", name: "Slime",
        hpBase: 5, hpPerFloor: 3, atkBase: 1, atkPerFloor: 1,
        idle:    AnimationSpec(imageName: "Slime-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Slime-Attack01", frameCount: 6),
                  AnimationSpec(imageName: "Slime-Attack02", frameCount: 12)],
        hurt:  AnimationSpec(imageName: "Slime-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Slime-Death", frameCount: 4)
    )

    static let werewolf = EnemyType(
        id: "werewolf", name: "Werewolf",
        hpBase: 6, hpPerFloor: 4, atkBase: 2, atkPerFloor: 1,
        idle:    AnimationSpec(imageName: "Werewolf-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Werewolf-Attack01", frameCount: 9),
                  AnimationSpec(imageName: "Werewolf-Attack02", frameCount: 13)],
        hurt:  AnimationSpec(imageName: "Werewolf-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Werewolf-Death", frameCount: 4)
    )

    static let werebear = EnemyType(
        id: "werebear", name: "Werebear",
        hpBase: 7, hpPerFloor: 4, atkBase: 1, atkPerFloor: 1,
        idle:    AnimationSpec(imageName: "Werebear-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Werebear-Attack01", frameCount: 9),
                  AnimationSpec(imageName: "Werebear-Attack02", frameCount: 13),
                  AnimationSpec(imageName: "Werebear-Attack03", frameCount: 9)],
        hurt:  AnimationSpec(imageName: "Werebear-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Werebear-Death", frameCount: 4)
    )

    static let sporecap = EnemyType(
        id: "sporecap", name: "Sporecap",
        hpBase: 6, hpPerFloor: 3, atkBase: 2, atkPerFloor: 1,
        idle:    AnimationSpec(imageName: "Sporecap-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Sporecap-Attack01", frameCount: 6),
                  AnimationSpec(imageName: "Sporecap-Attack02", frameCount: 7)],
        hurt:  AnimationSpec(imageName: "Sporecap-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Sporecap-Death", frameCount: 4)
    )

    /// Boss.
    static let elderTreant = EnemyType(
        id: "elderTreant", name: "Elder Treant",
        hpBase: 7, hpPerFloor: 4, atkBase: 2, atkPerFloor: 1,
        idle:    AnimationSpec(imageName: "Elder Treant-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Elder Treant-Attack01", frameCount: 7),
                  AnimationSpec(imageName: "Elder Treant-Attack02", frameCount: 7)],
        hurt:  AnimationSpec(imageName: "Elder Treant-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Elder Treant-Death", frameCount: 4)
    )

    // MARK: Level 2: The Crypts

    static let skeleton = EnemyType(
        id: "skeleton", name: "Skeleton",
        hpBase: 7, hpPerFloor: 4, atkBase: 2, atkPerFloor: 1,
        idle:    AnimationSpec(imageName: "Skeleton-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Skeleton-Attack01", frameCount: 6),
                  AnimationSpec(imageName: "Skeleton-Attack02", frameCount: 7)],
        hurt:  AnimationSpec(imageName: "Skeleton-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Skeleton-Death", frameCount: 4)
    )

    static let skeletonArcher = EnemyType(
        id: "skeletonArcher", name: "Skeleton Archer",
        hpBase: 6, hpPerFloor: 3, atkBase: 1, atkPerFloor: 2,
        idle:    AnimationSpec(imageName: "Skeleton Archer-Idle",    frameCount: 6),
        attacks: [AnimationSpec(imageName: "Skeleton Archer-Attack", frameCount: 9)],
        hurt:  AnimationSpec(imageName: "Skeleton Archer-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Skeleton Archer-Death", frameCount: 4),
        projectile: "Arrow03"
    )

    static let armoredSkeleton = EnemyType(
        id: "armoredSkeleton", name: "Armored Skeleton",
        hpBase: 10, hpPerFloor: 5, atkBase: 2, atkPerFloor: 1,
        idle:    AnimationSpec(imageName: "Armored Skeleton-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Armored Skeleton-Attack01", frameCount: 8),
                  AnimationSpec(imageName: "Armored Skeleton-Attack02", frameCount: 9)],
        hurt:  AnimationSpec(imageName: "Armored Skeleton-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Armored Skeleton-Death", frameCount: 4)
    )

    static let graveWisp = EnemyType(
        id: "graveWisp", name: "Grave Wisp",
        hpBase: 6, hpPerFloor: 3, atkBase: 1, atkPerFloor: 2,
        idle:    AnimationSpec(imageName: "Grave Wisp-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Grave Wisp-Attack01", frameCount: 6),
                  AnimationSpec(imageName: "Grave Wisp-Attack02", frameCount: 7)],
        hurt:  AnimationSpec(imageName: "Grave Wisp-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Grave Wisp-Death", frameCount: 4)
    )

    static let gravedigger = EnemyType(
        id: "gravedigger", name: "Gravedigger",
        hpBase: 9, hpPerFloor: 5, atkBase: 1, atkPerFloor: 1,
        idle:    AnimationSpec(imageName: "Gravedigger-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Gravedigger-Attack01", frameCount: 6),
                  AnimationSpec(imageName: "Gravedigger-Attack02", frameCount: 6)],
        hurt:  AnimationSpec(imageName: "Gravedigger-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Gravedigger-Death", frameCount: 4)
    )

    /// Boss.
    static let greatswordSkeleton = EnemyType(
        id: "greatswordSkeleton", name: "Greatsword Skeleton",
        hpBase: 10, hpPerFloor: 5, atkBase: 2, atkPerFloor: 1,
        idle:    AnimationSpec(imageName: "Greatsword Skeleton-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Greatsword Skeleton-Attack01", frameCount: 9),
                  AnimationSpec(imageName: "Greatsword Skeleton-Attack02", frameCount: 12),
                  AnimationSpec(imageName: "Greatsword Skeleton-Attack03", frameCount: 8)],
        hurt:  AnimationSpec(imageName: "Greatsword Skeleton-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Greatsword Skeleton-Death", frameCount: 4)
    )

    // MARK: Level 3: Orc Stronghold

    static let orc = EnemyType(
        id: "orc", name: "Orc",
        hpBase: 8, hpPerFloor: 4, atkBase: 2, atkPerFloor: 1,
        idle:    AnimationSpec(imageName: "Orc-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Orc-Attack01", frameCount: 6),
                  AnimationSpec(imageName: "Orc-Attack02", frameCount: 6)],
        hurt:  AnimationSpec(imageName: "Orc-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Orc-Death", frameCount: 4)
    )

    static let orcRider = EnemyType(
        id: "orcRider", name: "Orc Rider",
        hpBase: 15, hpPerFloor: 6, atkBase: 3, atkPerFloor: 2,
        idle:    AnimationSpec(imageName: "Orc rider-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Orc rider-Attack01", frameCount: 8),
                  AnimationSpec(imageName: "Orc rider-Attack02", frameCount: 9),
                  AnimationSpec(imageName: "Orc rider-Attack03", frameCount: 11)],
        hurt:  AnimationSpec(imageName: "Orc rider-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Orc rider-Death", frameCount: 4)
    )

    static let armoredOrc = EnemyType(
        id: "armoredOrc", name: "Armored Orc",
        hpBase: 14, hpPerFloor: 6, atkBase: 2, atkPerFloor: 1,
        idle:    AnimationSpec(imageName: "Armored Orc-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Armored Orc-Attack01", frameCount: 7),
                  AnimationSpec(imageName: "Armored Orc-Attack02", frameCount: 8),
                  AnimationSpec(imageName: "Armored Orc-Attack03", frameCount: 9)],
        hurt:  AnimationSpec(imageName: "Armored Orc-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Armored Orc-Death", frameCount: 4)
    )

    static let goblinBomber = EnemyType(
        id: "goblinBomber", name: "Goblin Bomber",
        hpBase: 9, hpPerFloor: 4, atkBase: 3, atkPerFloor: 2,
        idle:    AnimationSpec(imageName: "Goblin Bomber-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Goblin Bomber-Attack01", frameCount: 7),
                  AnimationSpec(imageName: "Goblin Bomber-Attack02", frameCount: 7)],
        hurt:  AnimationSpec(imageName: "Goblin Bomber-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Goblin Bomber-Death", frameCount: 4)
    )

    /// Boss.
    static let eliteOrc = EnemyType(
        id: "eliteOrc", name: "Elite Orc",
        hpBase: 15, hpPerFloor: 6, atkBase: 3, atkPerFloor: 2,
        idle:    AnimationSpec(imageName: "Elite Orc-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Elite Orc-Attack01", frameCount: 7),
                  AnimationSpec(imageName: "Elite Orc-Attack02", frameCount: 11),
                  AnimationSpec(imageName: "Elite Orc-Attack03", frameCount: 9)],
        hurt:  AnimationSpec(imageName: "Elite Orc-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Elite Orc-Death", frameCount: 4)
    )

    // MARK: Level 4: Sunken City

    static let reefCrab = EnemyType(
        id: "reefCrab", name: "Reef Crab",
        hpBase: 20, hpPerFloor: 8, atkBase: 3, atkPerFloor: 2,
        idle:    AnimationSpec(imageName: "Reef Crab-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Reef Crab-Attack01", frameCount: 6),
                  AnimationSpec(imageName: "Reef Crab-Attack02", frameCount: 7)],
        hurt:  AnimationSpec(imageName: "Reef Crab-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Reef Crab-Death", frameCount: 4)
    )

    static let tidefolk = EnemyType(
        id: "tidefolk", name: "Tidefolk",
        hpBase: 15, hpPerFloor: 6, atkBase: 4, atkPerFloor: 2,
        idle:    AnimationSpec(imageName: "Tidefolk-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Tidefolk-Attack01", frameCount: 6),
                  AnimationSpec(imageName: "Tidefolk-Attack02", frameCount: 6)],
        hurt:  AnimationSpec(imageName: "Tidefolk-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Tidefolk-Death", frameCount: 4)
    )

    static let gloomJelly = EnemyType(
        id: "gloomJelly", name: "Gloom Jelly",
        hpBase: 12, hpPerFloor: 5, atkBase: 4, atkPerFloor: 2,
        idle:    AnimationSpec(imageName: "Gloom Jelly-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Gloom Jelly-Attack01", frameCount: 6),
                  AnimationSpec(imageName: "Gloom Jelly-Attack02", frameCount: 7)],
        hurt:  AnimationSpec(imageName: "Gloom Jelly-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Gloom Jelly-Death", frameCount: 4)
    )

    static let spinepuff = EnemyType(
        id: "spinepuff", name: "Spinepuff",
        hpBase: 17, hpPerFloor: 7, atkBase: 3, atkPerFloor: 2,
        idle:    AnimationSpec(imageName: "Spinepuff-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Spinepuff-Attack01", frameCount: 7),
                  AnimationSpec(imageName: "Spinepuff-Attack02", frameCount: 6)],
        hurt:  AnimationSpec(imageName: "Spinepuff-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Spinepuff-Death", frameCount: 4)
    )

    /// Boss.
    static let anchorShark = EnemyType(
        id: "anchorShark", name: "Anchor Shark",
        hpBase: 20, hpPerFloor: 8, atkBase: 4, atkPerFloor: 2,
        idle:    AnimationSpec(imageName: "Anchor Shark-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Anchor Shark-Attack01", frameCount: 7),
                  AnimationSpec(imageName: "Anchor Shark-Attack02", frameCount: 7)],
        hurt:  AnimationSpec(imageName: "Anchor Shark-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Anchor Shark-Death", frameCount: 4)
    )

    // MARK: Level 5: The Abyss

    static let riftling = EnemyType(
        id: "riftling", name: "Riftling",
        hpBase: 16, hpPerFloor: 7, atkBase: 4, atkPerFloor: 2,
        idle:    AnimationSpec(imageName: "Riftling-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Riftling-Attack01", frameCount: 7),
                  AnimationSpec(imageName: "Riftling-Attack02", frameCount: 7)],
        hurt:  AnimationSpec(imageName: "Riftling-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Riftling-Death", frameCount: 4)
    )

    static let voidEye = EnemyType(
        id: "voidEye", name: "Void Eye",
        hpBase: 17, hpPerFloor: 7, atkBase: 5, atkPerFloor: 2,
        idle:    AnimationSpec(imageName: "Void Eye-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Void Eye-Attack01", frameCount: 6),
                  AnimationSpec(imageName: "Void Eye-Attack02", frameCount: 7)],
        hurt:  AnimationSpec(imageName: "Void Eye-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Void Eye-Death", frameCount: 4)
    )

    static let voidAcolyte = EnemyType(
        id: "voidAcolyte", name: "Void Acolyte",
        hpBase: 19, hpPerFloor: 8, atkBase: 4, atkPerFloor: 2,
        idle:    AnimationSpec(imageName: "Void Acolyte-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Void Acolyte-Attack01", frameCount: 6),
                  AnimationSpec(imageName: "Void Acolyte-Attack02", frameCount: 7)],
        hurt:  AnimationSpec(imageName: "Void Acolyte-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Void Acolyte-Death", frameCount: 4)
    )

    static let shardSentinel = EnemyType(
        id: "shardSentinel", name: "Shard Sentinel",
        hpBase: 28, hpPerFloor: 10, atkBase: 3, atkPerFloor: 2,
        idle:    AnimationSpec(imageName: "Shard Sentinel-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Shard Sentinel-Attack01", frameCount: 6),
                  AnimationSpec(imageName: "Shard Sentinel-Attack02", frameCount: 7)],
        hurt:  AnimationSpec(imageName: "Shard Sentinel-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Shard Sentinel-Death", frameCount: 4)
    )

    /// Boss.
    static let starEater = EnemyType(
        id: "starEater", name: "Star Eater",
        hpBase: 25, hpPerFloor: 9, atkBase: 4, atkPerFloor: 2,
        idle:    AnimationSpec(imageName: "Star Eater-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Star Eater-Attack01", frameCount: 7),
                  AnimationSpec(imageName: "Star Eater-Attack02", frameCount: 7)],
        hurt:  AnimationSpec(imageName: "Star Eater-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Star Eater-Death", frameCount: 4)
    )

    // MARK: Level 6: Iron Citadel

    static let armoredAxeman = EnemyType(
        id: "armoredAxeman", name: "Armored Axeman",
        hpBase: 20, hpPerFloor: 8, atkBase: 5, atkPerFloor: 2,
        idle:    AnimationSpec(imageName: "Armored Axeman-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Armored Axeman-Attack01", frameCount: 9),
                  AnimationSpec(imageName: "Armored Axeman-Attack02", frameCount: 9),
                  AnimationSpec(imageName: "Armored Axeman-Attack03", frameCount: 12)],
        hurt:  AnimationSpec(imageName: "Armored Axeman-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Armored Axeman-Death", frameCount: 4)
    )

    static let clockworkSpider = EnemyType(
        id: "clockworkSpider", name: "Clockwork Spider",
        hpBase: 18, hpPerFloor: 7, atkBase: 5, atkPerFloor: 2,
        idle:    AnimationSpec(imageName: "Clockwork Spider-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Clockwork Spider-Attack01", frameCount: 7),
                  AnimationSpec(imageName: "Clockwork Spider-Attack02", frameCount: 7)],
        hurt:  AnimationSpec(imageName: "Clockwork Spider-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Clockwork Spider-Death", frameCount: 4)
    )

    static let cogDrone = EnemyType(
        id: "cogDrone", name: "Cog Drone",
        hpBase: 16, hpPerFloor: 7, atkBase: 5, atkPerFloor: 2,
        idle:    AnimationSpec(imageName: "Cog Drone-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Cog Drone-Attack01", frameCount: 6),
                  AnimationSpec(imageName: "Cog Drone-Attack02", frameCount: 7)],
        hurt:  AnimationSpec(imageName: "Cog Drone-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Cog Drone-Death", frameCount: 4)
    )

    static let foundryWelder = EnemyType(
        id: "foundryWelder", name: "Foundry Welder",
        hpBase: 22, hpPerFloor: 8, atkBase: 5, atkPerFloor: 2,
        idle:    AnimationSpec(imageName: "Foundry Welder-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Foundry Welder-Attack01", frameCount: 7),
                  AnimationSpec(imageName: "Foundry Welder-Attack02", frameCount: 6)],
        hurt:  AnimationSpec(imageName: "Foundry Welder-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Foundry Welder-Death", frameCount: 4)
    )

    /// Boss.
    static let furnaceGolem = EnemyType(
        id: "furnaceGolem", name: "Furnace Golem",
        hpBase: 18, hpPerFloor: 7, atkBase: 5, atkPerFloor: 2,
        idle:    AnimationSpec(imageName: "Furnace Golem-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Furnace Golem-Attack01", frameCount: 7),
                  AnimationSpec(imageName: "Furnace Golem-Attack02", frameCount: 7)],
        hurt:  AnimationSpec(imageName: "Furnace Golem-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Furnace Golem-Death", frameCount: 4)
    )

    // MARK: Level 7: Hell's Gate

    static let magmaCrawler = EnemyType(
        id: "magmaCrawler", name: "Magma Crawler",
        hpBase: 24, hpPerFloor: 9, atkBase: 3, atkPerFloor: 2,
        idle:    AnimationSpec(imageName: "Magma Crawler-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Magma Crawler-Attack01", frameCount: 6),
                  AnimationSpec(imageName: "Magma Crawler-Attack02", frameCount: 7)],
        hurt:  AnimationSpec(imageName: "Magma Crawler-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Magma Crawler-Death", frameCount: 4)
    )

    static let imp = EnemyType(
        id: "imp", name: "Imp",
        hpBase: 14, hpPerFloor: 6, atkBase: 5, atkPerFloor: 2,
        idle:    AnimationSpec(imageName: "Imp-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Imp-Attack01", frameCount: 6),
                  AnimationSpec(imageName: "Imp-Attack02", frameCount: 7)],
        hurt:  AnimationSpec(imageName: "Imp-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Imp-Death", frameCount: 4)
    )

    static let cinderHound = EnemyType(
        id: "cinderHound", name: "Cinder Hound",
        hpBase: 17, hpPerFloor: 7, atkBase: 5, atkPerFloor: 2,
        idle:    AnimationSpec(imageName: "Cinder Hound-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Cinder Hound-Attack01", frameCount: 7),
                  AnimationSpec(imageName: "Cinder Hound-Attack02", frameCount: 7)],
        hurt:  AnimationSpec(imageName: "Cinder Hound-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Cinder Hound-Death", frameCount: 4)
    )

    static let ashKnight = EnemyType(
        id: "ashKnight", name: "Ash Knight",
        hpBase: 22, hpPerFloor: 9, atkBase: 4, atkPerFloor: 2,
        idle:    AnimationSpec(imageName: "Ash Knight-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Ash Knight-Attack01", frameCount: 6),
                  AnimationSpec(imageName: "Ash Knight-Attack02", frameCount: 7)],
        hurt:  AnimationSpec(imageName: "Ash Knight-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Ash Knight-Death", frameCount: 4)
    )

    /// Boss.
    static let pitLord = EnemyType(
        id: "pitLord", name: "Pit Lord",
        hpBase: 18, hpPerFloor: 7, atkBase: 5, atkPerFloor: 2,
        idle:    AnimationSpec(imageName: "Pit Lord-Idle",      frameCount: 6),
        attacks: [AnimationSpec(imageName: "Pit Lord-Attack01", frameCount: 7),
                  AnimationSpec(imageName: "Pit Lord-Attack02", frameCount: 7)],
        hurt:  AnimationSpec(imageName: "Pit Lord-Hurt",  frameCount: 4),
        death: AnimationSpec(imageName: "Pit Lord-Death", frameCount: 4)
    )
}
