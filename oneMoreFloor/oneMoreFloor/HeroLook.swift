//
//  HeroLook.swift
//  oneMoreFloor
//
//  What the hero is wearing, as far as the art is concerned.
//
//  Every hero sheet has ten rows (Tools/hero_art/build.py draws them): five of
//  the hero in each tier of armor, then five of the weapon in each tier. To
//  dress a hero, `buildFrames` lays one weapon row over one armor row. That's
//  how 25 outfits fit in one picture per animation.
//
//  Scenes don't need to know any of this. They get a hero who is already
//  dressed, `hero.wearing(look)`, and play the animations as usual.
//

import Foundation

struct HeroLook: Hashable, Codable {
    var armor:  ItemRarity = .common
    var weapon: ItemRarity = .common

    /// Starting gear: what a hero wears with empty slots, and at the camp.
    static let plain = HeroLook()

    /// Rows in a hero sheet: one per tier of armor, one per tier of weapon.
    static let rowCount = ItemRarity.allCases.count * 2

    // Counted from the top of the sheet.
    var armorRow:  Int { ItemRarity.allCases.firstIndex(of: armor)! }
    var weaponRow: Int { ItemRarity.allCases.count + ItemRarity.allCases.firstIndex(of: weapon)! }
}

// MARK: - Dressing the hero

extension AnimationSpec {
    /// The same animation in this outfit.
    func wearing(_ look: HeroLook) -> AnimationSpec {
        var dressed = self
        dressed.look = look
        return dressed
    }
}

extension CharacterClass {
    /// The same hero in this outfit. Only the pictures change, never the stats.
    func wearing(_ look: HeroLook) -> CharacterClass {
        var dressed = self
        dressed.idle    = idle.wearing(look)
        dressed.attacks = attacks.map { $0.wearing(look) }
        dressed.hurt    = hurt.wearing(look)
        dressed.death   = death.wearing(look)
        dressed.block   = block?.wearing(look)
        dressed.heal    = heal?.wearing(look)
        return dressed
    }
}

extension DungeonGame {
    /// The outfit for the gear in the weapon and armor slots. An empty slot
    /// looks like Common. Rings are too small to see at this size.
    var heroLook: HeroLook {
        var look = HeroLook(armor:  equippedItems[EquipmentSlot.armor.rawValue]?.rarity  ?? .common,
                            weapon: equippedItems[EquipmentSlot.weapon.rawValue]?.rarity ?? .common)
        #if DEBUG
        // -debugArmor epic -debugWeapon rare: try an outfit on without the gear.
        let args = UserDefaults.standard
        if let armor  = args.string(forKey: "debugArmor").flatMap(ItemRarity.init)  { look.armor  = armor }
        if let weapon = args.string(forKey: "debugWeapon").flatMap(ItemRarity.init) { look.weapon = weapon }
        #endif
        return look
    }
}
