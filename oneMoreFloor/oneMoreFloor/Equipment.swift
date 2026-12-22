import Foundation

// MARK: - Rarity

enum ItemRarity: String, Codable, CaseIterable {
    case common, uncommon, rare, epic, legendary

    /// Compare rarities by their order in the list above (common lowest).
    func isAtLeast(_ other: ItemRarity) -> Bool {
        let all = ItemRarity.allCases
        return all.firstIndex(of: self)! >= all.firstIndex(of: other)!
    }

    var label: String {
        switch self {
        case .common:    return "Common"
        case .uncommon:  return "Uncommon"
        case .rare:      return "Rare"
        case .epic:      return "Epic"
        case .legendary: return "Legendary"
        }
    }

    var namePrefix: String {
        switch self {
        case .common:    return "Worn"
        case .uncommon:  return "Fine"
        case .rare:      return "Enchanted"
        case .epic:      return "Ancient"
        case .legendary: return "Legendary"
        }
    }

    var statMultiplier: Double {
        switch self {
        case .common:    return 1.0
        case .uncommon:  return 1.8
        case .rare:      return 3.2
        case .epic:      return 6.0
        case .legendary: return 11.0
        }
    }
}

// MARK: - Slot

enum EquipmentSlot: String, Codable, CaseIterable {
    case weapon, armor, ring

    var label: String {
        switch self {
        case .weapon: return "Weapon"
        case .armor:  return "Armor"
        case .ring:   return "Ring"
        }
    }

    var emptyLabel: String {
        switch self {
        case .weapon: return "No Weapon Equipped"
        case .armor:  return "No Armor Equipped"
        case .ring:   return "No Ring Equipped"
        }
    }
}

// MARK: - Equipment

struct Equipment: Identifiable, Codable, Equatable {
    let id: UUID
    let name: String
    let slot: EquipmentSlot
    let rarity: ItemRarity
    let atkBonus: Int
    let defBonus: Int
    let hpBonus: Int
    let regenBonus: Int
    let iconName: String
    let floorFound: Int

    var sellValue: Int { max(1, floorFound * Int(rarity.statMultiplier)) }

    /// The name without its rarity prefix: "Ancient Dark Armor" → "Dark Armor".
    /// It's what the gear codex groups by.
    var baseName: String {
        let prefix = rarity.namePrefix + " "
        return name.hasPrefix(prefix) ? String(name.dropFirst(prefix.count)) : name
    }

    var statSummary: String {
        var parts: [String] = []
        if atkBonus > 0   { parts.append("+\(atkBonus) ATK") }
        if defBonus > 0   { parts.append("+\(defBonus) DEF") }
        if hpBonus > 0    { parts.append("+\(hpBonus) HP") }
        if regenBonus > 0 { parts.append("+\(regenBonus) Regen") }
        return parts.isEmpty ? "No bonuses" : parts.joined(separator: "  ")
    }
}

// MARK: - Templates

private struct EquipmentTemplate {
    let baseName: String
    let slot: EquipmentSlot
    let iconName: String
    let baseAtk: Int
    let baseDef: Int
    let baseHp: Int
    let baseRegen: Int

    func generate(rarity: ItemRarity, floor: Int) -> Equipment {
        let floorScale = 1.0 + Double(floor) * 0.02
        let mult = floorScale * rarity.statMultiplier
        return Equipment(
            id: UUID(),
            name: "\(rarity.namePrefix) \(baseName)",
            slot: slot,
            rarity: rarity,
            atkBonus:   baseAtk   > 0 ? max(1, Int(Double(baseAtk)   * mult)) : 0,
            defBonus:   baseDef   > 0 ? max(1, Int(Double(baseDef)   * mult)) : 0,
            hpBonus:    baseHp    > 0 ? max(5, Int(Double(baseHp)    * mult)) : 0,
            regenBonus: baseRegen > 0 ? max(1, Int(Double(baseRegen) * mult)) : 0,
            iconName: iconName,
            floorFound: floor
        )
    }

    static func pool(for slot: EquipmentSlot) -> [EquipmentTemplate] {
        switch slot {
        case .weapon: return weapons
        case .armor:  return armors
        case .ring:   return rings
        }
    }

    private static let weapons: [EquipmentTemplate] = [
        .init(baseName: "Sword",      slot: .weapon, iconName: "eq_sword",       baseAtk: 2, baseDef: 0, baseHp: 0, baseRegen: 0),
        .init(baseName: "Battle Axe", slot: .weapon, iconName: "eq_axe",         baseAtk: 3, baseDef: 0, baseHp: 0, baseRegen: 0),
        .init(baseName: "Bow",        slot: .weapon, iconName: "eq_bow",         baseAtk: 2, baseDef: 0, baseHp: 0, baseRegen: 0),
        .init(baseName: "Staff",      slot: .weapon, iconName: "eq_staff",       baseAtk: 2, baseDef: 0, baseHp: 0, baseRegen: 0),
        .init(baseName: "Arcane Rod", slot: .weapon, iconName: "eq_magic_staff", baseAtk: 3, baseDef: 0, baseHp: 0, baseRegen: 0),
    ]

    private static let armors: [EquipmentTemplate] = [
        .init(baseName: "Tunic",      slot: .armor, iconName: "eq_tunic",      baseAtk: 0, baseDef: 2, baseHp: 0, baseRegen: 0),
        .init(baseName: "Plate Mail", slot: .armor, iconName: "eq_plate",      baseAtk: 0, baseDef: 3, baseHp: 0, baseRegen: 0),
        .init(baseName: "Dark Armor", slot: .armor, iconName: "eq_dark_armor", baseAtk: 0, baseDef: 2, baseHp: 0, baseRegen: 0),
    ]

    private static let rings: [EquipmentTemplate] = [
        .init(baseName: "Ring of Power",   slot: .ring, iconName: "eq_ring",     baseAtk: 1, baseDef: 0, baseHp: 15, baseRegen: 0),
        .init(baseName: "Ring of Life",    slot: .ring, iconName: "eq_gem_ring", baseAtk: 0, baseDef: 0, baseHp: 20, baseRegen: 1),
    ]
}

// MARK: - Drop generation

enum EquipmentDrop {
    static let inventoryLimit = 15

    /// Every gear piece that can drop, in slot order — the gear codex's rows.
    static var codexEntries: [(baseName: String, slot: EquipmentSlot, iconName: String)] {
        EquipmentSlot.allCases.flatMap { slot in
            EquipmentTemplate.pool(for: slot).map { ($0.baseName, $0.slot, $0.iconName) }
        }
    }

    static func roll(floor: Int, luck: Double = 1.0) -> Equipment? {
        let dropChance = 0.15 + Double(floor) * 0.001
        guard Double.random(in: 0...1) < dropChance else { return nil }
        let rarity   = rollRarity(floor: floor, luck: luck)
        let slot     = EquipmentSlot.allCases.randomElement()!
        let template = EquipmentTemplate.pool(for: slot).randomElement()!
        return template.generate(rarity: rarity, floor: floor)
    }

    private static func rollRarity(floor: Int, luck: Double = 1.0) -> ItemRarity {
        let f = min(floor, 100)
        // Epic unlocks at floor 20, Legendary at floor 50. `luck` (the greed
        // multiplier) inflates the high-rarity weights, so deeper greedy runs
        // drop better gear. luck = 1.0 leaves the base odds unchanged.
        let weights: [(ItemRarity, Int)] = [
            (.common,    max(10, 75 - f / 3)),
            (.uncommon,  20),
            (.rare,      Int(Double(max( 1,  3 + f / 6)) * luck)),
            (.epic,      f >= 20 ? Int(Double(max(1, (f - 18) / 8)) * luck) : 0),
            (.legendary, f >= 50 ? Int(Double(max(1, (f - 48) / 15)) * luck) : 0),
        ]
        let total = weights.reduce(0) { $0 + $1.1 }
        guard total > 0 else { return .common }
        var roll  = Int.random(in: 0..<total)
        for (rarity, weight) in weights {
            roll -= weight
            if roll < 0 { return rarity }
        }
        return .common
    }

    #if DEBUG
    /// QA only (-debugDrop, -debugShowcase): a random item of an exact rarity.
    /// Pass a slot to pick which kind of gear it is (the showcase fills every
    /// slot); leave it out for a random one.
    static func debugItem(rarity: ItemRarity, floor: Int, slot: EquipmentSlot? = nil) -> Equipment {
        let slot = slot ?? EquipmentSlot.allCases.randomElement()!
        return EquipmentTemplate.pool(for: slot).randomElement()!.generate(rarity: rarity, floor: floor)
    }
    #endif

    // Boss fights always drop an item, minimum Uncommon rarity
    /// The first-run tutorial's guaranteed drop: always a Rare weapon. A weapon
    /// because ATK is the stat a new player feels at once (enemies die in
    /// fewer taps); Rare because its 3.2× stat multiplier roughly doubles a
    /// starting hero's damage. See DungeonGame.grantTutorialDrop.
    static func tutorialWeapon(floor: Int) -> Equipment {
        let template = EquipmentTemplate.pool(for: .weapon).randomElement()!
        return template.generate(rarity: .rare, floor: floor)
    }

    /// The Sealed Chest floor event's loot: always Rare or better. It rolls
    /// on the boss table (which skips Common), then lifts anything below Rare
    /// up to Rare, so deeper and greedier runs still have a shot at Epic and
    /// Legendary, while the floor is the "guaranteed Rare" on the button.
    static func sealedChest(floor: Int, luck: Double = 1.0) -> Equipment {
        let rolled = rollBossRarity(floor: floor, luck: luck)
        let rarity = rolled.isAtLeast(.rare) ? rolled : .rare
        let slot     = EquipmentSlot.allCases.randomElement()!
        let template = EquipmentTemplate.pool(for: slot).randomElement()!
        return template.generate(rarity: rarity, floor: floor)
    }

    static func rollBoss(floor: Int, luck: Double = 1.0) -> Equipment? {
        let rarity   = rollBossRarity(floor: floor, luck: luck)
        let slot     = EquipmentSlot.allCases.randomElement()!
        let template = EquipmentTemplate.pool(for: slot).randomElement()!
        return template.generate(rarity: rarity, floor: floor)
    }

    private static func rollBossRarity(floor: Int, luck: Double = 1.0) -> ItemRarity {
        let f = min(floor, 100)
        // No common drops from bosses; Epic unlocks floor 10, Legendary floor 30.
        // `luck` (greed) inflates the high-rarity weights; luck = 1.0 = base odds.
        let weights: [(ItemRarity, Int)] = [
            (.uncommon,  max(5, 50 - f / 3)),
            (.rare,      Int(Double(max(5, 25 + f / 6)) * luck)),
            (.epic,      f >= 10 ? Int(Double(max(1, (f - 8) / 8)) * luck) : 0),
            (.legendary, f >= 30 ? Int(Double(max(1, (f - 28) / 15)) * luck) : 0),
        ]
        let total = weights.reduce(0) { $0 + $1.1 }
        guard total > 0 else { return .uncommon }
        var roll  = Int.random(in: 0..<total)
        for (rarity, weight) in weights {
            roll -= weight
            if roll < 0 { return rarity }
        }
        return .uncommon
    }
}
