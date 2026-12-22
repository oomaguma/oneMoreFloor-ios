import Testing
@testable import oneMoreFloor

// MARK: - Sealed Chest floor event
//
// The chest is the one floor event that opens with a rewarded ad, so its
// promise matters: the button says "Guaranteed Rare or better", and these
// tests hold the loot to that.

struct SealedChestTests {

    @Test func chestLootIsAlwaysRareOrBetter() {
        // Shallow floors (where the normal tables are mostly Common and
        // Uncommon) and deep ones, with and without greed.
        for floor in [2, 9, 25, 60] {
            for luck in [1.0, 3.0] {
                for _ in 0..<200 {
                    let item = EquipmentDrop.sealedChest(floor: floor, luck: luck)
                    #expect(item.rarity.isAtLeast(.rare))
                }
            }
        }
    }

    @Test func rarityOrderingReadsBottomToTop() {
        #expect(ItemRarity.legendary.isAtLeast(.rare))
        #expect(ItemRarity.rare.isAtLeast(.rare))
        #expect(!ItemRarity.uncommon.isAtLeast(.rare))
        #expect(!ItemRarity.common.isAtLeast(.uncommon))
    }

    @Test func theChestIsAnOptInAdEvent() {
        let chest = FloorEventTemplate.sealedChest
        #expect(chest.opensWithAd)
        #expect(chest.category == .treasure)   // a modal choice, not an auto-applied blessing
        #expect(chest.primaryGoldCost == 0)
        #expect(chest.secondaryEffectSummary == "Nothing happens")   // leaving it costs nothing
        // No other event is gated behind an ad.
        #expect(FloorEventTemplate.allCases.filter(\.opensWithAd) == [.sealedChest])
    }
}
