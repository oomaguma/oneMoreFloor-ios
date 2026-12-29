//
//  HoldToBuyTests.swift
//  oneMoreFloorTests
//
//  Holding a buy button: the pace, when it stops, and that the hero, the gold
//  and the combat log come out the same as if each level had been tapped.
//

import Testing
import Foundation
@testable import oneMoreFloor

@MainActor
struct HoldToBuyTests {

    private func game(gold: Int, defaults: UserDefaults) -> DungeonGame {
        let game = DungeonGame(character: CharacterClass.all[0], defaults: defaults)
        game.gold = gold
        return game
    }

    /// Gives the repeater's task time to run. The repeater in these tests
    /// never really sleeps, so a few turns of the main actor are plenty.
    private func letItRun() async {
        for _ in 0..<200 { await Task.yield() }
    }

    // MARK: - Pace

    @Test func eachGapIsShorterUntilTopSpeed() {
        let gaps = (1...40).map { HoldPace.gap(afterBuying: $0) }
        #expect(gaps.first == HoldPace.slowest)
        #expect(gaps.last == HoldPace.fastest)
        #expect(zip(gaps, gaps.dropFirst()).allSatisfy { $0 >= $1 })
    }

    // MARK: - When it stops

    @Test func stopsWhenThereIsNothingLeftToBuy() async {
        let repeater = HoldRepeater(sleep: { _ in })
        var left = 5
        var totals: [Int] = []
        repeater.start(buyOne: { left -= 1; return left >= 0 }, onFinish: { totals.append($0) })
        await letItRun()
        #expect(totals == [5])

        // The finger lifts afterwards: no second report, and no extra tap.
        repeater.stop()
        #expect(totals == [5])
        #expect(repeater.consumeHold())
    }

    @Test func lettingGoStopsTheBuying() async {
        let repeater = HoldRepeater(sleep: { _ in })
        var bought = 0
        var totals: [Int] = []
        // Lets go in the middle of the third purchase.
        repeater.start(buyOne: {
            bought += 1
            if bought == 3 { Task { @MainActor in repeater.stop() } }
            return bought < 10_000
        }, onFinish: { totals.append($0) })
        // The stop lands within a turn or two of the main actor.
        await letItRun()
        let afterRelease = bought
        await letItRun()
        #expect(bought == afterRelease)
        #expect(totals.count == 1)
    }

    /// A quick tap lifts the finger before the first purchase: the repeater
    /// must stay out of it, so the button's own tap buys the one level.
    @Test func aQuickTapIsNotAHold() async {
        let repeater = HoldRepeater()   // the real clock, so 0.4 s to go
        var bought = 0
        var totals: [Int] = []
        repeater.start(buyOne: { bought += 1; return true }, onFinish: { totals.append($0) })
        repeater.stop()
        await letItRun()
        #expect(bought == 0)
        #expect(totals.isEmpty)
        #expect(!repeater.consumeHold())
    }

    // MARK: - The game side

    @Test func buyingInBulkMatchesTappingEachLevel() {
        let tapped = game(gold: 5_000, defaults: scratchDefaults())
        let bulk   = game(gold: 5_000, defaults: scratchDefaults(test: "bulk"))
        for id in ["atk", "def", "maxhp", "regen", "goldmult", "speed"] {
            for _ in 0..<4 { tapped.buyUpgrade(id: id) }
            #expect(bulk.buyUpgrades(id: id, upTo: 4) == 4)
        }
        #expect(bulk.gold == tapped.gold)
        #expect(bulk.heroAtk == tapped.heroAtk)
        #expect(bulk.heroDef == tapped.heroDef)
        #expect(bulk.heroMaxHp == tapped.heroMaxHp)
        #expect(bulk.heroHp == tapped.heroHp)
        #expect(bulk.heroRegen == tapped.heroRegen)
        #expect(bulk.upgrades.map(\.level) == tapped.upgrades.map(\.level))
    }

    /// The price VoiceOver reads out has to be the price it charges.
    @Test func theQuotedPriceIsWhatItCosts() {
        let game = game(gold: 2_000, defaults: scratchDefaults())
        let quote = game.affordableLevels(id: "atk")
        #expect(quote.levels > 10)
        #expect(game.affordableLevels(id: "atk", limit: 10).levels == 10)

        #expect(game.buyUpgrades(id: "atk", upTo: .max) == quote.levels)
        #expect(game.gold == 2_000 - quote.cost)
        #expect(game.affordableLevels(id: "atk").levels == 0)
    }

    @Test func aHoldWritesOneLogLine() {
        let game = game(gold: 2_000, defaults: scratchDefaults())
        let before = game.combatLog.count
        game.buyUpgrades(id: "atk", upTo: 8)
        #expect(game.combatLog.count == before + 1)
    }
}
