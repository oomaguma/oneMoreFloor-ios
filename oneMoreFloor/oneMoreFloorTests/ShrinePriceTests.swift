import Testing
@testable import oneMoreFloor

// MARK: - Shrine prices
//
// Shrines used to cost a flat 30 to 50 gold, which meant nothing by floor 192.
// Now they follow what a floor pays. These tests hold the promises that makes:
// early floors stay cheap, deeper is always dearer, saving up is never
// punished, and the price on the card is the price you pay.

struct ShrinePriceTests {

    @Test func earlyFloorsKeepTheOldPrices() {
        for floor in 1...6 {
            #expect(ShrinePrice.cost(base: 50, floor: floor, goldMultiplier: 1) == 50)
            #expect(ShrinePrice.cost(base: 40, floor: floor, goldMultiplier: 1) == 40)
            #expect(ShrinePrice.cost(base: 30, floor: floor, goldMultiplier: 1) == 30)
        }
    }

    @Test func deeperNeverCostsLess() {
        // Straight through floor 70, where Endless begins, with no dip or jump.
        for multiplier in [1.0, 3.5, 26.0] {
            let prices = (1...300).map { ShrinePrice.cost(base: 50, floor: $0, goldMultiplier: multiplier) }
            #expect(prices == prices.sorted())
        }
    }

    @Test func floor192IsNoLongerPocketChange() {
        // 194g a kill × 24.2 floors = 4,695, rounded to two digits.
        #expect(ShrinePrice.cost(base: 50, floor: 192, goldMultiplier: 1) == 4_700)
        // Eye for Loot level 100 pays 11× as much, so shrines ask 11× as much.
        #expect(ShrinePrice.cost(base: 50, floor: 192, goldMultiplier: 11) == 52_000)
    }

    @Test func freeEventsStayFree() {
        for template in FloorEventTemplate.allCases where template.baseGoldCost == 0 {
            #expect(ShrinePrice.cost(base: template.baseGoldCost, floor: 192, goldMultiplier: 26) == 0)
        }
    }

    @Test func savingUpDoesNotRaiseThePrice() {
        let game = DungeonGame(character: .soldier, defaults: scratchDefaults())
        game.currentFloor = 192
        game.gold = 0
        let broke = game.goldCost(of: .ironForge)
        game.gold = 39_974_601
        #expect(game.goldCost(of: .ironForge) == broke)
    }

    @Test func theCardsPriceIsWhatYouPay() {
        let game = DungeonGame(character: .soldier, defaults: scratchDefaults())
        game.currentFloor = 192
        game.gold = 39_974_601
        game.pendingFloorEvent = FloorEvent(template: .ironForge)
        let price = game.goldCost(of: .ironForge)
        let armor = game.heroDef
        game.resolveFloorEvent(primary: true)
        #expect(game.gold == 39_974_601 - price)
        #expect(game.heroDef == armor + 53)
    }

    // MARK: Rewards

    @Test func rewardsStartSmallAndGrow() {
        #expect(ShrineReward.amount(base: 5, floor: 2) == 6)   // 5.5 rounds up
        #expect(ShrineReward.amount(base: 5, floor: 20) == 10)
        #expect(ShrineReward.amount(base: 5, floor: 192) == 53)
        #expect(ShrineReward.amount(base: 40, floor: 192) == 424)
        // Strange Altar's curse keeps pace with its gift.
        #expect(ShrineReward.amount(base: -2, floor: 192) == -21)
    }

    @Test func theCardPromisesWhatYouGet() {
        let game = DungeonGame(character: .soldier, defaults: scratchDefaults())
        game.currentFloor = 192
        game.gold = 39_974_601
        #expect(game.effectSummary(of: .bloodPactAltar) == "+53 ATK (this run)")
        let attack = game.heroAtk
        game.pendingFloorEvent = FloorEvent(template: .bloodPactAltar)
        game.resolveFloorEvent(primary: true)
        #expect(game.heroAtk == attack + 53)
        // The buff remembers its own size, so it comes off whole when the run
        // ends, even though the hero is on a different floor by then.
        game.currentFloor = 1
        game.stripActiveEffects()
        #expect(game.heroAtk == attack)
    }

    @Test func comingUpShortChargesNothing() {
        // The old 50g no longer buys anything this deep.
        let game = DungeonGame(character: .soldier, defaults: scratchDefaults())
        game.currentFloor = 192
        game.gold = 50
        game.pendingFloorEvent = FloorEvent(template: .ironForge)
        let armor = game.heroDef
        game.resolveFloorEvent(primary: true)
        #expect(game.gold == 50)
        #expect(game.heroDef == armor)
    }
}
