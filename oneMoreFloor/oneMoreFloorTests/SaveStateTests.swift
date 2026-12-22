//
//  SaveStateTests.swift
//  oneMoreFloorTests
//
//  Mid-decision state must survive the app closing: a rest-site choice can't
//  be skipped by quitting, and a raid can't be escaped by quitting.
//
//  These go through the real save()/handleForeground() path. Each test saves
//  into its own scratchDefaults(), so they can run in parallel and never
//  touch the simulator's real save.
//

import Testing
import Foundation
@testable import oneMoreFloor

struct SaveStateTests {

    // MARK: - Helpers

    /// A new game instance on `defaults`. A second one on the same defaults
    /// is what a relaunch looks like: it finds the first one's save.
    private func freshGame(_ defaults: UserDefaults) -> DungeonGame {
        DungeonGame(character: CharacterClass.all[0], defaults: defaults)
    }

    /// A game mid-raid with something on the line, saved to disk.
    private func savedMidRaid(_ defaults: UserDefaults) -> DungeonGame {
        let game = freshGame(defaults)
        game.currentFloor = 10
        game.atRiskGold = 80
        game.activeEffects = [ActiveEffect(name: "War Surge", icon: "💥",
                                           isBlessing: true, splashDamagePercent: 0.40)]
        game.launchRaid()
        game.save()
        return game
    }

    // MARK: - Raids

    @Test func closingTheAppMidRaidCountsAsALoss() {
        let defaults = scratchDefaults()
        _ = savedMidRaid(defaults)

        // A brand-new game instance = a fresh launch after the app was closed.
        let relaunched = freshGame(defaults)
        _ = relaunched.handleForeground()

        #expect(relaunched.isRaidActive == false)
        #expect(relaunched.atRiskGold == 0)
        #expect(relaunched.activeEffects.isEmpty)
        #expect(relaunched.abandonedRaid == DungeonGame.AbandonedRaid(blessingsLost: 1, goldLost: 80))
        // The alert explains it — no raid result screen should be left up.
        #expect(relaunched.raidOutcome == nil)
    }

    @Test func backgroundingMidRaidKeepsTheRaidGoing() {
        // Same instance coming back = the app was only backgrounded.
        let game = savedMidRaid(scratchDefaults())
        _ = game.handleForeground()

        #expect(game.isRaidActive == true)
        #expect(game.atRiskGold == 80)
        #expect(game.abandonedRaid == nil)
    }

    // MARK: - Rest sites

    @Test func restSiteChoiceSurvivesARelaunch() {
        let defaults = scratchDefaults()
        let game = freshGame(defaults)
        game.pendingRestSite = true
        game.save()

        let relaunched = freshGame(defaults)
        _ = relaunched.handleForeground()
        #expect(relaunched.pendingRestSite == true)
    }
}
