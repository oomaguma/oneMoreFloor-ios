//
//  HeroLookTests.swift
//  oneMoreFloorTests
//
//  The hero's art shows the weapon and armor they have on. These tests check
//  that gear picks the right outfit, that every sheet has every outfit in it,
//  and that wearing one never changes how a hero fights.
//

import Testing
import SpriteKit
@testable import oneMoreFloor

@MainActor
struct HeroLookTests {

    /// Every animation a hero has.
    private func sheets(of hero: CharacterClass) -> [AnimationSpec] {
        [hero.idle, hero.hurt, hero.death] + hero.attacks + [hero.block, hero.heal].compactMap { $0 }
    }

    /// One frame's pixels, to compare two pictures.
    private func pixels(_ texture: SKTexture) -> Data? {
        texture.cgImage().dataProvider?.data as Data?
    }

    private func item(_ slot: EquipmentSlot, _ rarity: ItemRarity) -> Equipment {
        EquipmentDrop.debugItem(rarity: rarity, floor: 5, slot: slot)
    }

    // MARK: - Gear picks the outfit

    @Test func emptySlotsLookCommon() {
        let game = DungeonGame(character: .soldier, defaults: scratchDefaults())
        #expect(game.heroLook == .plain)
    }

    @Test func weaponAndArmorShowTheirOwnTiers() {
        let game = DungeonGame(character: .soldier, defaults: scratchDefaults())
        game.equip(item: item(.weapon, .legendary))
        #expect(game.heroLook == HeroLook(armor: .common, weapon: .legendary))

        game.equip(item: item(.armor, .rare))
        #expect(game.heroLook == HeroLook(armor: .rare, weapon: .legendary))

        // Rings don't show.
        game.equip(item: item(.ring, .epic))
        #expect(game.heroLook == HeroLook(armor: .rare, weapon: .legendary))

        game.unequip(slot: .weapon)
        #expect(game.heroLook == HeroLook(armor: .rare, weapon: .common))
    }

    // MARK: - Every sheet has every outfit

    /// 100 × 100 frames. A sheet with a missing row or the wrong number of
    /// frames would come out another size.
    @Test(arguments: CharacterClass.all.map(\.id))
    func everyFrameIsTheRightSize(heroID: String) throws {
        let hero = try #require(CharacterClass.all.first { $0.id == heroID })
        for sheet in sheets(of: hero) {
            let frames = buildFrames(sheet)
            #expect(frames.count == sheet.frameCount)
            #expect(frames[0].size() == CGSize(width: 100, height: 100), "\(sheet.imageName)")
        }
    }

    /// Five armors and five weapons, all different to look at, on every hero.
    @Test(arguments: CharacterClass.all.map(\.id))
    func everyTierLooksDifferent(heroID: String) throws {
        let hero = try #require(CharacterClass.all.first { $0.id == heroID })
        var seen: Set<Data> = []
        for tier in ItemRarity.allCases {
            for look in [HeroLook(armor: tier), HeroLook(weapon: tier)] {
                seen.insert(try #require(pixels(buildFrames(hero.wearing(look).idle)[0])))
            }
        }
        // Ten looks, but all-Common turns up twice.
        #expect(seen.count == 9)
    }

    // MARK: - Only the pictures change

    @Test func anOutfitChangesNoStats() {
        let plain = CharacterClass.soldier
        let fancy = plain.wearing(HeroLook(armor: .legendary, weapon: .legendary))
        #expect(fancy.id == plain.id)
        #expect(fancy.baseHP == plain.baseHP)
        #expect(fancy.baseATK == plain.baseATK)
        #expect(fancy.baseDEF == plain.baseDEF)
        #expect(fancy.baseRegen == plain.baseRegen)
        #expect(fancy.attacks.count == plain.attacks.count)
    }

    // MARK: - Memory

    @Test func oldOutfitsAreForgotten() {
        let rare = CharacterClass.soldier.wearing(HeroLook(armor: .rare)).idle
        let epic = CharacterClass.soldier.wearing(HeroLook(armor: .epic)).idle
        let before = (rare: buildFrames(rare)[0], epic: buildFrames(epic)[0])
        forgetOutfits(except: epic.look)
        #expect(buildFrames(epic)[0] === before.epic)
        #expect(buildFrames(rare)[0] !== before.rare)
    }
}
