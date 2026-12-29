import Foundation
import Observation

// MARK: - Daily Quests

enum DailyQuestType: String, Codable {
    case killAny, killBoss, earnGold, clearFloors, reachFloor
}

struct DailyQuest: Identifiable, Codable {
    let id: String
    let title: String
    let description: String
    let type: DailyQuestType
    let goalCount: Int
    let rewardGold: Int
    var progress: Int = 0
    var claimed: Bool = false

    var isComplete: Bool { progress >= goalCount }
    var progressFraction: Double {
        goalCount > 0 ? min(1.0, Double(progress) / Double(goalCount)) : 0
    }
    var progressLabel: String { "\(min(progress, goalCount)) / \(goalCount)" }
}

// MARK: - Other model types

struct BossVictory {
    let stageLabel: String
    let zoneName: String
    let zoneIcon: String
    let bossName: String
    let goldEarned: Int
}

struct OfflineSummary {
    let goldEarned: Int
    let deaths: Int
    let floorsCleared: Int
    let deepestFloor: Int
    let duration: TimeInterval
    var stoppedByDeath: Bool = false
    /// The hero climbed all the way to THE LAST FLOOR and is waiting outside.
    var reachedLastDoor: Bool = false

    var hasContent: Bool { goldEarned > 0 || deaths > 0 || reachedLastDoor }

    var durationString: String {
        let s = Int(duration)
        let h = s / 3600; let m = (s % 3600) / 60
        if h > 0 { return "\(h)h \(m)m" }
        if m > 0 { return "\(m)m" }
        return "\(s)s"
    }
}

struct Zone: Identifiable {
    let id: String
    let name: String
    let shortName: String
    /// An SF Symbol name. (These used to be Unicode glyphs like ▪ and ◆, which
    /// rendered as a stray black square next to the zone name on some screens.)
    let icon: String
    let minFloor: Int
    let maxFloor: Int?
}

struct Upgrade: Identifiable {
    let id: String
    let name: String
    let baseCost: Int
    var level: Int = 0
    var unlockFloor: Int = 0

    var cost: Int { baseCost * (level + 1) * (level + 1) }

    var currentEffect: String {
        switch id {
        case "atk":      return level == 0 ? "+1 ATK per level"           : "ATK +\(level)"
        case "def":      return level == 0 ? "+1 DEF per level"           : "DEF +\(level)"
        case "maxhp":    return level == 0 ? "+10 MaxHP per level"        : "MaxHP +\(level * 10)"
        case "regen":    return level == 0 ? "+1 HP regen per level"      : "Regen \(level)/s"
        case "goldmult": return level == 0 ? "+10% gold per level"        : "Gold +\(level * 10)%"
        case "speed":    return level == 0 ? "+5% attack speed per level" : "Speed +\(level * 5)%"
        default:         return "Lv\(level)"
        }
    }
}

struct PrestigeUpgrade: Identifiable {
    let id: String
    let name: String
    let detail: String
    let shardCost: Int
    let maxLevel: Int
    var level: Int = 0

    var isMaxed: Bool { level >= maxLevel }

    var currentEffect: String {
        switch id {
        case "constitution": return "MaxHP +\(level * 20) at run start"
        case "goldrush":     return "Gold +\(level * 15)% bonus"
        case "veteran":      return "Start with Regen \(level)/s"
        case "cunning":      return "Upgrades cost -\(level * 10)%"
        case "hunger":       return "Prestige from floor \(max(1, 5 - level * 2))+"
        case "speed":        return "Auto-battle & offline \(level * 6)% faster"
        case "autorestart":  return "Keeps farming offline after a death"
        case "warchest":     return "Start each run with \(level * 50) gold"
        case "autosell":
            if level == 0 { return "Auto-sell Common drops" }
            return "Auto-sell ≤ \(ItemRarity.allCases[level - 1].label)"
        case "soulanchor":   return "Keep \(level * 15)% of at-risk gold on death"
        case "avarice":      return "Greed cap ×\(Int(DungeonGame.greedCap) + level)"
        case "adrenaline":   return "Ability cooldowns -\(level * 10)%"
        default:             return "Lv\(level)"
        }
    }
}

// MARK: - Boss Gimmick

/// Each zone's boss has a signature behavior beyond inflated stats (Phase 2c).
enum BossGimmick: String {
    case none      // a normal enemy, or a boss with no special behavior
    case enrage    // hits harder once its HP drops low
    case shield    // periodically blunts the hero's strikes
    case lifesteal // periodically regenerates HP

    /// A one-line hint for the next-boss preview — enough to plan around,
    /// without spoiling who's waiting at the bottom of the zone.
    var teaser: String {
        switch self {
        case .none:      return "Something big waits below"
        case .enrage:    return "Grows furious when wounded"
        case .shield:    return "Shields itself from blows"
        case .lifesteal: return "Drinks life to heal"
        }
    }
}

@Observable
class DungeonGame {
    var heroHp: Int
    var heroMaxHp: Int
    var heroAtk: Int
    var heroDef: Int
    var heroRegen: Int

    var gold: Int = 0   // banked, spendable gold — safe from death
    var currentFloor: Int = 1
    var deepestFloor: Int = 0
    var soulShards: Int = 0
    var deepestFloorEver: Int = 0
    var isGameOver: Bool = false

    // MARK: - Push-your-luck state (the overhaul's core loop)
    //
    // greedMultiplier climbs every floor you clear without resting, multiplying
    // gold earned and loot rarity — the "should I push one more floor?" temptation.
    // It snaps back to 1.0 whenever a run resets (restart, prestige) or the
    // player rests at a camp.
    var greedMultiplier: Double = 1.0
    static let greedPerFloor = 0.1   // how much greed grows per floor cleared
    static let greedCap      = 5.0   // ceiling so it can't run away

    // Gold earned during the current descent. It is NOT spendable until banked
    // at a rest site — that's the gamble. Die and you lose it; banked `gold`
    // and all long-term progress (shards, gear, prestige) survive.
    var atRiskGold: Int = 0

    // Set true when the player reaches a rest site (after every boss). It pauses
    // combat and presents the Descend / Rest decision.
    var pendingRestSite: Bool = false

    /// Has this camp's pot been doubled yet, by an ad or by Remove Ads? It's
    /// saved with the run: when only the screen remembered, quitting at camp and
    /// coming straight back offered the same double again.
    private(set) var isCampPotDoubled: Bool = false

    /// Doubling stops here: a quadrillion gold. Someone who never rests doubles
    /// the same pot at every camp, and about 50 of those in a row would run past
    /// the biggest number an Int can hold, which crashes the app.
    static let potDoublingCeiling = 1_000_000_000_000_000

    // MARK: - Hordes (rules in Horde/HordeGame.swift)
    //
    // Stored here because Swift doesn't allow stored properties in extensions.

    /// Floors until the horde arrives, or nil when it's quiet.
    var hordeDrums: Int?
    /// It's here: the stand or hide card is up.
    var isHordeWaiting = false
    /// One should start soon, because the player was away for hours.
    var isHordeDue = false
    var floorsSinceHorde = 0
    /// The fight in progress. Saved, so quitting keeps the waves held.
    var horde: HordeProgress?
    /// The result card. Not saved: it only shows what was already paid.
    var hordeOutcome: HordeOutcome?

    // Auto-battle: when on, the game loop takes a turn for the player each tick
    // (hands-off grinding). Mirrored from the UI's @AppStorage toggle so the
    // long-lived game-loop task always reads a LIVE value — reading the view's
    // @AppStorage directly from that task can capture a stale snapshot.
    var autoBattle: Bool = false

    // MARK: - Boss gimmick state (Phase 2c)
    //
    // A boss gets its zone's signature gimmick when it spawns. State here is
    // per-fight; gimmick effects only run in live (foreground) combat.
    private(set) var bossGimmick: BossGimmick = .none
    private var bossShieldHits: Int = 0     // strikes the current shield still absorbs
    private var bossTurnCount: Int = 0       // boss turns taken (shield/heal cadence)
    private var bossEnrageAnnounced = false

    static let enrageThreshold     = 0.40    // boss HP fraction at which enrage kicks in
    static let enrageDamageMult    = 1.5     // enraged boss hits this much harder
    static let shieldEveryTurns    = 4       // boss raises a shield every N of its turns
    static let shieldHits          = 3       // strikes a raised shield blunts
    static let shieldDamageMult    = 0.35    // hero damage multiplier vs a shielded boss
    static let lifestealEveryTurns = 3       // boss heals every N of its turns
    static let lifestealFraction   = 0.08    // fraction of max HP the boss heals

    var bossEnraged: Bool {
        bossGimmick == .enrage && monsterMaxHp > 0 &&
        Double(monsterHp) / Double(monsterMaxHp) < DungeonGame.enrageThreshold
    }
    var bossShielded: Bool { bossShieldHits > 0 }
    /// Short status shown under the boss's name while a gimmick is active.
    var bossStatusText: String? {
        guard displayIsBoss else { return nil }
        if bossShielded { return "SHIELDED" }
        if bossEnraged  { return "ENRAGED" }
        return nil
    }

    // MARK: - Active ability state (Phase 2)
    //
    // The cooldown counts down in real seconds while the game ticks. Guard is a
    // brief window of reduced incoming damage (the Knight's Shield Wall).
    var abilityCooldownRemaining: Double = 0
    private var guardSecondsRemaining: Double = 0
    private var guardReduction: Double = 0

    var ability: Ability { character.signatureAbility }
    var canUseAbility: Bool { abilityCooldownRemaining <= 0 && !isGameOver && !pendingRestSite && !isEndingPending }
    var isGuardActive: Bool { guardSecondsRemaining > 0 }

    // MARK: - Enemy heavy attacks / dodge (Phase 2b)
    //
    // Some enemy attacks are "heavy": the enemy spends a couple of ticks winding
    // up (telegraphed) before the blow lands. If the player taps to dodge during
    // that window the hit is negated; otherwise it lands for heavyAttackMultiplier×
    // damage. This adds reactive skill to incoming damage, not just outgoing taps.
    // The enemy is winding up a heavy attack. Turn-based: it deals no damage
    // until the player's next action resolves it (dodge to negate, or strike
    // through to attack and take the hit).
    private(set) var incomingHeavy: Bool = false

    static let heavyChanceNormal     = 0.18   // chance the enemy's turn is a heavy
    static let heavyChanceBoss       = 0.35   // bosses telegraph more often
    static let heavyAttackMultiplier = 2.0    // heavy damage vs a normal hit

    /// No heavies until the first-session tutorial is done. A heavy splits
    /// STRIKE into DODGE / STRIKE and switches off tap-anywhere, which in
    /// minute one reads as "the game froze." Once the tutorial is over, the
    /// first heavy gets its own coach bubble (GameHint.dodge) instead.
    static func heaviesAllowed(tutorialStep: TutorialStep) -> Bool {
        tutorialStep == .done
    }

    // MARK: - First-boss grace
    //
    // The floor-10 boss is the first real wall, and in Tools/first_run_sim.py
    // a brand-new Soldier only beat it about 14% of the time. Losing your first
    // boss fight before you understand upgrades is a classic "uninstall"
    // moment. So the first boss a player ever meets is a little softer:
    // 15% less HP and no Enrage gimmick. Once it has been beaten
    // (deepestFloorEver reaches 11) every boss is full strength, forever.
    // With the rest of the retention pass this takes a fresh Soldier's
    // first-boss win rate to roughly 90% in the sim.
    static let firstBossHpScale = 0.85

    /// True only for the floor-10 boss while it has never been beaten.
    static func appliesFirstBossGrace(floor: Int, deepestFloorEver: Int) -> Bool {
        floor == 10 && deepestFloorEver <= 10
    }

    // MARK: - Unlocking Auto
    //
    // AUTO is earned: it opens when the first boss falls. Until then the player
    // learns to strike, dodge and rest by hand, which is the game AUTO then
    // plays for them.
    static let autoUnlockBossFloor = 10

    /// Worked out from the best floor ever, not saved as a flag of its own. That
    /// way every older save already knows the answer, and a new hero, a prestige
    /// or a fall can't take AUTO away again. Winning the fight while the app is
    /// closed counts too. (Progress while away never looks at AUTO.)
    var isAutoUnlocked: Bool { deepestFloorEver > DungeonGame.autoUnlockBossFloor }

    private(set) var characterID: String
    var character: CharacterClass {
        CharacterClass.all.first { $0.id == characterID } ?? .soldier
    }

    private(set) var retiredCharacterIDs: [String] = []
    private(set) var totalPrestiges: Int = 0

    // MARK: - Hall of the Fallen
    /// Every run that ended in death, newest first (see Legacy/HallOfTheFallen.swift).
    private(set) var fallenHeroes: [FallenHero]
    // MARK: - Journey / Endless (see Journey/)
    /// A journey ends on THE LAST FLOOR; Endless never does.
    private(set) var runMode: RunMode = .journey
    /// Who has finished, and whether Endless is open. Its own storage, so no
    /// reset can take an ending away.
    private(set) var journeyRecord: JourneyRecord
    /// The Keeper has just fallen and the ending is on screen. The run stands
    /// still until the player picks what's next. Saved, so closing the app
    /// can't skip an ending.
    private(set) var isEndingPending = false
    /// Do shards, shard upgrades and legacy bonuses count in this run? Always in
    /// Endless. Never on a journey, with one exception: a run that was already
    /// going when journeys arrived keeps what it started with.
    var usesCarriedPower = false
    /// Gold and gear waiting for the next run in Endless (Journey/Vault.swift).
    private(set) var vault = Vault()
    /// How often the hero has fallen on this run and got back up. The ending
    /// brings it up.
    private(set) var runFalls = 0
    /// The falls as the ending may tell them, or nil when we don't know. A run
    /// from before journeys existed may have fallen many times without anyone
    /// counting. It's the only journey that has carried power, which gives it away.
    var knownFalls: Int? { runMode == .journey && usesCarriedPower ? nil : runFalls }
    /// A hero who just retired before the end, for the short goodbye. Not saved:
    /// it's a moment, and the Hall of the Fallen remembers the rest.
    var farewell: FallenHero?

    /// The bestiary + gear codex. Survives New Hero; saved alongside the run
    /// in `save()` (not on every kill — the offline sim can rack up hundreds).
    private(set) var codex: Codex
    /// Slain enemies piling up in the bottle (Bottle/). Decoration only, and
    /// only visible on an unfolded iPhone Duo, but counted on every device.
    /// Survives death, prestige and New Hero; only erasing the save empties it.
    private(set) var slainBottle = SlainBottle()
    /// Full bottles, kept forever (Bottle/Cellar.swift). Survives New Hero;
    /// saved in `save()` alongside the run, so a crash can't lose or repeat one.
    private(set) var cellar: Cellar

    #if DEBUG
    /// QA only (-debugShowcase): swap in a pre-filled codex. `codex` stays
    /// read-only everywhere else, so real play can only add to it by playing.
    func debugReplaceCodex(_ newCodex: Codex) { codex = newCodex }
    /// QA only (-debugBottle <count>): add that many random enemies.
    func debugFillBottle(_ count: Int) {
        for kill in 1...max(1, count) where count > 0 {
            bottle(EnemyType.all.randomElement()!.id, isBoss: kill % 10 == 0, floor: kill)
        }
    }
    #endif
    /// The enemy that killed the hero in the foreground; nil after an offline death.
    private var lastSlayer: String?

    /// Retired heroes are in the Hall too, but they walked out on their own feet.
    var hasFallenBefore: Bool { fallenHeroes.contains { $0.turnedBack != true } }

    /// The memorial entry this death *would* become — shown on the game-over
    /// screen (and its share card) before the player accepts it with RESTART.
    var currentFall: FallenHero? {
        guard isGameOver else { return nil }
        let anchored = Int(Double(atRiskGold) * soulAnchorFraction)
        return FallenHero(heroName: character.name, characterID: characterID,
                          floor: currentFloor, goldLost: atRiskGold - anchored,
                          greed: greedMultiplier, slainBy: lastSlayer, date: .now,
                          onLastFloor: isOnLastFloor)
    }

    /// Whose legacy bonuses count in this run. Nobody's, on a journey that
    /// started from nothing.
    private var activeLegacyIDs: [String] { usesCarriedPower ? retiredCharacterIDs : [] }

    var legacyHpBonus: Int {
        activeLegacyIDs.reduce(0) { sum, id in sum + (CharacterClass.all.first { c in c.id == id }?.legacyBonus.hp ?? 0) }
    }
    var legacyAtkBonus: Int {
        activeLegacyIDs.reduce(0) { sum, id in sum + (CharacterClass.all.first { c in c.id == id }?.legacyBonus.atk ?? 0) }
    }
    var legacyDefBonus: Int {
        activeLegacyIDs.reduce(0) { sum, id in sum + (CharacterClass.all.first { c in c.id == id }?.legacyBonus.def ?? 0) }
    }
    var legacyRegenBonus: Int {
        activeLegacyIDs.reduce(0) { sum, id in sum + (CharacterClass.all.first { c in c.id == id }?.legacyBonus.regen ?? 0) }
    }
    var legacyCritBonus: Double {
        activeLegacyIDs.reduce(0.0) { sum, id in sum + (CharacterClass.all.first { c in c.id == id }?.legacyBonus.critChance ?? 0.0) }
    }
    var heroCritChance: Double { character.critChance + legacyCritBonus }

    var currentEnemyType: EnemyType?

    /// Who's waiting one floor further down, decided as soon as this floor's
    /// fight starts. An unfolded iPhone Duo shows them watching the fight
    /// (Battle/WaitingEnemy.swift), so when the hero gets there it has to be
    /// that very enemy. Nil on a boss floor: the next level begins after a rest
    /// site, so nobody from there is standing around yet.
    private(set) var nextEnemyType: EnemyType?
    /// The floor `nextEnemyType` belongs to. Dying or starting over sends the
    /// hero somewhere else, and then the plan simply doesn't match and is ignored.
    private var nextEnemyFloor = 0

    private var monsterHp: Int = 0
    private var monsterMaxHp: Int = 0
    private var monsterAtk: Int = 0
    private var monsterName: String = ""
    private var inCombat: Bool = false
    private var ticksUntilFight: Int = 3
    private(set) var currentFightFloor: Int = 0

    var upgrades: [Upgrade] = [
        Upgrade(id: "atk",      name: "Sharpen Blade", baseCost: 3,  unlockFloor: 0),
        Upgrade(id: "def",      name: "Forge Armor",   baseCost: 4,  unlockFloor: 0),
        Upgrade(id: "maxhp",    name: "Fortify Body",  baseCost: 5,  unlockFloor: 11),
        Upgrade(id: "regen",    name: "Meditate",      baseCost: 6,  unlockFloor: 11),
        Upgrade(id: "goldmult", name: "Eye for Loot",  baseCost: 7,  unlockFloor: 21),
        Upgrade(id: "speed",    name: "Swift Strikes", baseCost: 5,  unlockFloor: 21),
    ]

    var prestigeUpgrades: [PrestigeUpgrade] = [
        PrestigeUpgrade(id: "warchest",     name: "War Chest",         detail: "Start each prestige run with bonus gold", shardCost: 2,  maxLevel: 5),
        PrestigeUpgrade(id: "constitution", name: "Iron Constitution", detail: "+20 MaxHP per level at run start",        shardCost: 10, maxLevel: 5),
        PrestigeUpgrade(id: "goldrush",     name: "Gold Rush",         detail: "+15% gold earned per level",              shardCost: 8,  maxLevel: 5),
        PrestigeUpgrade(id: "veteran",      name: "Veteran's Blood",   detail: "Start each run with base regen",          shardCost: 12, maxLevel: 3),
        PrestigeUpgrade(id: "cunning",      name: "Cunning Mind",      detail: "Reduce upgrade gold costs per level",     shardCost: 12, maxLevel: 3),
        PrestigeUpgrade(id: "hunger",       name: "Endless Hunger",    detail: "Lower prestige floor requirement",        shardCost: 20, maxLevel: 2),
        PrestigeUpgrade(id: "speed",        name: "Battle Hardened",   detail: "Faster auto-battle & offline speed",         shardCost: 12, maxLevel: 3),
        PrestigeUpgrade(id: "autorestart",  name: "Undying Will",      detail: "Keep farming offline after a death",          shardCost: 30, maxLevel: 1),
        PrestigeUpgrade(id: "autosell",     name: "Merchant's Eye",    detail: "Auto-sell drops below a rarity threshold", shardCost: 12, maxLevel: 3),
        // Phase 2 rework — prestige upgrades that reward the new mechanics.
        // Appended at the END so existing saves keep their by-index levels.
        PrestigeUpgrade(id: "soulanchor",   name: "Soul Anchor",       detail: "Keep some at-risk gold when you fall",     shardCost: 15, maxLevel: 3),
        PrestigeUpgrade(id: "avarice",      name: "Avarice",           detail: "Raise the greed multiplier cap",           shardCost: 12, maxLevel: 3),
        PrestigeUpgrade(id: "adrenaline",   name: "Adrenaline",        detail: "Ability cooldowns recover faster",         shardCost: 12, maxLevel: 3),
    ]

    var combatLog: [String] = []

    // MARK: - Equipment
    var equippedItems: [String: Equipment] = [:]
    var inventory: [Equipment] = []
    var pendingDrop: Equipment? = nil
    /// True while the banner shows a Sealed Chest item. The player watched an
    /// ad for it, so its banner stays until tapped and ordinary drops don't
    /// replace it (they still land in the bag, just without a banner).
    var pendingDropIsFromChest = false
    var pendingBossVictory: BossVictory? = nil
    var pendingFloorEvent: FloorEvent? = nil
    // A free blessing that auto-applied — shown as a brief, non-blocking banner
    // (no decision needed, so it never pauses the fight like a modal does).
    var pendingBlessing: FloorEventTemplate? = nil
    var activeEffects: [ActiveEffect] = []
    var usableItems: [UsableItem] = []
    static let usableItemLimit = 3
    private(set) var appliedSetBonus: ItemRarity? = nil

    // MARK: - Zone unlock
    var pendingZoneUnlock: Zone? = nil

    // MARK: - Daily Quests
    private(set) var dailyQuests: [DailyQuest] = []
    private var dailyQuestDateString: String = ""
    private(set) var dailyCompletionBonusClaimed: Bool = false

    // MARK: - Callbacks
    var onHeroAttack: (() -> Void)?
    var onHeroHurt:   (() -> Void)?
    var onHeroDeath:  (() -> Void)?
    var onHeroBlock:  (() -> Void)?
    var onHeroCrit:   ((Int) -> Void)?
    var onHeroHeal:   ((Int) -> Void)?
    var onHeroDodge:   (() -> Void)?
    var onEnemyWindup: (() -> Void)?

    var onMonsterSpawn:  ((EnemyType) -> Void)?
    var onMonsterHurt:   (() -> Void)?
    var onMonsterAttack: (() -> Void)?
    var onMonsterDeath:  (() -> Void)?

    var onHeroDamageTaken:    ((Int) -> Void)?
    var onMonsterDamageTaken: ((Int) -> Void)?
    var onGoldEarned:         ((Int) -> Void)?

    var displayMonsterHp:    Int    = 0
    var displayMonsterMaxHp: Int    = 0
    var displayMonsterName:  String = ""

    // MARK: - Zone / enemy data

    static let zones: [Zone] = [
        Zone(id: "entrance", name: "Dungeon Entrance", shortName: "Entrance",  icon: "door.left.hand.open", minFloor: 1,  maxFloor: 10),
        Zone(id: "crypts",   name: "The Crypts",       shortName: "Crypts",    icon: "cross.fill", minFloor: 11, maxFloor: 20),
        Zone(id: "orc",      name: "Orc Stronghold",   shortName: "Orc Fort",  icon: "flag.fill", minFloor: 21, maxFloor: 30),
        Zone(id: "sunken",   name: "Sunken City",       shortName: "Sunken",    icon: "water.waves", minFloor: 31, maxFloor: 40),
        Zone(id: "abyss",    name: "The Abyss",         shortName: "Abyss",     icon: "tornado", minFloor: 41, maxFloor: 50),
        Zone(id: "citadel",  name: "Iron Citadel",      shortName: "Citadel",   icon: "building.columns.fill", minFloor: 51, maxFloor: 60),
        Zone(id: "hellgate", name: "Hell's Gate",       shortName: "Hell Gate", icon: "flame.fill", minFloor: 61, maxFloor: 70),
    ]

    /// The ordinary enemies of each level. No one appears in two levels.
    /// The first in each list also stands in for its whole level in
    /// estimatedSecondsUntilFirstDeath(), so keep a typical one up front.
    static let zoneEnemyPools: [String: [EnemyType]] = [
        "entrance": [.slime, .werewolf, .werebear, .sporecap],
        "crypts":   [.skeleton, .skeletonArcher, .armoredSkeleton, .graveWisp, .gravedigger],
        "orc":      [.orc, .orcRider, .armoredOrc, .goblinBomber],
        "sunken":   [.reefCrab, .tidefolk, .gloomJelly, .spinepuff],
        "abyss":    [.riftling, .voidEye, .voidAcolyte, .shardSentinel],
        "citadel":  [.armoredAxeman, .clockworkSpider, .cogDrone, .foundryWelder],
        "hellgate": [.magmaCrawler, .imp, .cinderHound, .ashKnight],
    ]

    /// Each level's boss. Bosses never show up as ordinary enemies.
    static let zoneBossEnemies: [String: EnemyType] = [
        "entrance": .elderTreant,
        "crypts":   .greatswordSkeleton,
        "orc":      .eliteOrc,
        "sunken":   .anchorShark,
        "abyss":    .starEater,
        "citadel":  .furnaceGolem,
        "hellgate": .pitLord,
    ]

    /// The signature gimmick for each zone's boss (Phase 2c).
    static func bossGimmick(forZone zoneID: String) -> BossGimmick {
        switch zoneID {
        case "entrance": return .enrage
        case "crypts":   return .shield
        case "orc":      return .enrage
        case "sunken":   return .lifesteal
        case "abyss":    return .shield
        case "citadel":  return .enrage
        default:         return .lifesteal   // Hell's Gate and beyond
        }
    }

    static func stageLabel(floor: Int) -> String {
        let zone  = (floor - 1) / 10 + 1
        let stage = (floor - 1) % 10 + 1
        return "\(zone)-\(stage)"
    }

    static func isBoss(floor: Int) -> Bool { floor % 10 == 0 }

    /// Is there a boss on this floor of *this* run? The same as above, plus the
    /// Keeper, who only exists on a journey.
    func isBossFloor(_ floor: Int) -> Bool {
        DungeonGame.isBoss(floor: floor) || (runMode == .journey && floor == Journey.lastFloor)
    }

    // MARK: - Who's on which floor

    /// Everyone who can turn up on this floor: just the level's boss on a boss
    /// floor, the Keeper on THE LAST FLOOR, and otherwise the level's whole pool.
    static func residents(ofFloor floor: Int, mode: RunMode = .endless) -> [EnemyType] {
        if mode == .journey && floor == Journey.lastFloor { return [Journey.keeperBody] }
        let zoneID = Journey.zone(forFloor: floor, mode: mode).id
        if isBoss(floor: floor), let boss = zoneBossEnemies[zoneID] { return [boss] }
        return zoneEnemyPools[zoneID] ?? [.skeleton]
    }

    /// Who the hero meets on arriving at `floor`: whoever was waiting there,
    /// or someone new if nobody was. Live and offline fights both ask here.
    private func enemyArriving(onFloor floor: Int) -> EnemyType {
        if floor == nextEnemyFloor, let waiting = nextEnemyType { return waiting }
        return DungeonGame.residents(ofFloor: floor, mode: runMode).randomElement()!
    }

    /// Picks who waits one floor below `floor`. Already picked? Then it stands,
    /// so reopening the app can't swap the enemy the player was looking at.
    /// Behind a boss there's nobody, and behind the Keeper there never was.
    private func planNextEnemy(after floor: Int) {
        guard nextEnemyFloor != floor + 1 else { return }
        nextEnemyFloor = floor + 1
        nextEnemyType  = isBossFloor(floor) ? nil
            : DungeonGame.residents(ofFloor: floor + 1, mode: runMode).randomElement()!
    }

    /// The name on the plate under the waiting enemy. On a boss floor it's the
    /// next level instead, or THE LAST FLOOR once that's all there is.
    var nextEnemyLabel: String {
        if let waiting = nextEnemyType { return waiting.name }
        if runMode == .journey && currentFloor >= Journey.numberedFloors { return Journey.lastFloorName }
        return Journey.zone(forFloor: currentFloor + 1, mode: runMode).name
    }
    var nextEnemyIsBoss: Bool { nextEnemyType != nil && DungeonGame.isBoss(floor: nextEnemyFloor) }

    // MARK: - Next-boss preview
    // Every zone ends in a boss on its 10th floor. Showing it coming — a
    // silhouette and a countdown — turns "just another floor" into a build-up.

    /// The boss floor at the end of the current zone (10, 20, 30…).
    /// The Keeper is the only boss without a multiple of 10.
    var nextBossFloor: Int { isOnLastFloor ? currentFloor : ((currentFloor - 1) / 10 + 1) * 10 }

    /// Floors left before the boss. 0 means you're on the boss floor now.
    var floorsUntilBoss: Int { nextBossFloor - currentFloor }

    /// Who's waiting on that floor, and their signature trick. The boss floor
    /// is always inside the current zone, so the current zone's boss it is.
    var nextBossEnemy: EnemyType? { DungeonGame.zoneBossEnemies[currentZone.id] }
    var nextBossGimmick: BossGimmick { DungeonGame.bossGimmick(forZone: currentZone.id) }

    // MARK: - Computed properties

    /// Not private: shrine prices follow it too (ShrinePrice in FloorEvents.swift).
    var goldMultiplier: Double {
        let runLvl      = upgrades.first(where: { $0.id == "goldmult" })?.level ?? 0
        let prestigeLvl = shardUpgradeLevel("goldrush")
        return 1.0 + Double(runLvl) * 0.10 + Double(prestigeLvl) * 0.15
    }

    /// The level of a shard upgrade as far as *this run* is concerned. On a
    /// journey that started from nothing, that's 0, whatever the player owns.
    /// Every effect of a shard upgrade asks here, so none can sneak through.
    private func shardUpgradeLevel(_ id: String) -> Int {
        guard usesCarriedPower else { return 0 }
        return prestigeUpgrades.first(where: { $0.id == id })?.level ?? 0
    }

    // MARK: - New-mechanic prestige bonuses (Phase 2 rework)

    /// Soul Anchor: the fraction of the at-risk pot you keep when you fall.
    var soulAnchorFraction: Double {
        Double(shardUpgradeLevel("soulanchor")) * 0.15
    }
    /// Avarice: raises the greed ceiling. Public so the descent-bar gauge scales.
    var effectiveGreedCap: Double {
        DungeonGame.greedCap + Double(shardUpgradeLevel("avarice"))
    }
    /// Adrenaline: scales ability cooldowns down (1.0 = unchanged). Also
    /// handed to HordeFight so the upgrade works in hordes too.
    var abilityCooldownScale: Double {
        1.0 - Double(shardUpgradeLevel("adrenaline")) * 0.10
    }

    // Gold awarded for slaying the enemy on a given floor. This formula used to
    // be written out in two places — live combat and the offline simulation —
    // which is exactly the kind of duplication that drifts. Centralizing it
    // here means the greed multiplier (Phase 1b) gets multiplied in ONCE and
    // both the live game and offline progress pick it up automatically.
    static let bossGoldBonus = 3.0
    func goldReward(floor: Int, isBoss: Bool) -> Int {
        let bossBonus = isBoss ? DungeonGame.bossGoldBonus : 1.0
        return Int(Double(floor + Int.random(in: 1...3)) * goldMultiplier * bossBonus * greedMultiplier)
    }

    var prestigeThreshold: Int {
        let hungerLevel = shardUpgradeLevel("hunger")
        return max(1, 5 - hungerLevel * 2)
    }

    func effectiveCost(for upgrade: Upgrade) -> Int {
        let cunningLevel = shardUpgradeLevel("cunning")
        let discount = 1.0 - Double(cunningLevel) * 0.10
        return max(1, Int(Double(upgrade.cost) * discount))
    }

    var autoRestartEnabled: Bool {
        shardUpgradeLevel("autorestart") > 0
    }

    var currentZone: Zone {
        Journey.zone(forFloor: currentFloor, mode: runMode)
    }

    var currentStageLabel: String { isOnLastFloor ? "LAST" : DungeonGame.stageLabel(floor: currentFloor) }

    var displayIsBoss: Bool {
        guard displayMonsterMaxHp > 0 else { return false }
        return isBossFloor(currentFightFloor)
    }

    var tickInterval: Double {
        let runLvl      = upgrades.first(where: { $0.id == "speed" })?.level ?? 0
        let prestigeLvl = shardUpgradeLevel("speed")
        return max(0.30, 0.80 - Double(runLvl) * 0.05 - Double(prestigeLvl) * 0.06)
    }

    private var equippedSetBonusRarity: ItemRarity? {
        guard equippedItems.count == EquipmentSlot.allCases.count else { return nil }
        let rarities = Set(equippedItems.values.map { $0.rarity })
        return rarities.count == 1 ? rarities.first : nil
    }

    var hasClaimableQuest: Bool {
        dailyQuests.contains { $0.isComplete && !$0.claimed } ||
        (!dailyCompletionBonusClaimed && dailyQuests.allSatisfy { $0.claimed }) ||
        // The daily supply crate lights the badge too, but only once the
        // tutorial is over: in minute one a red dot is a distraction.
        (canClaimSupplyCrate && TutorialStep.current == .done)
    }

    var allQuestsClaimed: Bool {
        !dailyQuests.isEmpty && dailyQuests.allSatisfy { $0.claimed }
    }

    // MARK: - Init

    /// Where everything this game persists is stored: the run save, the
    /// codex, the Hall of the Fallen, the supply crate's day and a few flags.
    /// The app always uses `.standard`. Tests pass a throwaway suite so they
    /// can run in parallel without sharing one save, and never wipe the
    /// real save on the simulator they run on.
    @ObservationIgnored let defaults: UserDefaults

    init(character: CharacterClass, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        fallenHeroes = HallOfTheFallen.load(from: defaults)
        codex        = Codex.load(from: defaults)
        cellar       = Cellar.load(from: defaults)
        journeyRecord = JourneyRecord.load(from: defaults)
        characterID = character.id
        heroMaxHp   = character.baseHP
        heroHp      = character.baseHP
        heroAtk     = character.baseATK
        heroDef     = character.baseDEF
        heroRegen   = character.baseRegen

        let today = DungeonGame.todayDateKey()
        dailyQuestDateString = today
        dailyQuests = DungeonGame.selectQuestsForDay(today)
    }

    // MARK: - Gameplay

    func log(_ msg: String) {
        combatLog.append(msg)
        if combatLog.count > 60 { combatLog.removeFirst() }
    }

    func tick() {
        guard !isGameOver, !isEndingPending else { return }

        // Ability cooldown and the Shield Wall window count down in real time.
        if abilityCooldownRemaining > 0 { abilityCooldownRemaining = max(0, abilityCooldownRemaining - tickInterval) }
        if guardSecondsRemaining  > 0 { guardSecondsRemaining  = max(0, guardSecondsRemaining  - tickInterval) }

        if heroHp <= 0 {
            if let idx = usableItems.firstIndex(where: { $0.kind == .revive }) {
                usableItems.remove(at: idx)
                heroHp = max(1, heroMaxHp / 3)
                inCombat = false
                ticksUntilFight = 3
                log("🔮 Phoenix Charm activates! You are revived with \(heroHp) HP!")
                onHeroHeal?(heroHp)
                return
            }
            isGameOver = true
            inCombat   = false
            lastSlayer = monsterName.isEmpty ? nil : monsterName
            // fallenHeroes only grows on RESTART, so "empty" means this is the
            // first death this player has ever had (the FTUE's big moment).
            Analytics.heroDied(floor: currentFloor, deepestEver: deepestFloorEver,
                               isFirstDeath: !hasFallenBefore)
            log("Hero has fallen. Tap Restart to try again.")
            onHeroDeath?()
            return
        }

        if inCombat {
            // Turn-based: in manual mode combat waits for the player's tap.
            // Auto-battle (the toggle) takes a full turn each tick instead.
            if autoBattle { autoTurn() }
        } else {
            if heroRegen > 0 && heroHp < heroMaxHp {
                heroHp = min(heroMaxHp, heroHp + heroRegen)
            }
            ticksUntilFight -= 1
            if ticksUntilFight <= 0 { spawnMonster() }
        }
    }

    func restart() {
        // The player accepted the death: carve it into the Hall of the Fallen
        // (a Second Wind revive never reaches here, so it doesn't count).
        if let fall = currentFall {
            fallenHeroes = HallOfTheFallen.record(fall, in: defaults)
            runFalls += 1
        }
        lastSlayer = nil
        stripActiveEffects()
        usableItems         = []
        pendingFloorEvent   = nil
        // Soul Anchor salvages a fraction of the pot before the rest is forfeited.
        let anchored = Int(Double(atRiskGold) * soulAnchorFraction)
        if anchored > 0 { gold += anchored; log("⚓ Soul Anchor salvages \(anchored)g.") }
        atRiskGold          = 0
        greedMultiplier     = 1.0
        pendingRestSite     = false
        abilityCooldownRemaining = 0
        guardSecondsRemaining    = 0
        incomingHeavy            = false
        heroHp              = heroMaxHp
        currentFloor        = 1
        currentFightFloor   = 0
        inCombat            = false
        ticksUntilFight     = 3
        isGameOver          = false
        isEndingPending     = false
        pendingBossVictory  = nil
        pendingZoneUnlock   = nil
        displayMonsterHp    = 0
        displayMonsterMaxHp = 0
        displayMonsterName  = ""
        clearHorde()
        log("The hero rises again. Descending...")
        checkAndRefreshDailyQuests()
    }

    // MARK: - Rest sites (push-your-luck banking)

    /// Make camp: bank the at-risk gold (now safe + spendable), heal to full,
    /// and reset greed to 1.0. Safety costs you the greed you'd built up.
    ///
    /// Not on THE LAST FLOOR. REST works at any moment, even mid-fight, and a
    /// full heal on tap would take all the danger out of the Keeper. The camp
    /// before the door is the exception: that one is the last.
    func rest() {
        guard canRest else { return }
        gold += atRiskGold
        atRiskGold = 0
        greedMultiplier = 1.0
        heroHp = heroMaxHp
        pendingRestSite = false
        log("⛺ You make camp — gold banked, wounds healed, greed reset.")
    }

    var canRest: Bool { !isOnLastFloor || pendingRestSite }

    /// A boss fell: stop at the camp behind it. For Remove Ads owners the pot is
    /// doubled right here, the same deal as their away gold and daily crate.
    ///
    /// This lives in the game and not on the camp screen on purpose. A screen can
    /// appear many times for one camp (a relaunch, an overlay closing), but the
    /// boss only falls once.
    func openCamp() {
        pendingRestSite  = true
        isCampPotDoubled = false
        // Read from this game's own storage (the app's is .standard, where
        // StoreManager records the purchase), so tests can switch it on.
        if defaults.bool(forKey: StoreManager.removeAdsID) { doubleCampPot() }
    }

    /// Double the pot, once per camp. It stays at risk: REST banks it, and
    /// DESCEND carries the doubled pot on into the dark.
    func doubleCampPot() {
        guard pendingRestSite, !isCampPotDoubled, atRiskGold > 0 else { return }
        // Up to the ceiling, and never down to it if the pot is already past.
        if atRiskGold < DungeonGame.potDoublingCeiling {
            atRiskGold = min(atRiskGold * 2, DungeonGame.potDoublingCeiling)
        }
        isCampPotDoubled = true
        log("✨ The pot is doubled: \(atRiskGold)g at risk.")
    }

    /// Decline the rest site and push deeper. Greed keeps climbing, and so do
    /// the stakes — your at-risk pot rides on surviving to the next camp.
    func descendPastRestSite() {
        pendingRestSite = false
        log("You press deeper into the dark...")
    }

    // MARK: - The end of a journey, and what comes after

    /// Standing on THE LAST FLOOR (or outside its door).
    var isOnLastFloor: Bool { runMode == .journey && currentFloor == Journey.lastFloor }

    /// The floor as players should see it: "34", or THE LAST FLOOR.
    var floorLabel: String { isOnLastFloor ? Journey.lastFloorName : "\(currentFloor)" }

    /// Which room to draw. THE LAST FLOOR is the far end of Hell's Gate, so it
    /// uses that level's boss room.
    var sceneryFloor: Int { isOnLastFloor ? Journey.numberedFloors : currentFloor }

    var isEndlessUnlocked: Bool { journeyRecord.endlessUnlocked }

    /// The Keeper is down. Bank everything (there's nobody left to lose it to),
    /// write the ending into the record, and stop until the player chooses.
    private func finishJourney() {
        let earned = goldReward(floor: currentFloor, isBoss: true)
        gold      += atRiskGold + earned
        atRiskGold = 0
        greedMultiplier = 1.0
        inCombat        = false
        incomingHeavy   = false
        clearHorde()

        updateQuestProgress(type: .killAny, value: 1)
        updateQuestProgress(type: .clearFloors, value: 1)
        updateQuestProgress(type: .earnGold, value: earned)
        updateQuestProgress(type: .killBoss, value: 1)

        // The Keeper isn't a monster, only wearing one's body, so there's no
        // codex entry and nothing for the bottle.
        let isFirstTime = !journeyRecord.hasFinished(characterID)
        journeyRecord.finish(characterID, wearing: heroLook)
        // The hero's legacy bonus, felt from the next run on, like always.
        if !retiredCharacterIDs.contains(characterID) { retiredCharacterIDs.append(characterID) }
        isEndingPending = true
        Analytics.journeyFinished(heroID: characterID, finished: journeyRecord.finishedHeroIDs.count,
                                  isFirstTime: isFirstTime)

        onGoldEarned?(earned)
        onMonsterDeath?()
        displayMonsterHp    = 0
        displayMonsterMaxHp = 0
        displayMonsterName  = ""
        log("The Keeper falls. \(character.name)'s journey is over.")
        save()   // hours of work: don't trust it to the next floor change
    }

    /// From the ending: keep this hero, their gear and their upgrades, and go on
    /// past the bottom. Everything in the vault comes along from here.
    func continueIntoEndless() {
        guard isEndingPending else { return }
        isEndingPending = false
        runMode         = .endless   // floor 71 is an ordinary floor again
        nextEnemyFloor  = 0
        if !usesCarriedPower { addCarriedPower() }
        openVault()
        heroHp          = heroMaxHp
        currentFightFloor = 0
        ticksUntilFight = 3
        Analytics.runStarted(mode: .endless, heroID: characterID, floor: currentFloor)
        log("There is always one more floor...")
        save()
    }

    /// Give up the current run and start again from floor 1, on a journey or in
    /// Endless. A journey starts from nothing and puts everything in the vault;
    /// Endless takes everything out. Either way the pot is lost, like in a RESTART.
    func startRun(_ mode: RunMode) {
        guard mode == .journey || isEndlessUnlocked else { return }
        restart()          // first, so a fall is recorded in the mode it happened in
        if runMode == .endless && mode == .endless { save(); return }   // nothing to pack or unpack
        // Leaving a journey for Endless: its gold comes along, like its gear.
        if runMode == .journey && mode == .endless { vault.store(gold: gold, gear: []) }
        runMode = mode
        resetRunState()
        Analytics.runStarted(mode: mode, heroID: characterID, floor: 1)
        save()
    }

    /// A save from before journeys existed. Nobody loses their place:
    ///   • up to floor 71, the run becomes that hero's journey
    ///   • deeper than that, it becomes an Endless run, and the hero has clearly
    ///     been past the end, so they get their ending
    /// `deepestFloor` starts over with every hero, so it speaks for this one.
    /// `deepestFloorEver` is shared by all of them, so it can only open Endless.
    private func adoptPreJourneyRun() {
        runMode = currentFloor > Journey.lastFloor ? .endless : .journey
        if max(currentFloor, deepestFloor) > Journey.lastFloor {
            journeyRecord.finish(characterID)
        }
        // An ending comes with that hero's legacy bonus. That includes heroes
        // the record found in the Hall of the Fallen (see JourneyRecord.load).
        for id in journeyRecord.finishedHeroIDs where !retiredCharacterIDs.contains(id) {
            retiredCharacterIDs.append(id)
        }
        if deepestFloorEver > Journey.numberedFloors { journeyRecord.unlockEndless() }
        // An ordinary monster can't stand in for the Keeper. Let them walk in.
        if isOnLastFloor && inCombat { inCombat = false; ticksUntilFight = 3 }
    }

    /// Blessing special effects, summed across stacks. Used by dungeon combat and
    /// handed to HordeFight, so blessings work in a horde too. Formulas live in `BlessingCombat`.
    var splashFraction:   Double { activeEffects.reduce(0.0) { $0 + $1.splashDamagePercent } }
    var thornsFraction:   Double { activeEffects.reduce(0.0) { $0 + $1.thornsDamagePercent } }
    var killHealFraction: Double { activeEffects.reduce(0.0) { $0 + $1.onKillHealPercent } }

    private func spawnMonster() {
        let f      = currentFloor
        currentFightFloor = f
        incomingHeavy = false   // a fresh enemy starts clean, not mid-telegraph
        let isBoss = isBossFloor(f)

        let enemy    = enemyArriving(onFloor: f)
        let strength = Journey.strength(of: enemy, floor: f, isBoss: isBoss)
        planNextEnemy(after: f)

        currentEnemyType = enemy
        monsterName      = isOnLastFloor ? Journey.keeperName : enemy.name
        monsterMaxHp     = strength.scaledHp(floor: f, isBoss: isBoss)
        monsterAtk       = strength.scaledAtk(floor: f, isBoss: isBoss)
        // Phase 2c: a boss gets its zone's signature gimmick; normal enemies none.
        bossGimmick         = isBoss ? DungeonGame.bossGimmick(forZone: currentZone.id) : .none
        // The very first boss a player meets is softened (see firstBossHpScale).
        // Live combat only: the offline sim and death estimate stay full
        // strength, so they err on the side of caution.
        if isBoss && DungeonGame.appliesFirstBossGrace(floor: f, deepestFloorEver: deepestFloorEver) {
            monsterMaxHp = max(1, Int(Double(monsterMaxHp) * DungeonGame.firstBossHpScale))
            bossGimmick  = .none
        }
        monsterHp        = monsterMaxHp
        bossShieldHits      = 0
        bossTurnCount       = 0
        bossEnrageAnnounced = false
        inCombat         = true
        displayMonsterHp    = monsterHp
        displayMonsterMaxHp = monsterMaxHp
        displayMonsterName  = monsterName
        onMonsterSpawn?(enemy)
        if isBoss {
            log("⚔ BOSS \(currentStageLabel): \(monsterName) [\(monsterHp) hp] — Defeat for rewards!")
        } else {
            log("Stage \(DungeonGame.stageLabel(floor: f)): \(monsterName) [\(monsterHp) hp] appears!")
        }
    }

    /// One hero attack on the current enemy: crit roll, damage, and the
    /// consequences — a kill (gold into the at-risk pot, floor advance, drops)
    /// or a survivor (hit feedback). Does NOT include the enemy's counter-attack;
    /// that lives in enemyRetaliate(). Called by both the auto-tick and a tap.
    private func heroStrike() {
        onHeroAttack?()

        let isCrit  = Double.random(in: 0...1) < heroCritChance
        var heroDmg = max(1, isCrit ? heroAtk * 2 : heroAtk)
        // A shielded boss blunts incoming strikes, and the shield wears down.
        if bossShielded {
            heroDmg = max(1, Int(Double(heroDmg) * DungeonGame.shieldDamageMult))
            bossShieldHits -= 1
            if bossShieldHits == 0 { log("\(monsterName)'s shield shatters!") }
        }
        monsterHp -= heroDmg

        // Announce enrage once, the first time the boss is knocked low.
        if !bossEnrageAnnounced, monsterHp > 0, bossEnraged {
            bossEnrageAnnounced = true
            log("💢 \(monsterName) is ENRAGED!")
        }

        if monsterHp <= 0 && isOnLastFloor {
            if isCrit { onHeroCrit?(heroDmg) } else { onMonsterDamageTaken?(heroDmg) }
            finishJourney()
        } else if monsterHp <= 0 {
            let killedOnFloor = currentFloor
            let isBossKill    = DungeonGame.isBoss(floor: killedOnFloor)
            recordKill(isBoss: isBossKill)
            let earned = goldReward(floor: killedOnFloor, isBoss: isBossKill)
            atRiskGold += earned   // earnings join the at-risk pot, not banked gold
            inCombat        = false
            ticksUntilFight = 2
            incomingHeavy = false   // killing the enemy cancels any wind-up

            let prevDeepest = deepestFloorEver
            currentFloor   += 1
            deepestFloorEver = max(deepestFloorEver, currentFloor)
            // Push-your-luck: every floor cleared without resting cranks greed up.
            greedMultiplier = min(effectiveGreedCap, greedMultiplier + DungeonGame.greedPerFloor)
            // Boss floors hand out a rest-site decision (below) instead of a
            // random floor event, so only roll an event on non-boss floors.
            if !isBossKill { checkForFloorEvent() }
            hordeFloorCleared()
            if currentFloor > deepestFloor {
                deepestFloor = currentFloor
                if deepestFloor > 1 && deepestFloor % 5 == 0 {
                    log("--- STAGE \(DungeonGame.stageLabel(floor: deepestFloor)) REACHED ---")
                }
            }

            // Quest progress
            updateQuestProgress(type: .killAny, value: 1)
            updateQuestProgress(type: .clearFloors, value: 1)
            updateQuestProgress(type: .earnGold, value: earned)
            updateQuestProgress(type: .reachFloor, value: currentFloor)
            if isBossKill { updateQuestProgress(type: .killBoss, value: 1) }

            // Zone unlock — first time ever entering this zone
            if let zone = DungeonGame.zones.first(where: { $0.minFloor == currentFloor }),
               zone.minFloor > 1, currentFloor > prevDeepest {
                pendingZoneUnlock = zone
                Analytics.zoneUnlocked(zoneID: zone.id, zoneName: zone.name)
                GameCenterManager.shared.reportAchievement(GCAchievement.firstZone)
            }

            // Game Center — submit score and check floor achievements when breaking personal best
            if currentFloor > prevDeepest {
                checkGameCenterFloorMilestones(prevDeepest: prevDeepest)
            }

            if isCrit { onHeroCrit?(heroDmg) } else { onMonsterDamageTaken?(heroDmg) }
            onGoldEarned?(earned)
            onMonsterDeath?()
            displayMonsterHp    = 0
            displayMonsterMaxHp = 0
            displayMonsterName  = ""

            // Priest passive heal after each kill
            if character.healChance > 0 && Double.random(in: 0...1) < character.healChance {
                let healAmt = max(1, heroMaxHp / 8)
                heroHp = min(heroMaxHp, heroHp + healAmt)
                onHeroHeal?(healAmt)
                log("Divine light heals +\(healAmt) HP")
            }

            // Blood Rush: each active effect with onKillHealPercent > 0 restores
            // a fraction of max HP. Multiple stacks add together before rounding.
            let healAmt = BlessingCombat.killHeal(maxHp: heroMaxHp, fraction: killHealFraction)
            if healAmt > 0 {
                heroHp = min(heroMaxHp, heroHp + healAmt)
                onHeroHeal?(healAmt)
                log("❤️‍🔥 Blood Rush: +\(healAmt) HP!")
            }

            if isBossKill {
                let killedZone = Journey.zone(forFloor: killedOnFloor, mode: runMode)
                pendingBossVictory = BossVictory(
                    stageLabel: DungeonGame.stageLabel(floor: killedOnFloor),
                    zoneName:   killedZone.name,
                    zoneIcon:   killedZone.icon,
                    bossName:   monsterName,
                    goldEarned: earned
                )
                Analytics.bossDefeated(floor: killedOnFloor, zone: killedZone.name, bossName: monsterName)
                log(isCrit
                    ? "⚡ CRITICAL BLOW! BOSS DEFEATED! +\(earned)g  |  Stage -> \(DungeonGame.stageLabel(floor: currentFloor))"
                    : "⚔ BOSS DEFEATED! +\(earned)g  |  Stage -> \(DungeonGame.stageLabel(floor: currentFloor))")
                // Reaching a boss clears a rest site — pause for the Descend / Rest choice.
                openCamp()
                if let drop = EquipmentDrop.rollBoss(floor: killedOnFloor, luck: greedMultiplier) { receiveDrop(drop) }
            } else {
                log(isCrit
                    ? "⚡ CRIT! \(monsterName) slain! +\(earned)g  |  Stage -> \(DungeonGame.stageLabel(floor: currentFloor))"
                    : "\(monsterName) slain! +\(earned)g  |  Stage -> \(DungeonGame.stageLabel(floor: currentFloor))")
                if let drop = EquipmentDrop.roll(floor: killedOnFloor, luck: greedMultiplier) { receiveDrop(drop) }
            }
        } else {
            onMonsterHurt?()
            if isCrit { onHeroCrit?(heroDmg) } else { onMonsterDamageTaken?(heroDmg) }
            displayMonsterHp = max(0, monsterHp)
            if isCrit {
                log("⚡ CRITICAL HIT! \(monsterName) takes \(heroDmg)! [\(monsterHp)/\(monsterMaxHp) hp]")
            } else {
                log("You strike \(monsterName) for \(heroDmg). [\(monsterHp)/\(monsterMaxHp) hp]")
            }

        }
    }

    /// The enemy's counter-attack. Called ONLY by the auto-tick — never by a
    /// player tap, so tapping deals damage with zero added risk.
    private func enemyRetaliate() {
        // Knight / Templar block passive — a chance to negate the hit entirely.
        let isBlocked = character.blockChance > 0 && Double.random(in: 0...1) < character.blockChance
        if isBlocked {
            onHeroBlock?()
            log("\(character.name) blocks the attack!")
        } else {
            var dmg = max(1, monsterAtk - heroDef)
            if bossEnraged { dmg = Int(Double(dmg) * DungeonGame.enrageDamageMult) }   // enraged boss hits harder
            // Shield Wall (and any future guard effect) softens the blow.
            if guardSecondsRemaining > 0 { dmg = max(1, Int(Double(dmg) * (1 - guardReduction))) }
            heroHp = max(0, heroHp - dmg)
            onMonsterAttack?()
            onHeroHurt?()
            onHeroDamageTaken?(dmg)
            log("\(monsterName) hits \(dmg) — Hero \(heroHp)/\(heroMaxHp)hp")

            // Thorn Mantle: reflect a portion of the incoming damage back to the
            // monster. Capped at max(1, monsterHp - 1) so thorns can't deal the
            // killing blow — the hero finishes the job on their next strike.
            let reflected = BlessingCombat.thornsReflect(incoming: dmg, fraction: thornsFraction,
                                                         attackerHp: monsterHp)
            if reflected > 0 {
                monsterHp -= reflected
                displayMonsterHp = max(0, monsterHp)
                log("🌿 Thorns reflect \(reflected) damage!")
            }
        }
    }

    /// The enemy's turn, taken right after the hero's (turn-based). Usually a
    /// normal hit, but sometimes it winds up a heavy: that deals no damage now —
    /// it sets `incomingHeavy`, and the player's next action resolves it.
    private func enemyTurn() {
        guard !incomingHeavy else { return }   // already winding up; waits for the player

        // Phase 2c: on a cadence, a boss spends its turn on its gimmick instead
        // of attacking. (Enrage is passive — handled in the damage code.)
        if isBossFloor(currentFightFloor) {
            bossTurnCount += 1
            if bossGimmick == .shield, bossTurnCount % DungeonGame.shieldEveryTurns == 0 {
                bossShieldHits = DungeonGame.shieldHits
                log("🛡 \(monsterName) raises a shield — strikes are blunted!")
                return
            }
            if bossGimmick == .lifesteal, bossTurnCount % DungeonGame.lifestealEveryTurns == 0 {
                let heal = max(1, Int(Double(monsterMaxHp) * DungeonGame.lifestealFraction))
                monsterHp = min(monsterMaxHp, monsterHp + heal)
                displayMonsterHp = monsterHp
                log("✚ \(monsterName) regenerates \(heal) HP!")
                return
            }
        }

        let heavyChance = isBossFloor(currentFightFloor)
            ? DungeonGame.heavyChanceBoss : DungeonGame.heavyChanceNormal
        if DungeonGame.heaviesAllowed(tutorialStep: TutorialStep.current),
           Double.random(in: 0...1) < heavyChance {
            incomingHeavy = true
            onEnemyWindup?()
            log("⚠️ \(monsterName) winds up a heavy attack — dodge or strike through!")
        } else {
            enemyRetaliate()
        }
    }

    /// The wound-up heavy landing on the hero (heavyAttackMultiplier× a normal hit).
    private func resolveHeavyHit() {
        var dmg = max(1, Int(Double(monsterAtk) * DungeonGame.heavyAttackMultiplier) - heroDef)
        if bossEnraged { dmg = Int(Double(dmg) * DungeonGame.enrageDamageMult) }
        if guardSecondsRemaining > 0 { dmg = max(1, Int(Double(dmg) * (1 - guardReduction))) }
        heroHp = max(0, heroHp - dmg)
        onMonsterAttack?()
        onHeroHurt?()
        onHeroDamageTaken?(dmg)
        log("💥 HEAVY HIT! \(monsterName) crushes you for \(dmg)!")
    }

    /// One automated turn for Auto-battle: dodge a telegraphed heavy, else strike.
    /// Mirrors what an attentive player would tap.
    private func autoTurn() {
        if incomingHeavy { playerDodge() } else { playerStrike() }
    }

    /// Whether the player can act right now (gates the pad + its tap juice).
    var canTap: Bool { inCombat && !isGameOver && !pendingRestSite }

    /// The player's turn: the hero strikes, then — turn-based — the enemy
    /// responds (a normal hit or a heavy wind-up). If the enemy is mid-wind-up,
    /// this is the "strike through" choice: attack but eat the heavy, unless
    /// your blow kills it first.
    func playerStrike() {
        guard canTap else { return }
        if incomingHeavy {
            heroStrike()
            if inCombat { resolveHeavyHit() }
            incomingHeavy = false
            return
        }
        heroStrike()
        if inCombat { enemyTurn() }
    }

    /// The player's turn spent dodging a telegraphed heavy: it's negated and the
    /// hero doesn't attack. Safe, but it costs you a turn of offense.
    func playerDodge() {
        guard incomingHeavy, !isGameOver, !pendingRestSite else { return }
        incomingHeavy = false
        onHeroDodge?()
        log("💨 You dodge the heavy blow!")
    }

    /// Fire the current class's signature ability, if it's off cooldown.
    func activateAbility() {
        guard canUseAbility else { return }
        let a = character.signatureAbility
        // Don't waste a damage burst when there's no enemy in front of you.
        if case .burst = a.effect, !inCombat { return }
        abilityCooldownRemaining = a.cooldown * abilityCooldownScale
        switch a.effect {
        case .burst(let hits):
            log("⚔️ \(a.name)!")
            // Reuse the normal strike path — each hit can crit and any can land
            // the kill. Guard on inCombat so it stops the instant the enemy drops.
            for _ in 0..<hits where inCombat { heroStrike() }
        case .heal(let fraction):
            let target = max(1, Int(Double(heroMaxHp) * fraction))
            let healed = min(target, heroMaxHp - heroHp)
            if healed > 0 {
                heroHp += healed
                onHeroHeal?(healed)
            }
            log("✨ \(a.name) — +\(healed) HP")
        case .guardUp(let seconds, let reduction):
            guardSecondsRemaining = seconds
            guardReduction = reduction
            onHeroBlock?()
            log("🛡️ \(a.name) — incoming damage cut for \(Int(seconds))s")
        }
    }

    // MARK: Buying gold upgrades
    //
    // Buying is split in two: `buyUpgradeLevel` changes the hero, and
    // `reportUpgrade` tells the rest of the world. A tap does both. A hold
    // buys up to 20 levels a second, so it reports once at the end; otherwise
    // one long press would flood PostHog and push everything else out of the
    // 60-line combat log.

    /// A single tap: one level, reported right away.
    @discardableResult
    func buyUpgrade(id: String) -> Bool {
        guard buyUpgradeLevel(id: id) else { return false }
        reportUpgrade(id: id, levels: 1)
        return true
    }

    /// Several levels in one go (the VoiceOver actions). Stops early when the
    /// gold runs out. Returns how many it bought.
    @discardableResult
    func buyUpgrades(id: String, upTo limit: Int) -> Int {
        var bought = 0
        while bought < limit, buyUpgradeLevel(id: id) { bought += 1 }
        if bought > 0 { reportUpgrade(id: id, levels: bought) }
        return bought
    }

    /// How many levels the banked gold covers right now, and their total price.
    /// Walks up the real prices one by one, because each level costs more than
    /// the last and Cunning Mind's discount rounds every price separately.
    func affordableLevels(id: String, limit: Int = .max) -> (levels: Int, cost: Int) {
        guard var upgrade = upgrades.first(where: { $0.id == id }) else { return (0, 0) }
        var levels = 0
        var total = 0
        while levels < limit {
            let next = effectiveCost(for: upgrade)
            guard total + next <= gold else { break }
            total += next
            levels += 1
            upgrade.level += 1
        }
        return (levels, total)
    }

    /// Pays for one level and applies its stat. Says nothing to anyone:
    /// whoever calls this must call `reportUpgrade` when they're done.
    func buyUpgradeLevel(id: String) -> Bool {
        guard let i = upgrades.firstIndex(where: { $0.id == id }) else { return false }
        let cost = effectiveCost(for: upgrades[i])
        guard gold >= cost else { return false }

        gold -= cost
        upgrades[i].level += 1

        switch id {
        case "atk":
            heroAtk += 1
        case "def":
            heroDef += 1
        case "maxhp":
            heroMaxHp += 10
            heroHp = min(heroHp + 10, heroMaxHp)
        case "regen":
            heroRegen += 1
        default:
            break   // gold and speed are read from the level itself
        }
        return true
    }

    /// One analytics event and one combat-log line for `levels` new levels.
    func reportUpgrade(id: String, levels: Int) {
        guard levels > 0, let upgrade = upgrades.first(where: { $0.id == id }) else { return }
        let lvl = upgrade.level
        Analytics.upgradePurchased(id: id, name: upgrade.name, newLevel: lvl, levelsBought: levels)
        // FTUE funnel: the first upgrade this install ever buys. Did the
        // "spend your gold" hint land, and how deep were they when it did?
        if !defaults.bool(forKey: DungeonGame.firstUpgradeLoggedKey) {
            defaults.set(true, forKey: DungeonGame.firstUpgradeLoggedKey)
            Analytics.firstUpgradeBought(id: id, deepestEver: deepestFloorEver)
        }

        switch id {
        case "atk":      log("Blade honed -> ATK \(heroAtk)")
        case "def":      log("Armor forged -> DEF \(heroDef)")
        case "maxhp":    log("Body fortified -> MaxHP \(heroMaxHp)")
        case "regen":    log("Mind honed -> Regen \(heroRegen)/s")
        case "goldmult": log("Eye trained -> Gold +\(lvl * 10)%")
        case "speed":    log("Strikes quickened -> Speed +\(lvl * 5)%")
        default:         break
        }
    }

    @discardableResult
    func buyPrestigeUpgrade(id: String) -> Bool {
        guard let i = prestigeUpgrades.firstIndex(where: { $0.id == id }),
              !prestigeUpgrades[i].isMaxed,
              soulShards >= prestigeUpgrades[i].shardCost else { return false }

        soulShards -= prestigeUpgrades[i].shardCost
        prestigeUpgrades[i].level += 1
        let u = prestigeUpgrades[i]
        Analytics.prestigeUpgradePurchased(id: u.id, name: u.name, newLevel: u.level)
        log("Unlocked: \(u.name) Lv\(u.level) — \(u.currentEffect)")
        return true
    }

    func prestigeShardValue() -> Int { max(0, deepestFloor - (prestigeThreshold - 1)) }
    func canPrestige() -> Bool       { prestigeShardValue() > 0 }

    func prestige(switchingTo newCharacter: CharacterClass? = nil) {
        guard canPrestige() else { return }

        // Retiring used to hand out the hero's legacy bonus too, from as early
        // as floor 5. That bonus is now the reward for finishing the hero's
        // journey (finishJourney). Bonuses claimed the old way are kept.
        if let newChar = newCharacter {
            // Leaving before the end: no ending and no legacy bonus, but they
            // do get a goodbye and a place in the Hall. (Finished heroes have
            // had their ending.)
            if !isEndingPending {
                let leaving = FallenHero(heroName: character.name, characterID: characterID,
                                         floor: currentFloor, goldLost: atRiskGold,
                                         greed: greedMultiplier, slainBy: nil, date: .now,
                                         onLastFloor: isOnLastFloor, turnedBack: true, look: heroLook)
                fallenHeroes = HallOfTheFallen.record(leaving, in: defaults)
                farewell = leaving
            }
            beginStory(of: newChar)
        }

        let earned = prestigeShardValue()
        soulShards += earned
        totalPrestiges += 1
        Analytics.prestigeCompleted(shardsEarned: earned, totalShards: soulShards, deepestFloor: deepestFloor)

        // Game Center — prestige leaderboards and achievements
        let gc = GameCenterManager.shared
        gc.submitScore(totalPrestiges, to: GCLeaderboard.prestigeCount)
        gc.submitScore(soulShards, to: GCLeaderboard.soulShards)
        if totalPrestiges == 1  { gc.reportAchievement(GCAchievement.firstPrestige) }
        if totalPrestiges == 5  { gc.reportAchievement(GCAchievement.prestige5) }
        if totalPrestiges == 10 { gc.reportAchievement(GCAchievement.prestige10) }

        log("=== PRESTIGE ===")
        if let newChar = newCharacter {
            log("Hero retired. New champion: \(newChar.name)")
        }
        log("Earned \(earned) Soul Shard\(earned == 1 ? "" : "s"). Total: \(soulShards)")
        log("Resetting run...")

        resetRunState()
    }

    /// Swap the active hero without requiring a prestige-eligible run. Unlike
    /// `prestige(switchingTo:)`, this grants no soul shards, doesn't count as
    /// a prestige, and doesn't add a legacy bonus — it's a free,
    /// anytime convenience. Every piece of account-wide progress (soul
    /// shards, prestige upgrades, deepest floor ever, total prestiges,
    /// legacy bonuses, equipped gear, and inventory) survives untouched;
    /// only the current run resets, same as `restart()`.
    ///
    /// One exception: a hero who has just finished their journey has earned
    /// that run's soul shards, so leaving the ending this way still pays them.
    func changeCharacter(to newCharacter: CharacterClass) {
        if isEndingPending && canPrestige() {
            prestige(switchingTo: newCharacter)
            return
        }
        beginStory(of: newCharacter)
        log("Hero swapped to \(newCharacter.name). Resetting run...")
        resetRunState()
    }

    /// A new hero always starts with their own journey, whatever the last one
    /// was doing.
    private func beginStory(of newCharacter: CharacterClass) {
        if !journeyRecord.finishedHeroIDs.isEmpty && newCharacter.id != characterID {
            Analytics.heroStartedAfterEnding(heroID: newCharacter.id,
                                             finished: journeyRecord.finishedHeroIDs.count)
        }
        characterID = newCharacter.id
        runMode     = .journey
    }

    /// Resets the current run to a fresh start for whichever character is
    /// now active (`character`), then recomputes starting stats from
    /// permanent prestige upgrades, soul shards, legacy bonuses, and
    /// equipped gear. Shared by `prestige(switchingTo:)` and
    /// `changeCharacter(to:)` — the two paths that swap the active hero.
    private func resetRunState() {
        clearHorde()
        activeEffects      = []
        pendingFloorEvent  = nil
        atRiskGold         = 0
        greedMultiplier    = 1.0
        pendingRestSite    = false
        isEndingPending    = false
        abilityCooldownRemaining = 0
        guardSecondsRemaining    = 0
        incomingHeavy            = false
        currentFloor       = 1
        currentFightFloor  = 0
        deepestFloor       = 0
        inCombat           = false
        isGameOver         = false
        pendingBossVictory = nil
        pendingZoneUnlock  = nil
        ticksUntilFight    = 3
        upgrades           = upgrades.map { var u = $0; u.level = 0; return u }
        nextEnemyFloor     = 0
        runFalls           = 0

        // Just the hero, first: no gear on, no bonuses.
        let wornGear = Array(equippedItems.values)
        equippedItems   = [:]
        appliedSetBonus = nil
        heroMaxHp = character.baseHP
        heroAtk   = character.baseATK
        heroDef   = character.baseDEF
        heroRegen = character.baseRegen

        if runMode == .journey {
            // Everything else goes into the vault, and off they go.
            vault.store(gold: gold, gear: wornGear + inventory)
            gold             = 0
            inventory        = []
            usableItems      = []
            dismissDrop()
            usesCarriedPower = false
        } else {
            gold = 0
            // Put the same gear back on. (Not with equip(), which would log and
            // report every piece as if it were new.)
            for item in wornGear { equippedItems[item.slot.rawValue] = item; applyBonuses(of: item) }
            updateSetBonus()
            addCarriedPower()
            openVault()
        }
        heroHp = heroMaxHp
        displayMonsterHp    = 0
        displayMonsterMaxHp = 0
        displayMonsterName  = ""

        var bonusParts = ["ATK \(heroAtk)", "MaxHP \(heroMaxHp)"]
        if heroRegen > 0 { bonusParts.append("Regen \(heroRegen)/s") }
        if !activeLegacyIDs.isEmpty { bonusParts.append("Legacy ×\(activeLegacyIDs.count)") }
        log("Bonuses: \(bonusParts.joined(separator: ", "))")
    }

    /// What shards and legacies are worth, added to the hero of this run.
    private func addCarriedPower() {
        usesCarriedPower = true
        heroMaxHp += soulShards * 5 + shardUpgradeLevel("constitution") * 20 + legacyHpBonus
        heroAtk   += soulShards / 2 + legacyAtkBonus
        heroDef   += legacyDefBonus
        heroRegen += shardUpgradeLevel("veteran") + legacyRegenBonus
        gold      += shardUpgradeLevel("warchest") * 50
    }

    /// Endless: everything comes back out of the vault. The best gear goes on
    /// and the rest goes in the bag.
    ///
    /// The bag may end up over its limit, because throwing gear away here would
    /// break the promise that nothing is lost. So this doesn't use equip(), which
    /// drops the oldest piece from a full bag. The weakest go in first: once new
    /// loot starts pushing old pieces out, they're the ones to go.
    private func openVault() {
        guard !vault.isEmpty else { return }   // nothing new, so leave their outfit alone
        let stored = vault.takeAll()
        gold += stored.gold
        inventory = (inventory + stored.gear).sorted { itemScore($0) < itemScore($1) }
        for slot in EquipmentSlot.allCases {
            let worn = equippedItems[slot.rawValue]
            guard let best = inventory.last(where: { $0.slot == slot }),
                  itemScore(best) > (worn.map(itemScore) ?? -1) else { continue }
            inventory.removeAll { $0.id == best.id }
            if let worn { stripBonuses(of: worn); inventory.append(worn) }
            equippedItems[slot.rawValue] = best
            applyBonuses(of: best)
        }
        updateSetBonus()
    }

    func revive() {
        heroHp             = heroMaxHp
        isGameOver         = false
        inCombat           = false
        currentFightFloor  = 0
        pendingBossVictory = nil
        ticksUntilFight    = 3
        displayMonsterHp    = 0
        displayMonsterMaxHp = 0
        displayMonsterName  = ""
        log("A divine force pulls you back from death. HP fully restored to \(heroHp).")
    }

    func immediateSpawn() {
        guard !inCombat && !isGameOver && !isEndingPending else { return }
        spawnMonster()
    }

    #if DEBUG
    /// Respawns until this enemy turns up (-debugEnemy). The hero must already
    /// be on a floor where it lives. In this file because `spawnMonster` is private.
    /// `weak` leaves it on its last hit point (-debugWeak).
    func debugSpawn(_ id: String, weak: Bool = false) {
        // Forget who was waiting here, or they'd be the one to turn up every time.
        nextEnemyFloor = 0
        repeat { spawnMonster() } while currentEnemyType?.id != id
        if weak { monsterHp = 1; displayMonsterHp = 1 }
    }

    /// -debugEnemy keeper: straight to THE LAST FLOOR.
    func debugMeetKeeper(weak: Bool) {
        runMode          = .journey
        isEndingPending  = false
        currentFloor     = Journey.lastFloor
        deepestFloor     = max(deepestFloor, currentFloor)
        deepestFloorEver = max(deepestFloorEver, currentFloor)
        heroHp           = heroMaxHp
        isGameOver       = false
        pendingRestSite  = false
        nextEnemyFloor   = 0
        spawnMonster()
        if weak { monsterHp = 1; displayMonsterHp = 1 }
    }
    #endif

    func dismissZoneUnlock() { pendingZoneUnlock = nil }

    // MARK: - Equipment methods

    func equip(item: Equipment) {
        let key = item.slot.rawValue
        if let old = equippedItems[key] {
            stripBonuses(of: old)
            addToInventory(old)
        }
        inventory.removeAll { $0.id == item.id }
        equippedItems[key] = item
        applyBonuses(of: item)
        updateSetBonus()
        log("Equipped \(item.rarity.label) \(item.name) [\(item.statSummary)]")

        // Game Center — equipment achievements
        let gc = GameCenterManager.shared
        gc.reportAchievement(GCAchievement.firstEquip)
        if equippedItems.count == EquipmentSlot.allCases.count {
            gc.reportAchievement(GCAchievement.allSlots)
        }
    }

    func unequip(slot: EquipmentSlot) {
        let key = slot.rawValue
        guard let item = equippedItems[key] else { return }
        stripBonuses(of: item)
        equippedItems.removeValue(forKey: key)
        updateSetBonus()
        addToInventory(item)
        log("Unequipped \(item.name)")
    }

    func sellItem(_ item: Equipment) {
        inventory.removeAll { $0.id == item.id }
        gold += item.sellValue
        log("Sold \(item.name) for \(item.sellValue)g")
    }

    func sellEquipped(slot: EquipmentSlot) {
        let key = slot.rawValue
        guard let item = equippedItems[key] else { return }
        stripBonuses(of: item)
        equippedItems.removeValue(forKey: key)
        updateSetBonus()
        gold += item.sellValue
        log("Sold \(item.name) for \(item.sellValue)g")
    }

    func optimizeEquipment() {
        for slot in EquipmentSlot.allCases {
            let equippedScore = equippedItems[slot.rawValue].map { itemScore($0) } ?? -1
            guard let best = inventory.filter({ $0.slot == slot }).max(by: { itemScore($0) < itemScore($1) }),
                  itemScore(best) > equippedScore else { continue }
            equip(item: best)
        }
    }

    private func itemScore(_ item: Equipment) -> Int {
        item.atkBonus + item.defBonus + item.hpBonus + item.regenBonus * 5
    }

    // MARK: - Game Center

    /// Re-report every achievement and score the save already qualifies for.
    /// Game Center sign-in now waits until after the first-session tutorial,
    /// so anything earned before it (the tutorial's first equip, an early
    /// floor 10) was reported while signed out and dropped. Called once
    /// sign-in succeeds. Duplicate reports are ignored by Game Center, so this
    /// is safe to run on every sign-in.
    func syncGameCenter() {
        let gc = GameCenterManager.shared
        gc.submitScore(deepestFloorEver, to: GCLeaderboard.deepestFloor)
        if totalPrestiges > 0 {
            gc.submitScore(totalPrestiges, to: GCLeaderboard.prestigeCount)
            gc.submitScore(soulShards, to: GCLeaderboard.soulShards)
        }
        let floorMilestones: [(Int, String)] = [
            (10, GCAchievement.floor10), (25, GCAchievement.floor25),
            (50, GCAchievement.floor50), (100, GCAchievement.floor100)
        ]
        for (threshold, id) in floorMilestones where deepestFloorEver >= threshold {
            gc.reportAchievement(id)
        }
        let prestigeMilestones: [(Int, String)] = [
            (1, GCAchievement.firstPrestige), (5, GCAchievement.prestige5), (10, GCAchievement.prestige10)
        ]
        for (threshold, id) in prestigeMilestones where totalPrestiges >= threshold {
            gc.reportAchievement(id)
        }
        if deepestFloorEver >= DungeonGame.zones[1].minFloor { gc.reportAchievement(GCAchievement.firstZone) }
        if !equippedItems.isEmpty { gc.reportAchievement(GCAchievement.firstEquip) }
        if equippedItems.count == EquipmentSlot.allCases.count { gc.reportAchievement(GCAchievement.allSlots) }
    }

    private func checkGameCenterFloorMilestones(prevDeepest: Int) {
        let gc = GameCenterManager.shared
        gc.submitScore(deepestFloorEver, to: GCLeaderboard.deepestFloor)

        // Each milestone fires once — when deepestFloorEver crosses the threshold for the first time
        let milestones: [(Int, String)] = [
            (10,  GCAchievement.floor10),
            (25,  GCAchievement.floor25),
            (50,  GCAchievement.floor50),
            (100, GCAchievement.floor100)
        ]
        for (threshold, achievementID) in milestones
        where prevDeepest < threshold && deepestFloorEver >= threshold {
            gc.reportAchievement(achievementID)
        }
    }

    // MARK: - Floor Events

    private func checkForFloorEvent() {
        guard pendingFloorEvent == nil,
              pendingBlessing == nil,
              pendingBossVictory == nil,
              !DungeonGame.isBoss(floor: currentFloor),
              currentFloor > 1 else { return }
        // No random events during the first-session tutorial: a brand-new
        // player is already learning greed, the pot, and the first camp.
        guard TutorialStep.current == .done else { return }
        guard Double.random(in: 0...1) < 0.18 else { return }
        // Reroll up to 10 times to find an event the player can afford.
        for _ in 0..<10 {
            let template = FloorEventTemplate.random()
            guard gold >= goldCost(of: template) else { continue }
            if template.category == .blessing {
                // Free buffs apply instantly with a brief, non-blocking banner so
                // they don't interrupt the tapping flow. Only real decisions
                // (shrine / curse / mystery) pause the fight with a modal.
                applyPrimaryEffect(template)
                pendingBlessing = template
            } else {
                pendingFloorEvent = FloorEvent(template: template)
            }
            return
        }
        // All candidates were unaffordable — skip the event this floor.
    }

    func resolveFloorEvent(primary: Bool) {
        guard let event = pendingFloorEvent else { return }
        pendingFloorEvent = nil
        let t = event.template

        if primary {
            let cost = goldCost(of: t)   // grows with depth
            if cost > 0 && gold < cost {
                // Can't afford — curses auto-apply, shrines/mystery just pass
                if t.category == .curse {
                    applySecondaryEffect(t)
                }
                log("Not enough gold (\(cost)g required).")
                return
            }
            gold -= cost
            applyPrimaryEffect(t)
        } else {
            applySecondaryEffect(t)
        }
    }

    private func applyPrimaryEffect(_ t: FloorEventTemplate) {
        switch t {
        case .ancientShrine:
            if usableItems.count < DungeonGame.usableItemLimit {
                usableItems.append(UsableItem(id: UUID(), name: "Holy Vial", icon: "⛩️", kind: .fullHeal))
                log("⛩️ The shrine imbues a vial. Holy Vial added to your bag.")
            } else {
                heroHp = heroMaxHp
                log("⛩️ Your bag is full — the shrine restores your HP to full instead.")
            }
        case .goldCache:
            gold += 50
            log("💰 You find 50 gold hidden in the rubble!")
        case .atkBlessing:
            applyAndRecord(ActiveEffect(id: UUID(), name: "War God's Mark", icon: "⚔️",
                                        isBlessing: true, atkMod: 2, defMod: 0, maxHpMod: 0, regenMod: 0))
            log("⚔️ War God's Mark: +2 ATK for this run!")
        case .defBlessing:
            applyAndRecord(ActiveEffect(id: UUID(), name: "Iron Will", icon: "🛡️",
                                        isBlessing: true, atkMod: 0, defMod: 2, maxHpMod: 0, regenMod: 0))
            log("🛡️ Iron Will: +2 DEF for this run!")
        case .regenBlessing:
            applyAndRecord(ActiveEffect(id: UUID(), name: "Life Spring", icon: "💉",
                                        isBlessing: true, atkMod: 0, defMod: 0, maxHpMod: 0, regenMod: 1))
            log("💉 Life Spring: +1 Regen for this run!")
        case .reviveBlessing:
            if usableItems.count < DungeonGame.usableItemLimit {
                usableItems.append(UsableItem(id: UUID(), name: "Phoenix Charm", icon: "🔮", kind: .revive))
                log("🔮 Phoenix Charm added. It will revive you once if you fall.")
            } else {
                log("🔮 Your bag is full — the phoenix flame fades.")
            }
        case .bloodPactAltar:
            applyAndRecord(ActiveEffect(id: UUID(), name: "Blood Pact", icon: "🩸",
                                        isBlessing: true, atkMod: shrineReward(5), defMod: 0, maxHpMod: 0, regenMod: 0))
            log("🩸 Blood Pact sealed. +\(shrineReward(5)) ATK for this run!")
        case .ironForge:
            applyAndRecord(ActiveEffect(id: UUID(), name: "Iron Forge", icon: "⚒️",
                                        isBlessing: true, atkMod: 0, defMod: shrineReward(5), maxHpMod: 0, regenMod: 0))
            log("⚒️ Iron Forge tempered. +\(shrineReward(5)) DEF for this run!")
        case .lifeVessel:
            applyAndRecord(ActiveEffect(id: UUID(), name: "Life Vessel", icon: "💎",
                                        isBlessing: true, atkMod: 0, defMod: 0, maxHpMod: shrineReward(40), regenMod: 0))
            log("💎 Life Vessel: +\(shrineReward(40)) Max HP for this run!")
        case .cursedSigil:
            if Bool.random() {
                applyAndRecord(ActiveEffect(id: UUID(), name: "Rune Surge", icon: "💀",
                                            isBlessing: true, atkMod: 3, defMod: 0, maxHpMod: 0, regenMod: 0))
                log("💀 The runes surge with power! +3 ATK for this run!")
            } else {
                applyAndRecord(ActiveEffect(id: UUID(), name: "Cursed Sigil", icon: "💀",
                                            isBlessing: false, atkMod: -3, defMod: 0, maxHpMod: 0, regenMod: 0))
                log("💀 The sigil brands you. -3 ATK for this run!")
            }
        case .witherTouch:
            if Bool.random() {
                applyAndRecord(ActiveEffect(id: UUID(), name: "Vitality Surge", icon: "👻",
                                            isBlessing: true, atkMod: 0, defMod: 0, maxHpMod: 15, regenMod: 0))
                log("👻 The spectral hand grants strength! +15 Max HP!")
            } else {
                applyAndRecord(ActiveEffect(id: UUID(), name: "Withered", icon: "👻",
                                            isBlessing: false, atkMod: 0, defMod: 0, maxHpMod: -15, regenMod: 0))
                log("👻 Wither Touch drains your vitality. -15 Max HP!")
            }
        case .voidFog:
            let quarter = max(1, heroHp / 4)
            if Bool.random() {
                heroHp = min(heroMaxHp, heroHp + quarter)
                log("🌫️ The fog surges with life! +\(quarter) HP!")
            } else {
                heroHp = max(1, heroHp - quarter)
                log("🌫️ The void fog saps \(quarter) HP from you!")
            }
        case .bloodRush:
            applyAndRecord(ActiveEffect(name: "Blood Rush", icon: "❤️‍🔥",
                                        isBlessing: true, onKillHealPercent: 0.08))
            log("❤️‍🔥 Blood Rush: each kill restores 8% max HP!")
        case .thornMantle:
            applyAndRecord(ActiveEffect(name: "Thorn Mantle", icon: "🌿",
                                        isBlessing: true, thornsDamagePercent: 0.20))
            log("🌿 Thorn Mantle: attackers take 20% of damage dealt back!")
        case .warSurge:
            applyAndRecord(ActiveEffect(name: "War Surge", icon: "💥",
                                        isBlessing: true, splashDamagePercent: 0.40))
            log("💥 War Surge: each strike splashes 40% damage to a nearby enemy!")
        case .strangeAltar:
            applyMysteryOutcome()
        case .sealedChest:
            // Reached only after the rewarded ad paid out (or free for Remove
            // Ads); FloorEventCardView makes sure of that. Greed counts as
            // luck here too, like every other drop.
            log("🗝️ The lock gives way...")
            receiveDrop(EquipmentDrop.sealedChest(floor: currentFloor, luck: greedMultiplier), fromChest: true)
        }
    }

    private func applySecondaryEffect(_ t: FloorEventTemplate) {
        switch t {
        case .ancientShrine, .goldCache, .atkBlessing, .defBlessing, .regenBlessing,
             .reviveBlessing, .bloodRush, .thornMantle:
            log("You pass by without stopping.")
        case .bloodPactAltar, .ironForge, .lifeVessel, .warSurge:
            log("You leave the altar untouched.")
        case .strangeAltar:
            log("You leave the strange altar behind.")
        case .cursedSigil, .witherTouch, .voidFog:
            log("You flee. Nothing happens.")
        case .sealedChest:
            log("You leave the chest sealed.")
        }
    }

    private func applyMysteryOutcome() {
        let lucky = Double.random(in: 0...1) < 0.60
        if lucky {
            let roll = Int.random(in: 0...2)
            switch roll {
            case 0:
                applyAndRecord(ActiveEffect(id: UUID(), name: "Strange Gift", icon: "✨",
                                            isBlessing: true, atkMod: shrineReward(3), defMod: 0, maxHpMod: 0, regenMod: 0))
                log("❓ The altar blesses you! +\(shrineReward(3)) ATK!")
            case 1:
                applyAndRecord(ActiveEffect(id: UUID(), name: "Strange Gift", icon: "✨",
                                            isBlessing: true, atkMod: 0, defMod: shrineReward(3), maxHpMod: 0, regenMod: 0))
                log("❓ The altar blesses you! +\(shrineReward(3)) DEF!")
            default:
                heroHp = heroMaxHp
                log("❓ The altar pulses with warmth. HP restored!")
            }
        } else {
            let roll = Int.random(in: 0...1)
            if roll == 0 {
                applyAndRecord(ActiveEffect(id: UUID(), name: "Strange Curse", icon: "💀",
                                            isBlessing: false, atkMod: shrineReward(-2), defMod: 0, maxHpMod: 0, regenMod: 0))
                log("❓ The altar curses you! \(shrineReward(-2)) ATK!")
            } else {
                let damage = max(1, heroHp / 4)
                heroHp = max(1, heroHp - damage)
                log("❓ The altar drains you! -\(damage) HP!")
            }
        }
    }

    private func applyAndRecord(_ effect: ActiveEffect) {
        heroAtk   += effect.atkMod
        heroDef   += effect.defMod
        heroMaxHp += effect.maxHpMod
        heroRegen += effect.regenMod
        if effect.maxHpMod > 0 { heroHp = min(heroMaxHp, heroHp + effect.maxHpMod) }
        heroHp = min(heroHp, heroMaxHp)
        activeEffects.append(effect)
    }

    func stripActiveEffects() {
        for effect in activeEffects {
            heroAtk   = max(1, heroAtk   - effect.atkMod)
            heroDef   = max(0, heroDef   - effect.defMod)
            heroMaxHp = max(1, heroMaxHp - effect.maxHpMod)
            heroRegen = max(0, heroRegen - effect.regenMod)
        }
        heroHp = min(heroHp, heroMaxHp)
        activeEffects = []
    }

    func dismissDrop() {
        pendingDrop = nil
        pendingDropIsFromChest = false
    }

    /// Logs the monster on screen in the bestiary and drops it in the bottle.
    /// Bosses also count toward their zone's boss entry. Live and offline
    /// kills both come through here.
    private func recordKill(isBoss: Bool) {
        guard let enemy = currentEnemyType else { return }
        bottle(enemy.id, isBoss: isBoss, floor: currentFloor)
        codex.recordKill(enemyID: enemy.id, bossOfZone: isBoss ? currentZone.id : nil)
    }

    /// An enemy killed in a horde. It counts exactly like any other: the codex, the
    /// bottle and today's quests.
    func recordHordeKill(_ enemyID: String, isBoss: Bool) {
        bottle(enemyID, isBoss: isBoss, floor: currentFloor)
        codex.recordKill(enemyID: enemyID, bossOfZone: isBoss ? currentZone.id : nil)
        updateQuestProgress(type: .killAny, value: 1)
        if isBoss { updateQuestProgress(type: .killBoss, value: 1) }
    }

    func recordBestHorde(_ waves: Int) { codex.recordHorde(waves: waves, zone: currentZone.id) }

    /// One enemy into the bottle. If that fills it, off it goes to the cellar.
    func bottle(_ enemyID: String, isBoss: Bool, floor: Int) {
        guard let sealed = slainBottle.add(enemyID, isBoss: isBoss, floor: floor) else { return }
        // Said nowhere on purpose: players can't see the cellar anymore
        // (hidden since 2.1.0), so a "bottle full" line would only confuse them.
        cellar.store(sealed)
    }

    func dismissBlessing() { pendingBlessing = nil }
    func dismissBossVictory() { pendingBossVictory = nil }

    func useItem(_ item: UsableItem) {
        guard !isGameOver, item.kind == .fullHeal, let idx = usableItems.firstIndex(of: item) else { return }
        guard heroHp < heroMaxHp else { return }
        usableItems.remove(at: idx)
        let healed = heroMaxHp - heroHp
        heroHp = heroMaxHp
        onHeroHeal?(healed)
        log("⛩️ You drink the Holy Vial. HP fully restored (+\(healed)).")
    }

    /// First-run tutorial: hand out one guaranteed Rare weapon early, so a new
    /// player sees loot (and the gear system) in minute one, and *feels* it.
    /// It used to be a random boss-tier piece, so two times in three it was
    /// an Uncommon ring or armor you'd barely notice. A Rare weapon roughly
    /// doubles the starting ATK: every enemy after it visibly melts faster.
    func grantTutorialDrop() {
        receiveDrop(EquipmentDrop.tutorialWeapon(floor: currentFloor))
        log("🎁 Something glints in the rubble...")
    }

    /// Not private only so DEBUG launch shortcuts can hand out drops.
    func receiveDrop(_ item: Equipment, fromChest: Bool = false) {
        codex.recordGear(item)   // found counts, even if it's auto-sold below
        let autoSellLevel = shardUpgradeLevel("autosell")
        if autoSellLevel > 0,
           let itemIdx      = ItemRarity.allCases.firstIndex(of: item.rarity),
           itemIdx <= autoSellLevel - 1 {
            gold += item.sellValue
            log("🪙 Auto-sold \(item.rarity.label) \(item.name) for \(item.sellValue)g")
            return
        }

        let autoEquip = defaults.object(forKey: "com.oneMoreFloor.autoEquipEnabled") as? Bool ?? true
        let equipped  = equippedItems[item.slot.rawValue]
        // Always fill an empty slot; with auto-equip on, also swap in a drop that
        // scores higher than what's worn. equip() moves the old piece to the
        // inventory and reapplies stat + set bonuses for us.
        if equipped == nil || (autoEquip && itemScore(item) > itemScore(equipped!)) {
            equip(item: item)
        } else {
            addToInventory(item)
            log("⚔ Found \(item.rarity.label) \(item.name)! [\(item.statSummary)] — Check ITEMS tab.")
        }
        Analytics.itemDropped(rarity: item.rarity.rawValue, slot: item.slot.rawValue)
        // Don't cover the chest's banner with an ordinary drop.
        guard fromChest || !pendingDropIsFromChest else { return }
        pendingDrop = item
        pendingDropIsFromChest = fromChest
    }

    private func addToInventory(_ item: Equipment) {
        if inventory.count >= EquipmentDrop.inventoryLimit { inventory.removeFirst() }
        inventory.append(item)
    }

    private func applyBonuses(of item: Equipment) {
        heroAtk   += item.atkBonus
        heroDef   += item.defBonus
        heroMaxHp += item.hpBonus
        heroHp     = min(heroHp + item.hpBonus, heroMaxHp)
        heroRegen += item.regenBonus
    }

    private func stripBonuses(of item: Equipment) {
        heroAtk   = max(1, heroAtk   - item.atkBonus)
        heroDef   = max(0, heroDef   - item.defBonus)
        heroMaxHp = max(1, heroMaxHp - item.hpBonus)
        heroHp    = min(heroHp, heroMaxHp)
        heroRegen = max(0, heroRegen - item.regenBonus)
    }

    // MARK: - Set Bonus

    private func setBonusStats(_ rarity: ItemRarity) -> (atk: Int, def: Int, hp: Int, regen: Int) {
        switch rarity {
        case .common:    return (1, 1,  0, 0)
        case .uncommon:  return (2, 2, 15, 0)
        case .rare:      return (4, 3, 30, 1)
        case .epic:      return (7, 6, 60, 1)
        case .legendary: return (12, 10, 100, 2)
        }
    }

    private func applySetBonusStats(_ rarity: ItemRarity) {
        let s = setBonusStats(rarity)
        heroAtk += s.atk; heroDef += s.def
        heroMaxHp += s.hp; heroHp = min(heroHp + s.hp, heroMaxHp)
        heroRegen += s.regen
    }

    private func stripSetBonusStats(_ rarity: ItemRarity) {
        let s = setBonusStats(rarity)
        heroAtk   = max(1, heroAtk   - s.atk)
        heroDef   = max(0, heroDef   - s.def)
        heroMaxHp = max(1, heroMaxHp - s.hp)
        heroHp    = min(heroHp, heroMaxHp)
        heroRegen = max(0, heroRegen - s.regen)
    }

    private func updateSetBonus() {
        let newBonus = equippedSetBonusRarity
        guard newBonus != appliedSetBonus else { return }
        if let old = appliedSetBonus { stripSetBonusStats(old) }
        if let new = newBonus {
            applySetBonusStats(new)
            log("✦ \(new.label) Set Bonus! \(setBonusSummary(new))")
        } else if appliedSetBonus != nil {
            log("Set bonus lost.")
        }
        appliedSetBonus = newBonus
    }

    func setBonusSummary(_ rarity: ItemRarity) -> String {
        let s = setBonusStats(rarity)
        var parts: [String] = []
        if s.atk  > 0 { parts.append("+\(s.atk) ATK") }
        if s.def  > 0 { parts.append("+\(s.def) DEF") }
        if s.hp   > 0 { parts.append("+\(s.hp) HP") }
        if s.regen > 0 { parts.append("+\(s.regen) Regen") }
        return parts.joined(separator: "  ")
    }

    // MARK: - Daily Quests

    // Three dailies a day — one easy, one medium, one stretch — instead of
    // twelve. Twelve read as a chore list (and with "Reach floor 100" in the
    // mix, the Daily Champion bonus was close to impossible). Three achievable
    // goals is a nudge, not grind (engagement chart: "artificial grind" row).
    // Goals that took many hours (350 kills, 12 bosses, 2,000 gold, floor 40+)
    // are gone; they suit achievements, not dailies.

    private static let easyQuests: [DailyQuest] = [
        DailyQuest(id: "kill_15",   title: "Skirmisher",      description: "Slay 15 enemies",  type: .killAny,     goalCount: 15,  rewardGold: 35),
        DailyQuest(id: "kill_30",   title: "Monster Slayer",  description: "Slay 30 enemies",  type: .killAny,     goalCount: 30,  rewardGold: 55),
        DailyQuest(id: "gold_100",  title: "Coin Collector",  description: "Earn 100 gold",    type: .earnGold,    goalCount: 100, rewardGold: 35),
        DailyQuest(id: "floors_10", title: "Floor Crawler",   description: "Clear 10 floors",  type: .clearFloors, goalCount: 10,  rewardGold: 35),
        DailyQuest(id: "reach_5",   title: "Adventurer",      description: "Reach floor 5",    type: .reachFloor,  goalCount: 5,   rewardGold: 30),
        DailyQuest(id: "boss_1",    title: "First Blood",     description: "Defeat a boss",    type: .killBoss,    goalCount: 1,   rewardGold: 50),
    ]
    private static let mediumQuests: [DailyQuest] = [
        DailyQuest(id: "kill_50",   title: "Fighter",         description: "Slay 50 enemies",  type: .killAny,     goalCount: 50,  rewardGold: 75),
        DailyQuest(id: "kill_75",   title: "Relentless",      description: "Slay 75 enemies",  type: .killAny,     goalCount: 75,  rewardGold: 100),
        DailyQuest(id: "gold_300",  title: "Gold Seeker",     description: "Earn 300 gold",    type: .earnGold,    goalCount: 300, rewardGold: 70),
        DailyQuest(id: "gold_500",  title: "Wealth Seeker",   description: "Earn 500 gold",    type: .earnGold,    goalCount: 500, rewardGold: 110),
        DailyQuest(id: "floors_20", title: "Dungeon Diver",   description: "Clear 20 floors",  type: .clearFloors, goalCount: 20,  rewardGold: 60),
        DailyQuest(id: "boss_2",    title: "Boss Hunter",     description: "Defeat 2 bosses",  type: .killBoss,    goalCount: 2,   rewardGold: 80),
        DailyQuest(id: "reach_15",  title: "First Steps",     description: "Reach floor 15",   type: .reachFloor,  goalCount: 15,  rewardGold: 55),
    ]
    private static let stretchQuests: [DailyQuest] = [
        DailyQuest(id: "kill_125",  title: "Unstoppable",     description: "Slay 125 enemies", type: .killAny,     goalCount: 125, rewardGold: 155),
        DailyQuest(id: "kill_200",  title: "Berserker",       description: "Slay 200 enemies", type: .killAny,     goalCount: 200, rewardGold: 220),
        DailyQuest(id: "gold_700",  title: "Fortune Hunter",  description: "Earn 700 gold",    type: .earnGold,    goalCount: 700, rewardGold: 140),
        DailyQuest(id: "floors_35", title: "Dungeon Runner",  description: "Clear 35 floors",  type: .clearFloors, goalCount: 35,  rewardGold: 90),
        DailyQuest(id: "boss_5",    title: "Boss Crusher",    description: "Defeat 5 bosses",  type: .killBoss,    goalCount: 5,   rewardGold: 160),
        DailyQuest(id: "reach_25",  title: "Dungeon Walker",  description: "Reach floor 25",   type: .reachFloor,  goalCount: 25,  rewardGold: 75),
    ]

    /// Every quest a day can draw from, easiest tier first.
    static var questTiers: [[DailyQuest]] { [easyQuests, mediumQuests, stretchQuests] }

    static func todayDateKey() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }

    private static func questSeed(for dayKey: String) -> Int {
        let parts = dayKey.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return 20260526 }
        return parts[0] * 10000 + parts[1] * 100 + parts[2]
    }

    /// Today's three dailies: one from each tier, chosen deterministically from
    /// the date (same three all day, even across relaunches, so saved progress
    /// lines up by id). Each pick avoids a quest type already chosen, so a day
    /// is never "kill 15 / kill 50 / kill 200".
    static func selectQuestsForDay(_ dayKey: String) -> [DailyQuest] {
        var seed = questSeed(for: dayKey)
        var picked: [DailyQuest] = []
        for tier in questTiers {
            seed = seed &* 1664525 &+ 1013904223
            let start = ((seed % tier.count) + tier.count) % tier.count
            // Walk the tier from the seeded start to the first unused type.
            let choice = (0..<tier.count)
                .map { tier[(start + $0) % tier.count] }
                .first { q in !picked.contains { $0.type == q.type } } ?? tier[start]
            picked.append(choice)
        }
        return picked
    }

    private func checkAndRefreshDailyQuests() {
        let today = DungeonGame.todayDateKey()
        guard today != dailyQuestDateString else { return }
        dailyQuestDateString = today
        var fresh = DungeonGame.selectQuestsForDay(today)
        // Seed reachFloor quests with current floor so mid-run refreshes feel fair
        for i in fresh.indices where fresh[i].type == .reachFloor {
            fresh[i].progress = currentFloor
        }
        dailyQuests = fresh
        dailyCompletionBonusClaimed = false
    }

    func updateQuestProgress(type: DailyQuestType, value: Int) {
        for i in dailyQuests.indices {
            guard dailyQuests[i].type == type, !dailyQuests[i].claimed else { continue }
            switch type {
            case .reachFloor:
                dailyQuests[i].progress = max(dailyQuests[i].progress, value)
            default:
                dailyQuests[i].progress = min(dailyQuests[i].progress + value, dailyQuests[i].goalCount)
            }
        }
    }

    func claimDailyQuest(id: String) {
        guard let i = dailyQuests.firstIndex(where: { $0.id == id }),
              dailyQuests[i].isComplete, !dailyQuests[i].claimed else { return }
        dailyQuests[i].claimed = true
        gold += dailyQuests[i].rewardGold
        Analytics.questClaimed(title: dailyQuests[i].title, rewardGold: dailyQuests[i].rewardGold)
        log("Quest: \(dailyQuests[i].title) — +\(dailyQuests[i].rewardGold)g!")
    }

    static let dailyCompletionBonusShards = 20

    func claimDailyCompletionBonus() {
        guard allQuestsClaimed, !dailyCompletionBonusClaimed else { return }
        dailyCompletionBonusClaimed = true
        soulShards += Self.dailyCompletionBonusShards
        log("Daily complete! +\(Self.dailyCompletionBonusShards) ◈")
    }

    // MARK: - Daily Supply Crate
    //
    // One free crate of gold per calendar day, claimed on the Quests tab. It's
    // the "come back tomorrow" hook, built to stay on the healthy side of the
    // engagement chart: there's no streak to lose, no countdown pressure, and
    // missing a day costs nothing. Tomorrow's crate is simply there tomorrow.
    //
    // The claimed day lives under its own UserDefaults key (like the codex),
    // so starting a New Hero can't hand out a second crate on the same day.
    //
    // Once opened, the crate can be doubled once that day by watching an
    // opt-in rewarded ad (Quests tab). Skipping it loses nothing.

    static let supplyCrateDayKey = "com.oneMoreFloor.supplyCrateDay"
    /// The gold today's crate held, so the ad doubles exactly what was opened
    /// even if the deepest floor (and so the crate's size) grows later that day.
    static let supplyCrateGoldKey = "com.oneMoreFloor.supplyCrateGold"
    /// The day the crate was last doubled with an ad: once per day.
    static let supplyCrateDoubledDayKey = "com.oneMoreFloor.supplyCrateDoubledDay"
    static let firstUpgradeLoggedKey = "com.oneMoreFloor.firstUpgradeLogged"

    /// Gold in today's crate. Grows with the deepest floor ever reached, so it
    /// stays worth opening as upgrade prices climb. A brand-new player's first
    /// crate (30g) buys their first few upgrades outright.
    static func supplyCrateGold(deepestFloorEver: Int) -> Int {
        25 + 5 * max(1, deepestFloorEver)
    }

    /// How deep the crate thinks the player has been. A hero who started from
    /// nothing gets a crate sized for their own climb: one sized for floor 190
    /// would hand them most of their early upgrades on day one.
    var supplyCrateFloor: Int { usesCarriedPower ? deepestFloorEver : deepestFloor }

    /// True when the crate hasn't been claimed on `today` (a yyyy-MM-dd key).
    static func canClaimSupplyCrate(lastClaimedDay: String?, today: String) -> Bool {
        lastClaimedDay != today
    }

    var canClaimSupplyCrate: Bool {
        // Read live (not cached) so midnight rolls over without a relaunch.
        // supplyCrateRevision makes SwiftUI re-check right after a claim.
        _ = supplyCrateRevision
        return DungeonGame.canClaimSupplyCrate(
            lastClaimedDay: defaults.string(forKey: DungeonGame.supplyCrateDayKey),
            today: DungeonGame.todayDateKey())
    }

    /// Bumped on claim so observing views refresh (UserDefaults isn't observed).
    private var supplyCrateRevision = 0

    /// Open today's crate: its gold goes straight to banked (spendable) gold.
    /// Returns the amount, or nil if it was already claimed today.
    @discardableResult
    func claimSupplyCrate() -> Int? {
        guard canClaimSupplyCrate else { return nil }
        let amount = DungeonGame.supplyCrateGold(deepestFloorEver: supplyCrateFloor)
        defaults.set(DungeonGame.todayDateKey(), forKey: DungeonGame.supplyCrateDayKey)
        defaults.set(amount, forKey: DungeonGame.supplyCrateGoldKey)
        supplyCrateRevision += 1
        gold += amount
        Analytics.supplyCrateClaimed(gold: amount, deepestEver: deepestFloorEver)
        log("📦 Supply crate opened: +\(amount)g")
        return amount
    }

    // MARK: Doubling the crate (rewarded ad)

    /// True when today's crate is open and hasn't been doubled yet today.
    /// Pure (days passed in) so the once-a-day rule can be unit tested.
    static func canDoubleSupplyCrate(claimedDay: String?, doubledDay: String?, today: String) -> Bool {
        claimedDay == today && doubledDay != today
    }

    var canDoubleSupplyCrate: Bool {
        _ = supplyCrateRevision   // re-check right after a claim or a double
        return DungeonGame.canDoubleSupplyCrate(
            claimedDay: defaults.string(forKey: DungeonGame.supplyCrateDayKey),
            doubledDay: defaults.string(forKey: DungeonGame.supplyCrateDoubledDayKey),
            today: DungeonGame.todayDateKey())
    }

    /// What doubling would add: the gold today's crate held. A crate opened
    /// before this key existed has none stored (0), so fall back to today's size.
    var supplyCrateBonusGold: Int {
        let stored = defaults.integer(forKey: DungeonGame.supplyCrateGoldKey)
        return stored > 0 ? stored : DungeonGame.supplyCrateGold(deepestFloorEver: supplyCrateFloor)
    }

    /// The player watched the ad: add today's crate gold again, once.
    /// Returns the extra gold, or nil if it isn't allowed right now.
    @discardableResult
    func doubleSupplyCrate() -> Int? {
        guard canDoubleSupplyCrate else { return nil }
        let bonus = supplyCrateBonusGold
        defaults.set(DungeonGame.todayDateKey(), forKey: DungeonGame.supplyCrateDoubledDayKey)
        supplyCrateRevision += 1
        gold += bonus
        log("📦 Supply crate doubled: +\(bonus)g")
        return bonus
    }

    // MARK: - Persistence

    private struct SaveData: Codable {
        var characterID: String
        var heroHp, heroMaxHp, heroAtk, heroDef, heroRegen: Int
        var gold, currentFloor, deepestFloor, deepestFloorEver, soulShards: Int
        var isGameOver: Bool
        var monsterHp, monsterMaxHp, monsterAtk: Int
        var monsterName: String
        var inCombat: Bool
        var ticksUntilFight: Int
        var upgradeLevels: [Int]
        var prestigeUpgradeLevels: [Int]
        var currentEnemyID: String?
        var equippedItems: [String: Equipment]?
        var inventory: [Equipment]?
        var savedAt: Date
        // v3 additions (optional for backwards compatibility)
        var appliedSetBonus: ItemRarity?
        var dailyQuestDateString: String?
        var dailyQuestProgress: [String: Int]?
        var dailyQuestClaimed: [String: Bool]?
        // v4 additions (optional for backwards compatibility)
        var activeEffects: [ActiveEffect]?
        var pendingFloorEvent: FloorEvent?
        // v5 additions (optional for backwards compatibility)
        var dailyCompletionBonusClaimed: Bool?
        // v6 additions (optional for backwards compatibility)
        var usableItems: [UsableItem]?
        // v7 additions (optional for backwards compatibility)
        var retiredCharacterIDs: [String]?
        // v8 additions (optional for backwards compatibility)
        var totalPrestiges: Int?
        // v9 additions (optional for backwards compatibility)
        var greedMultiplier: Double?
        var atRiskGold: Int?
        // v10 additions (optional for backwards compatibility): mid-decision
        // state, so quitting can't skip a rest-site choice. (Saves from before
        // hordes also have isRaidActive here. It's ignored: a raid left open by
        // the update simply never happened, and costs nothing.)
        var pendingRestSite: Bool?
        // v11: who killed the hero, so a relaunch on the game-over screen
        // still records "slain by X" in the Hall of the Fallen.
        var lastSlayer: String?
        // v12: the bottle of slain enemies.
        var slainBottle: SlainBottle?
        // v13: who's waiting one floor down (the unfolded Duo shows them).
        var nextEnemyID: String?
        var nextEnemyFloor: Int?
        // v14: hordes. The drums, the waiting card, and a fight in progress.
        var hordeDrums: Int?
        var isHordeWaiting: Bool?
        var isHordeDue: Bool?
        var floorsSinceHorde: Int?
        var horde: HordeProgress?
        // v15: journeys. A save without these is from before they existed.
        var runMode: RunMode?
        var isEndingPending: Bool?
        var usesCarriedPower: Bool?
        var vault: Vault?
        var runFalls: Int?
        // v16: this camp's pot was already doubled. Missing in older saves,
        // which reads as "not yet".
        var isCampPotDoubled: Bool?
    }

    private static let saveKey = "dungeonSave_v2"

    static func savedCharacterID(in defaults: UserDefaults = .standard) -> String? {
        struct Mini: Codable { var characterID: String }
        guard let data = defaults.data(forKey: saveKey),
              let mini = try? JSONDecoder().decode(Mini.self, from: data)
        else { return nil }
        return mini.characterID
    }

    static func clearSave(in defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: saveKey)
    }

    func save() {
        codex.save(to: defaults)
        cellar.save(to: defaults)
        journeyRecord.save(to: defaults)
        let data = SaveData(
            characterID: characterID,
            heroHp: heroHp, heroMaxHp: heroMaxHp, heroAtk: heroAtk,
            heroDef: heroDef, heroRegen: heroRegen,
            gold: gold, currentFloor: currentFloor, deepestFloor: deepestFloor,
            deepestFloorEver: deepestFloorEver, soulShards: soulShards,
            isGameOver: isGameOver,
            monsterHp: monsterHp, monsterMaxHp: monsterMaxHp, monsterAtk: monsterAtk,
            monsterName: monsterName, inCombat: inCombat,
            ticksUntilFight: ticksUntilFight,
            upgradeLevels: upgrades.map { $0.level },
            prestigeUpgradeLevels: prestigeUpgrades.map { $0.level },
            currentEnemyID: currentEnemyType?.id,
            equippedItems: equippedItems,
            inventory: inventory,
            savedAt: Date(),
            appliedSetBonus: appliedSetBonus,
            dailyQuestDateString: dailyQuestDateString,
            dailyQuestProgress: Dictionary(uniqueKeysWithValues: dailyQuests.map { ($0.id, $0.progress) }),
            dailyQuestClaimed:  Dictionary(uniqueKeysWithValues: dailyQuests.map { ($0.id, $0.claimed) }),
            activeEffects: activeEffects,
            pendingFloorEvent: pendingFloorEvent,
            dailyCompletionBonusClaimed: dailyCompletionBonusClaimed,
            usableItems: usableItems,
            retiredCharacterIDs: retiredCharacterIDs,
            totalPrestiges: totalPrestiges,
            greedMultiplier: greedMultiplier,
            atRiskGold: atRiskGold,
            pendingRestSite: pendingRestSite,
            lastSlayer: lastSlayer,
            slainBottle: slainBottle,
            nextEnemyID: nextEnemyType?.id,
            nextEnemyFloor: nextEnemyFloor,
            hordeDrums: hordeDrums,
            isHordeWaiting: isHordeWaiting,
            isHordeDue: isHordeDue,
            floorsSinceHorde: floorsSinceHorde,
            horde: horde,
            runMode: runMode,
            isEndingPending: isEndingPending,
            usesCarriedPower: usesCarriedPower,
            vault: vault,
            runFalls: runFalls,
            isCampPotDoubled: isCampPotDoubled
        )
        if let encoded = try? JSONEncoder().encode(data) {
            defaults.set(encoded, forKey: Self.saveKey)
        }
    }

    @discardableResult
    private func load() -> Date? {
        guard let encoded = defaults.data(forKey: Self.saveKey),
              let data    = try? JSONDecoder().decode(SaveData.self, from: encoded)
        else { return nil }

        characterID      = data.characterID
        heroHp           = data.heroHp
        heroMaxHp        = data.heroMaxHp
        heroAtk          = data.heroAtk
        heroDef          = data.heroDef
        heroRegen        = data.heroRegen
        gold             = data.gold
        currentFloor     = data.currentFloor
        deepestFloor     = data.deepestFloor
        deepestFloorEver = data.deepestFloorEver
        soulShards       = data.soulShards
        isGameOver       = data.isGameOver
        monsterHp        = data.monsterHp
        monsterMaxHp     = data.monsterMaxHp
        monsterAtk       = data.monsterAtk
        monsterName      = data.monsterName
        inCombat         = data.inCombat
        ticksUntilFight  = data.ticksUntilFight

        for (i, level) in data.upgradeLevels.enumerated() where i < upgrades.count {
            upgrades[i].level = level
        }
        for (i, level) in data.prestigeUpgradeLevels.enumerated() where i < prestigeUpgrades.count {
            prestigeUpgrades[i].level = level
        }
        if let id = data.currentEnemyID {
            currentEnemyType = EnemyType.all.first { $0.id == id }
        }
        equippedItems = data.equippedItems ?? [:]
        inventory     = data.inventory     ?? []
        usableItems   = data.usableItems   ?? []

        appliedSetBonus = data.appliedSetBonus

        // Restore daily quests
        let savedDay = data.dailyQuestDateString ?? ""
        let progress = data.dailyQuestProgress   ?? [:]
        let claimed  = data.dailyQuestClaimed     ?? [:]
        let dayKey   = savedDay.isEmpty ? DungeonGame.todayDateKey() : savedDay
        var quests   = DungeonGame.selectQuestsForDay(dayKey)
        for i in quests.indices {
            quests[i].progress = progress[quests[i].id] ?? 0
            quests[i].claimed  = claimed[quests[i].id]  ?? false
        }
        dailyQuests                  = quests
        dailyQuestDateString         = dayKey
        dailyCompletionBonusClaimed  = data.dailyCompletionBonusClaimed ?? false
        checkAndRefreshDailyQuests()

        activeEffects        = data.activeEffects        ?? []
        pendingFloorEvent    = data.pendingFloorEvent
        retiredCharacterIDs  = data.retiredCharacterIDs  ?? []
        totalPrestiges       = data.totalPrestiges       ?? 0
        greedMultiplier      = data.greedMultiplier      ?? 1.0
        atRiskGold           = data.atRiskGold           ?? 0
        pendingRestSite      = data.pendingRestSite      ?? false
        isCampPotDoubled     = data.isCampPotDoubled     ?? false
        hordeDrums           = data.hordeDrums
        isHordeWaiting       = data.isHordeWaiting       ?? false
        isHordeDue           = data.isHordeDue           ?? false
        floorsSinceHorde     = data.floorsSinceHorde     ?? 0
        horde                = data.horde
        lastSlayer           = data.lastSlayer
        slainBottle          = data.slainBottle          ?? SlainBottle()

        isEndingPending      = data.isEndingPending      ?? false
        vault                = data.vault                ?? Vault()
        runFalls             = data.runFalls             ?? 0
        // A run from before journeys started with everything its player owned,
        // and it keeps it to the end. Only the next hero starts from nothing.
        usesCarriedPower     = data.usesCarriedPower     ?? true
        if let mode = data.runMode { runMode = mode } else { adoptPreJourneyRun() }

        // Who's waiting. (After the mode: it decides who lives where.)
        // An enemy an update has since moved to another level doesn't count, and
        // a save from before v13 has none: either way, pick a fresh one.
        nextEnemyFloor = data.nextEnemyFloor ?? 0
        nextEnemyType  = data.nextEnemyID.flatMap { id in
            DungeonGame.residents(ofFloor: nextEnemyFloor, mode: runMode).first { $0.id == id }
        }
        if nextEnemyType == nil && !isBossFloor(nextEnemyFloor - 1) { nextEnemyFloor = 0 }
        if inCombat { planNextEnemy(after: currentFloor) }

        displayMonsterHp    = inCombat ? max(0, monsterHp) : 0
        displayMonsterMaxHp = inCombat ? monsterMaxHp : 0
        displayMonsterName  = inCombat ? monsterName : ""
        currentFightFloor   = inCombat ? currentFloor : 0

        // Gear already owned counts as found, so players who had gear before
        // the codex existed don't start with an empty collection.
        for item in Array(equippedItems.values) + inventory { codex.recordGear(item) }

        return data.savedAt
    }

    /// How long the hero keeps climbing while the app is closed: 4 hours, or 24
    /// with the Night Watch purchase. Used by the offline sim, the death
    /// estimate, and the "camp report" notification (which fires when this
    /// runs out). It used to be written out twice; one place now.
    static var offlineCapSeconds: TimeInterval {
        offlineCapSeconds(nightWatch: UserDefaults.standard.bool(forKey: "com.oneMoreFloor.nightWatch"))
    }

    static func offlineCapSeconds(nightWatch: Bool) -> TimeInterval {
        (nightWatch ? 24.0 : 4.0) * 3600
    }

    private func simulateOffline(seconds: TimeInterval) -> OfflineSummary {
        // Read from this game's own storage (the app's is .standard, where
        // StoreManager records the purchase), so tests can switch it on.
        let cap     = DungeonGame.offlineCapSeconds(nightWatch: defaults.bool(forKey: StoreManager.nightWatchID))
        let elapsed = min(seconds, cap)

        // First, was the hero already dead when the player left? A death costs
        // the at-risk pot, and leaving the app must not be a way around that.
        // (It was, up to 2.0.0: camp was made below before anyone checked, so
        // dying and stepping out for 10 seconds banked the whole pot.)
        //
        // 0 HP without the game-over screen means the app closed in the one
        // turn between the killing blow and the death. tick() settles that turn
        // exactly as it would have live: a Phoenix Charm saves the hero, or
        // it's game over.
        if heroHp <= 0 { tick() }
        if isGameOver {
            // Normally the game-over screen just waits, pot and greed intact,
            // so the player can still revive for the pot or restart without it.
            guard autoRestartEnabled else {
                return OfflineSummary(goldEarned: 0, deaths: 0, floorsCleared: 0,
                                     deepestFloor: deepestFloor, duration: elapsed)
            }
            // Undying Will gets up and farms on. That's the same as pressing
            // RESTART, so it goes through restart(): the pot is lost except for
            // Soul Anchor's share, and the hero joins the Hall of the Fallen.
            restart()
        }

        // THE LAST FLOOR waits for the player. Nobody should sleep through their
        // own ending, so the run is left exactly as it was: the pot, a
        // half-finished fight with the Keeper, the last camp, or the ending.
        if isOnLastFloor {
            return OfflineSummary(goldEarned: 0, deaths: 0, floorsCleared: 0,
                                 deepestFloor: deepestFloor, duration: elapsed)
        }

        // While away, the hero makes camp: bank at-risk gold and let greed settle
        // back to 1.0. Offline never gambles, so it can't lose your gold to a
        // death you didn't choose. Earnings below accrue straight to banked gold.
        gold += atRiskGold
        atRiskGold = 0
        greedMultiplier = 1.0
        pendingRestSite = false
        hordeMissedWhileAway(seconds: elapsed)

        // One turn per tickInterval for the whole window, so the most this can
        // ever be is 288,000 (24 hours at the fastest speed, 0.30 s). It used to
        // stop at 50,000, which cut Night Watch's 24 hours to between 4 and 11.
        // The free 4 hours is at most 48,000 turns, so it never hit that limit.
        let tickCount = Int(elapsed / tickInterval)
        var goldEarned = 0; var deaths = 0; var floorsCleared = 0
        // Floors climbed while away count toward the quiet stretch between hordes.
        defer { floorsSinceHorde += floorsCleared }
        let startDeepest = deepestFloor
        var reachedLastDoor = false

        for _ in 0..<tickCount {
            if heroHp <= 0 {
                if let idx = usableItems.firstIndex(where: { $0.kind == .revive }) {
                    usableItems.remove(at: idx)
                    heroHp = max(1, heroMaxHp / 3)
                    inCombat = false
                } else {
                    deaths += 1
                    if autoRestartEnabled {
                        heroHp = heroMaxHp; currentFloor = 1; inCombat = false; ticksUntilFight = 3
                    } else {
                        isGameOver = true; inCombat = false
                        var summary = OfflineSummary(goldEarned: goldEarned, deaths: deaths, floorsCleared: floorsCleared,
                                                     deepestFloor: max(startDeepest, deepestFloor), duration: elapsed)
                        summary.stoppedByDeath = true
                        displayMonsterHp = 0; displayMonsterMaxHp = 0; displayMonsterName = ""; currentFightFloor = 0
                        return summary
                    }
                }
            } else if inCombat {
                monsterHp -= max(1, heroAtk)
                if monsterHp <= 0 {
                    recordKill(isBoss: isBossFloor(currentFloor))
                    let earned = goldReward(floor: currentFloor, isBoss: isBossFloor(currentFloor))
                    gold += earned; goldEarned += earned
                    inCombat = false; ticksUntilFight = 2
                    currentFloor += 1; floorsCleared += 1
                    deepestFloorEver = max(deepestFloorEver, currentFloor)
                    if currentFloor > deepestFloor { deepestFloor = currentFloor }
                    if isOnLastFloor {
                        // As far as they go alone. This is the last camp, so
                        // they rest up and wait at the door.
                        heroHp = heroMaxHp
                        reachedLastDoor = true
                        break
                    }
                } else {
                    heroHp = max(0, heroHp - max(1, monsterAtk - heroDef))
                }
            } else {
                if heroRegen > 0 { heroHp = min(heroMaxHp, heroHp + heroRegen) }
                ticksUntilFight -= 1
                if ticksUntilFight <= 0 {
                    let isBoss   = isBossFloor(currentFloor)
                    let enemy    = enemyArriving(onFloor: currentFloor)
                    let strength = Journey.strength(of: enemy, floor: currentFloor, isBoss: isBoss)
                    currentEnemyType = enemy
                    monsterName  = enemy.name
                    monsterMaxHp = strength.scaledHp(floor: currentFloor, isBoss: isBoss)
                    monsterHp    = monsterMaxHp
                    monsterAtk   = strength.scaledAtk(floor: currentFloor, isBoss: isBoss)
                    inCombat     = true
                }
            }
        }

        displayMonsterHp    = inCombat ? max(0, monsterHp) : 0
        displayMonsterMaxHp = inCombat ? monsterMaxHp : 0
        displayMonsterName  = inCombat ? monsterName : ""
        currentFightFloor   = inCombat ? currentFloor : 0
        // The hero may have come back mid-fight, many floors from where they left.
        if inCombat { planNextEnemy(after: currentFloor) }

        return OfflineSummary(goldEarned: goldEarned, deaths: deaths, floorsCleared: floorsCleared,
                              deepestFloor: max(startDeepest, deepestFloor), duration: elapsed,
                              reachedLastDoor: reachedLastDoor)
    }

    /// `adIsShowing`: tapping an ad can open the App Store, so the player can
    /// "come back" to a Second Wind ad that's still playing.
    func handleForeground(adIsShowing: Bool? = nil) -> OfflineSummary? {
        // nil means "ask the ad manager"; tests pass an answer instead.
        let adIsShowing = adIsShowing ?? AdManager.shared.isShowingAd
        // Is a horde on screen right now? Then the app was only in the background,
        // and the fight carries on. A fresh launch has no fight to go back to.
        let hordeWasLive = horde != nil
        guard let savedAt = load() else { return nil }

        // Closed in the middle of a horde: that counts as walking away. The waves
        // held are paid, and the result card says so.
        if horde != nil && !hordeWasLive { endHorde() }

        let elapsed = Date.now.timeIntervalSince(savedAt)
        save()
        guard elapsed > 10 else { return nil }
        // A live horde just pauses while the app is away: no idle progress, and
        // no making camp in the middle of a fight.
        guard horde == nil else { return nil }
        // Same for a dead hero with a Second Wind ad still on screen: the player
        // is busy earning that revive, so Undying Will mustn't restart the run
        // (and lose the pot) underneath it.
        guard !(isGameOver && adIsShowing) else { return nil }
        let summary = simulateOffline(seconds: elapsed)
        // Keep the result right away. The save above is already stamped "now",
        // so a crash before the next one would lose the whole night's climb.
        save()
        return summary.hasContent ? summary : nil
    }

    /// Plays the climb ahead, roughly, to see what happens first within the
    /// offline window (4 hours, or 24 with Night Watch): a death, or arriving
    /// at the last door. nil when nothing will happen at all, because the hero
    /// is dead or already standing at that door.
    func awayForecast() -> AwayForecast? {
        guard !isGameOver, !isOnLastFloor else { return nil }

        var hp      = heroHp
        var mHp     = monsterHp
        var mAtk    = monsterAtk
        var fighting = inCombat
        var ticks   = ticksUntilFight
        var floor   = currentFloor
        let maxTicks = Int(DungeonGame.offlineCapSeconds / tickInterval)

        for i in 0..<maxTicks {
            if hp <= 0 { return .falls(after: Double(i) * tickInterval) }

            if fighting {
                mHp -= max(1, heroAtk)
                if mHp <= 0 {
                    floor += 1
                    fighting = false
                    ticks = 2
                    if runMode == .journey && floor == Journey.lastFloor {
                        return .reachesLastDoor(after: Double(i + 1) * tickInterval)
                    }
                } else {
                    hp = max(0, hp - max(1, mAtk - heroDef))
                }
            } else {
                if heroRegen > 0 { hp = min(heroMaxHp, hp + heroRegen) }
                ticks -= 1
                if ticks <= 0 {
                    let zone   = Journey.zone(forFloor: floor, mode: runMode)
                    let pool   = DungeonGame.zoneEnemyPools[zone.id] ?? [.skeleton]
                    let isBoss = isBossFloor(floor)
                    let enemy  = Journey.strength(of: pool[0], floor: floor, isBoss: isBoss)
                    mHp  = enemy.scaledHp(floor: floor, isBoss: isBoss)
                    mAtk = enemy.scaledAtk(floor: floor, isBoss: isBoss)
                    fighting = true
                }
            }
        }
        return .keepsClimbing
    }

    /// Seconds until the hero is expected to die, or nil if they won't.
    func estimatedSecondsUntilFirstDeath() -> Double? {
        if case .falls(let seconds)? = awayForecast() { return seconds }
        return nil
    }
}
