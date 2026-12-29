import Foundation

// MARK: - Active Effect

struct ActiveEffect: Codable, Identifiable, Equatable {
    let id: UUID
    let name: String
    let icon: String
    let isBlessing: Bool
    let atkMod: Int
    let defMod: Int
    let maxHpMod: Int
    let regenMod: Int
    // Triggered effects added in v2 — these fire on combat events rather than
    // modifying base stats directly, so they are NOT applied in applyAndRecord /
    // stripActiveEffects. They default to 0 so saves from before this field
    // existed still decode cleanly via the custom init(from:) below.
    let onKillHealPercent: Double   // % of max HP restored on each kill
    let thornsDamagePercent: Double  // % of incoming damage reflected back to the attacker
    let splashDamagePercent: Double  // % of strike damage dealt to adjacent enemies (raid only)

    init(id: UUID = UUID(), name: String, icon: String, isBlessing: Bool,
         atkMod: Int = 0, defMod: Int = 0, maxHpMod: Int = 0, regenMod: Int = 0,
         onKillHealPercent: Double = 0, thornsDamagePercent: Double = 0,
         splashDamagePercent: Double = 0) {
        self.id = id
        self.name = name
        self.icon = icon
        self.isBlessing = isBlessing
        self.atkMod = atkMod
        self.defMod = defMod
        self.maxHpMod = maxHpMod
        self.regenMod = regenMod
        self.onKillHealPercent = onKillHealPercent
        self.thornsDamagePercent = thornsDamagePercent
        self.splashDamagePercent = splashDamagePercent
    }

    // Custom decoder: any key absent in older saves falls back to 0 rather
    // than crashing. The synthesised encoder still writes all fields.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id              = try c.decode(UUID.self,   forKey: .id)
        name            = try c.decode(String.self, forKey: .name)
        icon            = try c.decode(String.self, forKey: .icon)
        isBlessing      = try c.decode(Bool.self,   forKey: .isBlessing)
        atkMod          = try c.decode(Int.self,    forKey: .atkMod)
        defMod          = try c.decode(Int.self,    forKey: .defMod)
        maxHpMod        = try c.decode(Int.self,    forKey: .maxHpMod)
        regenMod        = try c.decode(Int.self,    forKey: .regenMod)
        onKillHealPercent   = try c.decodeIfPresent(Double.self, forKey: .onKillHealPercent)   ?? 0
        thornsDamagePercent = try c.decodeIfPresent(Double.self, forKey: .thornsDamagePercent) ?? 0
        splashDamagePercent = try c.decodeIfPresent(Double.self, forKey: .splashDamagePercent) ?? 0
    }
}

// MARK: - Blessing Combat Math
//
// The three "special" blessings — War Surge (splash), Thorn Mantle (thorns),
// and Blood Rush (heal on kill) — work in both the dungeon and raids. Their
// formulas live here, once, so the two combat paths can't drift apart (the
// same duplicated-logic problem OVERHAUL.md describes for combat formulas).
// Pure functions with no game state, so they're easy to unit-test.

enum BlessingCombat {
    /// War Surge: damage the splash deals to a second enemy (0 when inactive).
    static func splashDamage(strike: Int, fraction: Double) -> Int {
        guard fraction > 0, strike > 0 else { return 0 }
        return max(1, Int(Double(strike) * fraction))
    }

    /// Thorn Mantle: damage reflected onto the attacker (0 when inactive).
    /// Capped so thorns never land the killing blow — the attacker stays at ≥1 HP.
    static func thornsReflect(incoming: Int, fraction: Double, attackerHp: Int) -> Int {
        guard fraction > 0, attackerHp > 1 else { return 0 }
        return min(attackerHp - 1, max(1, Int(Double(incoming) * fraction)))
    }

    /// Blood Rush: HP restored per kill (0 when inactive).
    static func killHeal(maxHp: Int, fraction: Double) -> Int {
        guard fraction > 0 else { return 0 }
        return max(1, Int(Double(maxHp) * fraction))
    }
}

// MARK: - Usable Item

enum UsableItemKind: String, Codable {
    case fullHeal
    case revive
}

struct UsableItem: Codable, Identifiable, Equatable {
    let id: UUID
    let name: String
    let icon: String
    let kind: UsableItemKind
}

// MARK: - Floor Event

struct FloorEvent: Codable, Identifiable {
    let id: UUID
    let template: FloorEventTemplate

    init(template: FloorEventTemplate) {
        self.id = UUID()
        self.template = template
    }
}

// MARK: - Floor Event Template

enum FloorEventTemplate: String, Codable, CaseIterable {
    // Blessings (free) — flat stat boosts
    case ancientShrine, goldCache, atkBlessing, defBlessing, regenBlessing, reviveBlessing
    // Blessings (free) — triggered effects that shine in multi-enemy situations
    case bloodRush, thornMantle
    // Shrines (pay gold for buff) — flat stat boosts
    case bloodPactAltar, ironForge, lifeVessel
    // Shrines (pay gold for buff) — triggered effect
    case warSurge
    // Curses (50/50 gamble)
    case cursedSigil, witherTouch, voidFog
    // Mystery (random outcome)
    case strangeAltar
    // Treasure (opt-in rewarded ad): a Sealed Chest that opens for an ad.
    // It's the game's one mid-run ad moment, so it's kept rare and always
    // skippable; leaving it closed costs nothing. Remove Ads buyers open it free.
    case sealedChest

    // MARK: Category

    enum Category { case blessing, shrine, curse, mystery, treasure }

    var category: Category {
        switch self {
        case .ancientShrine, .goldCache, .atkBlessing, .defBlessing, .regenBlessing,
             .reviveBlessing, .bloodRush, .thornMantle:
            return .blessing
        case .bloodPactAltar, .ironForge, .lifeVessel, .warSurge:
            return .shrine
        case .cursedSigil, .witherTouch, .voidFog:
            return .curse
        case .strangeAltar:
            return .mystery
        case .sealedChest:
            return .treasure
        }
    }

    // MARK: Display

    var icon: String {
        switch self {
        case .ancientShrine:  return "⛩️"
        case .goldCache:      return "💰"
        case .atkBlessing:    return "⚔️"
        case .defBlessing:    return "🛡️"
        case .regenBlessing:  return "💉"
        case .reviveBlessing: return "🔮"
        case .bloodRush:      return "❤️‍🔥"
        case .thornMantle:    return "🌿"
        case .bloodPactAltar: return "🩸"
        case .ironForge:      return "⚒️"
        case .lifeVessel:     return "💎"
        case .warSurge:       return "💥"
        case .cursedSigil:    return "💀"
        case .witherTouch:    return "👻"
        case .voidFog:        return "🌫️"
        case .strangeAltar:   return "❓"
        case .sealedChest:    return "🗝️"
        }
    }

    var title: String {
        switch self {
        case .ancientShrine:  return "Ancient Shrine"
        case .goldCache:      return "Gold Cache"
        case .atkBlessing:    return "War God's Mark"
        case .defBlessing:    return "Iron Will"
        case .regenBlessing:  return "Life Spring"
        case .reviveBlessing: return "Phoenix Blessing"
        case .bloodRush:      return "Blood Rush"
        case .thornMantle:    return "Thorn Mantle"
        case .bloodPactAltar: return "Blood Pact Altar"
        case .ironForge:      return "Iron Forge"
        case .lifeVessel:     return "Life Vessel"
        case .warSurge:       return "War Surge"
        case .cursedSigil:    return "Cursed Sigil"
        case .witherTouch:    return "Wither Touch"
        case .voidFog:        return "Void Fog"
        case .strangeAltar:   return "Strange Altar"
        case .sealedChest:    return "Sealed Chest"
        }
    }

    var flavorText: String {
        switch self {
        case .ancientShrine:  return "A warm glow pulses from an old stone shrine."
        case .goldCache:      return "A crumbling wall reveals a hidden merchant's stash."
        case .atkBlessing:    return "Ancient runes burn bright, granting a warrior's strength."
        case .defBlessing:    return "A shimmering ward settles over your armor like cold iron."
        case .regenBlessing:  return "Enchanted water seeps from the stone, healing as you walk."
        case .reviveBlessing: return "A spectral flame flickers above the shrine — death may not be the end."
        case .bloodRush:      return "Each fallen foe feeds the fire within. Kill to survive."
        case .thornMantle:    return "Razor bark weaves into your skin. Strike me, and bleed."
        case .bloodPactAltar: return "A dark altar offers power in exchange for gold."
        case .ironForge:      return "A dwarven forge flickers — it can temper your defenses."
        case .lifeVessel:     return "A crystalline vessel pulses with lifegiving energy."
        case .warSurge:       return "The altar thrums with violent potential — one blow becomes many."
        case .cursedSigil:    return "Dark runes pulse with wild energy — power or pain in equal measure."
        case .witherTouch:    return "The spectral hand offers strength or sorrow. The choice is the gamble."
        case .voidFog:        return "The mist churns unpredictably — boon or bane, you won't know until it's done."
        case .strangeAltar:   return "An unmarked altar hums with unknown energy. Risky — but tempting."
        case .sealedChest:    return "An iron-bound chest, its lock still whole. Something heavy shifts inside."
        }
    }

    // MARK: Primary action

    var primaryLabel: String {
        switch self {
        case .ancientShrine, .goldCache, .atkBlessing, .defBlessing, .regenBlessing,
             .reviveBlessing, .bloodRush, .thornMantle:
            return "ACCEPT"
        // No price here: it depends on the floor, so the card adds it
        // (see DungeonGame.goldCost(of:) below).
        case .bloodPactAltar, .ironForge, .lifeVessel, .warSurge:
            return "OFFER"
        case .cursedSigil, .witherTouch, .voidFog:
            return "GAMBLE"
        case .strangeAltar:               return "RISK IT"
        case .sealedChest:                return "OPEN IT"
        }
    }

    /// What this costs on the first floors. It's the *starting* price: deeper
    /// down it grows, so ask DungeonGame.goldCost(of:) for what to charge.
    var baseGoldCost: Int {
        switch self {
        case .ancientShrine, .goldCache, .atkBlessing, .defBlessing, .regenBlessing,
             .reviveBlessing, .bloodRush, .thornMantle:
            return 0
        case .bloodPactAltar, .ironForge: return 50
        case .lifeVessel:                 return 40
        case .warSurge:                   return 50
        case .cursedSigil, .witherTouch, .voidFog:
            return 0
        case .strangeAltar:               return 30
        case .sealedChest:                return 0
        }
    }

    var primaryEffectSummary: String {
        switch self {
        case .ancientShrine:  return "Add Holy Vial to bag"
        case .goldCache:      return "+50 Gold"
        case .atkBlessing:    return "+2 ATK (this run)"
        case .defBlessing:    return "+2 DEF (this run)"
        case .regenBlessing:  return "+1 Regen (this run)"
        case .reviveBlessing: return "Add Phoenix Charm to bag"
        case .bloodRush:      return "On kill: restore 8% max HP"
        case .thornMantle:    return "On hit: reflect 20% damage back"
        // First-floors numbers: DungeonGame.effectSummary(of:) has today's.
        case .bloodPactAltar: return "+5 ATK (this run)"
        case .ironForge:      return "+5 DEF (this run)"
        case .lifeVessel:     return "+40 Max HP (this run)"
        case .warSurge:       return "On hit: splash 40% to nearby foe"
        case .cursedSigil:    return "50% +3 ATK / 50% −3 ATK"
        case .witherTouch:    return "50% +15 Max HP / 50% −15 Max HP"
        case .voidFog:        return "50% heal 25% HP / 50% lose 25% HP"
        case .strangeAltar:   return "60% blessing / 40% curse"
        case .sealedChest:    return "Guaranteed Rare or better"
        }
    }

    // MARK: Secondary action

    var secondaryLabel: String {
        switch self {
        case .ancientShrine, .goldCache, .atkBlessing, .defBlessing, .regenBlessing,
             .reviveBlessing, .bloodRush, .thornMantle:
            return "SKIP"
        case .bloodPactAltar, .ironForge, .lifeVessel, .warSurge, .strangeAltar:
            return "PASS"
        case .cursedSigil, .witherTouch, .voidFog:
            return "FLEE"
        case .sealedChest:
            return "LEAVE IT"
        }
    }

    var secondaryEffectSummary: String {
        switch self {
        case .ancientShrine, .goldCache, .atkBlessing, .defBlessing, .regenBlessing,
             .reviveBlessing, .bloodRush, .thornMantle:
            return "Nothing happens"
        case .bloodPactAltar, .ironForge, .lifeVessel, .warSurge, .strangeAltar:
            return "Nothing happens"
        case .cursedSigil, .witherTouch, .voidFog:
            return "Nothing happens"
        case .sealedChest:
            return "Nothing happens"
        }
    }

    /// True for events whose primary choice is unlocked by watching a
    /// rewarded ad (free for Remove Ads buyers). FloorEventCardView swaps in
    /// the ad button for these.
    var opensWithAd: Bool { self == .sealedChest }

    // MARK: Pool

    static func random() -> FloorEventTemplate {
        // Blessings most common; triggered blessings and shrines moderate; revive and mystery rare.
        let pool: [FloorEventTemplate] = [
            .ancientShrine, .goldCache, .atkBlessing, .defBlessing, .regenBlessing,
            .ancientShrine, .goldCache, .atkBlessing,   // extra weight for the most common blessings
            .bloodRush, .thornMantle,                   // triggered blessings — same tier as shrines
            .bloodPactAltar, .ironForge, .lifeVessel,
            .cursedSigil, .witherTouch, .voidFog,
            .warSurge,                                  // triggered shrine
            .strangeAltar, .reviveBlessing,             // revive and mystery are rare
            .sealedChest, .sealedChest                  // ~1 in 10 events, ~1.7% of floors
        ]
        return pool.randomElement()!
    }
}

// MARK: - Shrine Rewards
//
// The buffs you pay for grow with depth too. A dearer +5 ATK would be a bad
// joke on floor 192, where enemies have about 1,500 HP. Enemies get stronger
// in a straight line, floor by floor, so the buffs do the same.

enum ShrineReward {
    /// `base` on the first floors, twice that by floor 20, ten times by floor
    /// 180. A penalty (a negative base) grows just as fast as a gift.
    static func amount(base: Int, floor: Int) -> Int {
        Int((Double(base) * (1 + Double(floor) / 20)).rounded())
    }
}

// MARK: - Shrine Prices
//
// A flat 50g is a real decision on floor 5 and pocket change on floor 192. So
// a shrine asks for a number of floors' worth of pay instead: what an ordinary
// kill on this floor earns, times how many of those kills the offer is worth.
//
// It follows what the floor PAYS, never what the player HAS, so saving up is
// never punished. Eye for Loot and Gold Rush count, because they raise the pay.
// Greed doesn't: resting would otherwise put every shrine on sale.

enum ShrinePrice {
    /// How many floors' pay a full-price (50g) offer asks for. It starts at 5
    /// and climbs by one every 10 floors, because gold piles up faster than
    /// the pay does on the way down.
    static func floorsOfPay(floor: Int) -> Double { 5 + Double(floor) / 10 }

    /// The price of an offer on `floor`. `base` is its first-floors price,
    /// which is also the least it ever costs. Cheaper offers stay cheaper:
    /// Life Vessel (40g) is always about 80% of an Iron Forge (50g).
    static func cost(base: Int, floor: Int, goldMultiplier: Double) -> Int {
        guard base > 0 else { return 0 }   // free events stay free
        // goldReward pays floor + 1...3, so floor + 2 is the average kill.
        let payPerFloor = Double(floor + 2) * goldMultiplier
        let price       = payPerFloor * floorsOfPay(floor: floor) * Double(base) / 50
        return max(base, tidy(price))
    }

    /// Rounds to two leading digits: 126,453 becomes 130,000. A price tag
    /// should read at a glance.
    private static func tidy(_ price: Double) -> Int {
        guard price >= 100 else { return Int(price.rounded()) }
        let step = pow(10, floor(log10(price)) - 1)
        return Int((price / step).rounded() * step)
    }
}

extension DungeonGame {
    /// What this event's primary choice costs right here, right now. The event
    /// roll, the card and the charge all ask here, so they can't disagree.
    func goldCost(of template: FloorEventTemplate) -> Int {
        ShrinePrice.cost(base: template.baseGoldCost, floor: currentFloor, goldMultiplier: goldMultiplier)
    }

    /// How big a paid-for buff is right here. The card and the buff itself both
    /// ask here, so you always get what the button promised.
    func shrineReward(_ base: Int) -> Int { ShrineReward.amount(base: base, floor: currentFloor) }

    /// The line on the card's button, with this floor's numbers filled in.
    func effectSummary(of template: FloorEventTemplate) -> String {
        switch template {
        case .bloodPactAltar: return "+\(shrineReward(5)) ATK (this run)"
        case .ironForge:      return "+\(shrineReward(5)) DEF (this run)"
        case .lifeVessel:     return "+\(shrineReward(40).formatted()) Max HP (this run)"
        default:              return template.primaryEffectSummary
        }
    }
}
