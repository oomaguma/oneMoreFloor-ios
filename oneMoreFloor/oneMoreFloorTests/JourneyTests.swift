//
//  JourneyTests.swift
//  oneMoreFloorTests
//
//  A journey is 70 floors, then THE LAST FLOOR, then an ending. Endless has no
//  end. These cover the way there, the ending itself, waiting at the door while
//  away, and every kind of save from before journeys existed.
//

import Testing
import Foundation
@testable import oneMoreFloor

struct JourneyTests {

    // MARK: - Helpers

    private func game(_ defaults: UserDefaults, hero: CharacterClass = .knight) -> DungeonGame {
        DungeonGame(character: hero, defaults: defaults)
    }

    /// Strong enough to end any fight in one blow, and never die.
    private func makeMighty(_ game: DungeonGame) {
        game.heroAtk = 1_000_000
        game.heroDef = 1_000_000
        game.heroMaxHp = 10_000
        game.heroHp = 10_000
    }

    private func winFight(_ game: DungeonGame) {
        game.immediateSpawn()
        game.playerStrike()
    }

    /// A mighty Knight who has just beaten the Keeper.
    private func finishedGame(_ defaults: UserDefaults) -> DungeonGame {
        let g = game(defaults)
        makeMighty(g)
        g.currentFloor = Journey.lastFloor
        g.deepestFloor = Journey.lastFloor
        g.deepestFloorEver = Journey.lastFloor
        winFight(g)
        return g
    }

    /// Changes the save on disk. Removing `runMode` turns it into one from
    /// before journeys; moving `savedAt` back is the same as having been away.
    private func rewriteSave(_ defaults: UserDefaults, awayFor seconds: Double = 0, preJourney: Bool = false) throws {
        let key = "dungeonSave_v2"
        let data = try #require(defaults.data(forKey: key))
        var json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        if preJourney {
            for key in ["runMode", "isEndingPending", "usesCarriedPower", "vault", "runFalls"] { json[key] = nil }
        }
        json["savedAt"] = try #require(json["savedAt"] as? Double) - seconds
        defaults.set(try JSONSerialization.data(withJSONObject: json), forKey: key)
    }

    /// Saves a pre-journey run with these floors and opens it in this version.
    private func openOldSave(_ defaults: UserDefaults, floor: Int, deepest: Int, ever: Int) throws -> DungeonGame {
        let old = game(defaults)
        old.currentFloor = floor
        old.deepestFloor = deepest
        old.deepestFloorEver = ever
        old.save()
        defaults.removeObject(forKey: JourneyRecord.storageKey)
        try rewriteSave(defaults, preJourney: true)
        let new = game(defaults)
        _ = new.handleForeground(adIsShowing: false)
        return new
    }

    // MARK: - The way down

    @Test func theLastNumberedBossLeadsToTheLastFloor() {
        let g = game(scratchDefaults())
        makeMighty(g)
        g.currentFloor = 70
        winFight(g)

        #expect(g.isOnLastFloor)
        #expect(g.floorLabel == "THE LAST FLOOR")
        #expect(g.currentStageLabel == "LAST")
        #expect(g.currentZone.id == "hellgate")
        #expect(g.pendingRestSite)          // one last camp
        #expect(!g.isEndingPending)
        #expect(g.floorsUntilBoss == 0)     // not "BOSS IN 9"
    }

    @Test func theKeeperIsABossWithAName() {
        let g = game(scratchDefaults())
        g.currentFloor = Journey.lastFloor
        g.immediateSpawn()
        #expect(g.displayMonsterName == Journey.keeperName)
        #expect(g.displayIsBoss)
        // At least as tough as the boss on the floor above.
        let above = DungeonGame.zoneBossEnemies["hellgate"]!.scaledHp(floor: 70, isBoss: true)
        #expect(g.displayMonsterMaxHp >= above)
    }

    @Test func theLastCampIsTheLastRest() {
        let g = game(scratchDefaults())
        g.currentFloor = Journey.lastFloor
        g.pendingRestSite = true
        g.atRiskGold = 500
        g.rest()
        #expect(g.gold == 500)              // the camp itself still works

        g.heroHp = 1
        g.atRiskGold = 90
        g.rest()                            // the door has closed
        #expect(g.heroHp == 1)
        #expect(g.atRiskGold == 90)
    }

    // MARK: - The ending

    @Test func beatingTheKeeperEndsTheJourney() {
        let defaults = scratchDefaults()
        let g = game(defaults)
        makeMighty(g)
        g.currentFloor = Journey.lastFloor
        g.atRiskGold = 300
        winFight(g)

        #expect(g.isEndingPending)
        #expect(g.currentFloor == Journey.lastFloor)   // no floor after the last
        #expect(g.gold > 300)
        #expect(g.atRiskGold == 0)
        #expect(g.isEndlessUnlocked)
        #expect(g.retiredCharacterIDs == ["knight"])
        #expect(JourneyRecord.load(from: defaults).finishedHeroIDs == ["knight"])
        #expect(g.codex.killCount(Journey.keeperBody.id) == 0)
    }

    @Test func nothingHappensWhileTheEndingIsUp() {
        let g = finishedGame(scratchDefaults())
        g.immediateSpawn()
        for _ in 0..<20 { g.tick() }
        #expect(!g.canTap)
        #expect(g.isEndingPending)
    }

    @Test func closingTheAppCannotSkipTheEnding() throws {
        let defaults = scratchDefaults()
        _ = finishedGame(defaults)
        try rewriteSave(defaults, awayFor: 3600)
        let relaunched = game(defaults)
        _ = relaunched.handleForeground(adIsShowing: false)
        #expect(relaunched.isEndingPending)
        #expect(relaunched.isOnLastFloor)
    }

    @Test func theNextHeroGetsTheShardsAndAFreshJourney() {
        let g = finishedGame(scratchDefaults())
        let shards = g.prestigeShardValue()
        g.changeCharacter(to: .wizard)
        #expect(shards > 0)
        #expect(g.soulShards == shards)
        #expect(g.characterID == "wizard")
        #expect(g.runMode == .journey)
        #expect(g.currentFloor == 1)
        #expect(!g.isEndingPending)
    }

    @Test func aFinishedHeroKeepsTheirOutfit() {
        let defaults = scratchDefaults()
        let g = game(defaults)
        makeMighty(g)
        g.equip(item: item(.weapon, atk: 4))
        g.currentFloor = Journey.lastFloor
        winFight(g)
        g.changeCharacter(to: .wizard)
        #expect(JourneyRecord.load(from: defaults).looks["knight"]?.weapon == .rare)
    }

    @Test func finishingTwiceCountsOnce() {
        var record = JourneyRecord()
        record.finish("knight")
        record.finish("wizard")
        record.finish("knight")
        #expect(record.finishedHeroIDs == ["knight", "wizard"])
    }

    @Test func everyHeroHasAnEnding() {
        for hero in CharacterClass.all {
            let ending = HeroEnding.all[hero.id]
            #expect(ending != nil, "\(hero.name) has no ending")
            #expect(ending?.lines.isEmpty == false)
        }
    }

    // MARK: - Endless

    @Test func endlessIsLockedUntilTheFirstEnding() {
        let g = game(scratchDefaults())
        g.startRun(.endless)
        #expect(g.runMode == .journey)
    }

    @Test func goingOnFromTheEndingHasNoLastFloor() {
        let g = finishedGame(scratchDefaults())
        g.continueIntoEndless()
        #expect(g.runMode == .endless)
        #expect(!g.isOnLastFloor)
        #expect(g.floorLabel == "71")
        #expect(g.currentZone.id == "entrance")   // the levels start over
        winFight(g)
        #expect(g.currentFloor == 72)
    }

    @Test func theSevenLevelsTakeTurns() {
        #expect(Journey.zone(forFloor: 1, mode: .endless).id == "entrance")
        #expect(Journey.zone(forFloor: 70, mode: .endless).id == "hellgate")
        #expect(Journey.zone(forFloor: 80, mode: .endless).id == "entrance")
        #expect(Journey.zone(forFloor: 81, mode: .endless).id == "crypts")
        #expect(Journey.zone(forFloor: 141, mode: .endless).id == "entrance")
    }

    /// The levels repeat, but the difficulty mustn't.
    @Test func endlessDoesNotGetEasierWhenTheLevelsRepeat() {
        let weakestAt70 = DungeonGame.zoneEnemyPools["hellgate"]!.map { $0.scaledHp(floor: 70, isBoss: false) }.min()!
        for floor in 71...79 {
            for enemy in DungeonGame.zoneEnemyPools["entrance"]! {
                let hp = Journey.strength(of: enemy, floor: floor, isBoss: false).scaledHp(floor: floor, isBoss: false)
                #expect(hp >= weakestAt70)
            }
        }
        let boss = DungeonGame.zoneBossEnemies["entrance"]!
        #expect(Journey.strength(of: boss, floor: 80, isBoss: true).scaledHp(floor: 80, isBoss: true)
                > DungeonGame.zoneBossEnemies["hellgate"]!.scaledHp(floor: 70, isBoss: true))
        // And nothing changes on the way down.
        #expect(Journey.strength(of: .slime, floor: 5, isBoss: false).id == "slime")
    }

    // MARK: - While away

    @Test func aHeroOnAJourneyWaitsAtTheLastDoor() throws {
        let defaults = scratchDefaults()
        let g = game(defaults)
        makeMighty(g)
        g.currentFloor = 65
        g.save()
        try rewriteSave(defaults, awayFor: 3600)

        let back = game(defaults)
        let summary = back.handleForeground(adIsShowing: false)
        #expect(back.isOnLastFloor)
        #expect(!back.isEndingPending)
        #expect(summary?.reachedLastDoor == true)
        #expect(back.heroHp == back.heroMaxHp)
    }

    @Test func endlessKeepsClimbingWhileAway() throws {
        let defaults = scratchDefaults()
        let g = finishedGame(defaults)
        g.continueIntoEndless()
        try rewriteSave(defaults, awayFor: 3600)
        let back = game(defaults)
        let summary = back.handleForeground(adIsShowing: false)
        #expect(back.currentFloor > 80)
        #expect(summary?.reachedLastDoor == false)
    }

    /// Leaving mid-fight must not bank the pot or heal: that would be the REST
    /// this floor doesn't have.
    @Test func leavingDoesNotHelpAgainstTheKeeper() throws {
        let defaults = scratchDefaults()
        let g = game(defaults)
        g.currentFloor = Journey.lastFloor
        g.immediateSpawn()
        g.heroHp = 5
        g.atRiskGold = 200
        g.save()
        try rewriteSave(defaults, awayFor: 3600)
        let back = game(defaults)
        #expect(back.handleForeground(adIsShowing: false) == nil)
        #expect(back.heroHp == 5)
        #expect(back.atRiskGold == 200)
        #expect(back.displayMonsterName == Journey.keeperName)
    }

    @Test func theForecastKnowsAboutTheLastDoor() {
        let g = game(scratchDefaults())
        makeMighty(g)
        g.currentFloor = 69
        guard case .reachesLastDoor? = g.awayForecast() else {
            Issue.record("expected the last door, got \(String(describing: g.awayForecast()))")
            return
        }
        #expect(g.estimatedSecondsUntilFirstDeath() == nil)
        g.currentFloor = Journey.lastFloor
        #expect(g.awayForecast() == nil)    // already there: nothing to announce
    }

    // MARK: - Saves from before journeys

    @Test func anOldRunBecomesAJourney() throws {
        let g = try openOldSave(scratchDefaults(), floor: 34, deepest: 40, ever: 52)
        #expect(g.runMode == .journey)
        #expect(g.currentFloor == 34)
        #expect(!g.isEndlessUnlocked)
        #expect(g.journeyRecord.finishedHeroIDs.isEmpty)
    }

    /// The save players have on their phones today, field for field: nothing
    /// from hordes or journeys in it, and the raid flag still there.
    @Test func aSaveFromTheAppStoreVersionLosesNothing() throws {
        let defaults = scratchDefaults()
        let old = game(defaults)
        old.currentFloor = 34
        old.deepestFloor = 40
        old.gold = 1_234
        old.atRiskGold = 88
        old.soulShards = 57
        old.prestigeUpgrades[0].level = 3
        old.equip(item: item(.weapon, atk: 10))
        old.inventory = [item(.ring, atk: 2)]
        let attack = old.heroAtk, health = old.heroMaxHp
        old.save()
        defaults.removeObject(forKey: JourneyRecord.storageKey)

        let key = "dungeonSave_v2"
        let saved = try #require(defaults.data(forKey: key))
        var json = try #require(JSONSerialization.jsonObject(with: saved) as? [String: Any])
        for newer in ["runMode", "isEndingPending", "usesCarriedPower", "vault", "runFalls",
                      "hordeDrums", "isHordeWaiting", "isHordeDue", "floorsSinceHorde", "horde"] { json[newer] = nil }
        json["isRaidActive"] = false
        defaults.set(try JSONSerialization.data(withJSONObject: json), forKey: key)

        // Opened, saved by this version, and opened again.
        for _ in 1...2 {
            let new = game(defaults)
            _ = new.handleForeground(adIsShowing: false)
            #expect(new.currentFloor == 34)
            #expect(new.deepestFloor == 40)
            #expect(new.gold == 1_234)
            #expect(new.atRiskGold == 88)
            #expect(new.soulShards == 57)
            #expect(new.prestigeUpgrades[0].level == 3)
            #expect(new.equippedItems.count == 1)
            #expect(new.inventory.count == 1)
            #expect(new.heroAtk == attack && new.heroMaxHp == health)
            #expect(new.usesCarriedPower)
            #expect(new.vault.isEmpty)
        }
    }

    /// Nobody counted falls before journeys, so the ending mustn't claim there
    /// were none, or give a number that only starts at the update.
    @Test func theEndingStaysQuietAboutFallsNobodyCounted() throws {
        let defaults = scratchDefaults()
        let g = try openOldSave(defaults, floor: 50, deepest: 50, ever: 50)
        #expect(g.knownFalls == nil)
        g.isGameOver = true
        g.restart()
        #expect(g.knownFalls == nil)
        g.save()
        let back = game(defaults)
        _ = back.handleForeground(adIsShowing: false)
        #expect(back.knownFalls == nil)

        makeMighty(back)
        back.currentFloor = Journey.lastFloor
        winFight(back)
        #expect(back.isEndingPending)
        #expect(back.knownFalls == nil)

        // The next hero's falls are counted from the first one.
        back.changeCharacter(to: .wizard)
        #expect(back.knownFalls == 0)
        back.isGameOver = true
        back.restart()
        #expect(back.knownFalls == 1)
    }

    @Test func anOldRunOnFloor71IsAtTheLastFloor() throws {
        let g = try openOldSave(scratchDefaults(), floor: 71, deepest: 71, ever: 71)
        #expect(g.isOnLastFloor)
        #expect(g.isEndlessUnlocked)
        #expect(!g.journeyRecord.hasFinished("knight"))
        g.immediateSpawn()
        #expect(g.displayMonsterName == Journey.keeperName)
    }

    @Test func anOldDeepRunBecomesEndlessAndKeepsItsPlace() throws {
        let g = try openOldSave(scratchDefaults(), floor: 95, deepest: 95, ever: 95)
        #expect(g.runMode == .endless)
        #expect(g.currentFloor == 95)
        #expect(g.journeyRecord.hasFinished("knight"))
        #expect(g.retiredCharacterIDs.contains("knight"))
    }

    @Test func aDeepRecordByAnUnknownHeroOnlyOpensEndless() throws {
        let g = try openOldSave(scratchDefaults(), floor: 3, deepest: 8, ever: 120)
        #expect(g.isEndlessUnlocked)
        #expect(g.journeyRecord.finishedHeroIDs.isEmpty)
    }

    @Test func oldFallsPastTheEndCountAsEndingsButOnlyOnce() {
        func fall(_ id: String, _ floor: Int) -> FallenHero {
            FallenHero(heroName: id, characterID: id, floor: floor, goldLost: 0, greed: 1, slainBy: nil, date: .now)
        }
        let defaults = scratchDefaults()
        HallOfTheFallen.record(fall("archer", 88), in: defaults)
        HallOfTheFallen.record(fall("priest", 71), in: defaults)
        #expect(JourneyRecord.load(from: defaults).finishedHeroIDs == ["archer"])

        // From here on a deep fall may be an Endless run, so it proves nothing.
        HallOfTheFallen.record(fall("wizard", 99), in: defaults)
        #expect(JourneyRecord.load(from: defaults).finishedHeroIDs == ["archer"])
    }

    // MARK: - Starting with nothing

    private func item(_ slot: EquipmentSlot, atk: Int) -> Equipment {
        Equipment(id: UUID(), name: "Test \(slot.rawValue) \(atk)", slot: slot, rarity: .rare,
                  atkBonus: atk, defBonus: 0, hpBonus: 0, regenBonus: 0,
                  iconName: "", floorFound: 1)
    }

    /// Someone who has it all: 39 million gold, every shard upgrade, shards to
    /// spare, legacy bonuses, gear on and a full bag.
    private func richGame(_ defaults: UserDefaults) -> DungeonGame {
        let g = finishedGame(defaults)
        g.usesCarriedPower = true
        g.gold = 39_000_000
        g.soulShards = 192
        for i in g.prestigeUpgrades.indices { g.prestigeUpgrades[i].level = g.prestigeUpgrades[i].maxLevel }
        g.equip(item: item(.weapon, atk: 500))
        for n in 1...EquipmentDrop.inventoryLimit { g.inventory.append(item(.weapon, atk: n)) }
        return g
    }

    private func expectNothing(_ g: DungeonGame, _ hero: CharacterClass) {
        #expect(g.gold == 0)
        #expect(g.equippedItems.isEmpty)
        #expect(g.inventory.isEmpty)
        #expect(g.usableItems.isEmpty)
        #expect(g.heroMaxHp == hero.baseHP)
        #expect(g.heroAtk == hero.baseATK)
        #expect(g.heroDef == hero.baseDEF)
        #expect(g.heroRegen == hero.baseRegen)
        #expect(g.upgrades.allSatisfy { $0.level == 0 })
        // Everything a brand-new player would get, and not a bit more.
        let fresh = game(scratchDefaults(), hero: hero)
        #expect(g.tickInterval == fresh.tickInterval)
        #expect(g.prestigeThreshold == fresh.prestigeThreshold)
        #expect(g.abilityCooldownScale == fresh.abilityCooldownScale)
        #expect(g.effectiveGreedCap == fresh.effectiveGreedCap)
        #expect(g.soulAnchorFraction == fresh.soulAnchorFraction)
        #expect(g.goldMultiplier == fresh.goldMultiplier)
        #expect(g.autoRestartEnabled == fresh.autoRestartEnabled)
        #expect(g.upgrades.map(g.effectiveCost) == fresh.upgrades.map(fresh.effectiveCost))
        #expect(g.legacyHpBonus == 0 && g.legacyAtkBonus == 0 && g.legacyDefBonus == 0)
    }

    @Test func aNewHeroStartsWithNothing() {
        let g = richGame(scratchDefaults())
        g.changeCharacter(to: .wizard)
        expectNothing(g, .wizard)
        // Owned, only not in play.
        #expect(g.soulShards >= 192)
        #expect(g.vault.gold == 39_000_000)
        #expect(g.vault.gear.count == EquipmentDrop.inventoryLimit + 1)
    }

    @Test func retiringAlsoStartsTheNextHeroWithNothing() {
        let g = richGame(scratchDefaults())
        g.continueIntoEndless()
        g.prestige(switchingTo: .archer)
        expectNothing(g, .archer)
    }

    @Test func startingWithNothingSurvivesARelaunch() {
        let defaults = scratchDefaults()
        let g = richGame(defaults)
        g.changeCharacter(to: .wizard)
        g.save()
        let back = game(defaults, hero: .wizard)
        _ = back.handleForeground(adIsShowing: false)
        expectNothing(back, .wizard)
        #expect(back.vault == g.vault)
    }

    @Test func endlessGivesEverythingBack() {
        let g = richGame(scratchDefaults())
        g.changeCharacter(to: .wizard)
        g.gold = 70                                  // earned on the journey
        g.equip(item: item(.weapon, atk: 3))
        g.startRun(.endless)

        #expect(g.runMode == .endless)
        #expect(g.vault.isEmpty)
        #expect(g.gold >= 39_000_070)
        #expect(g.equippedItems[EquipmentSlot.weapon.rawValue]?.atkBonus == 500)   // the best goes on
        // Nothing thrown away, even though the bag is over its limit.
        #expect(g.inventory.count == EquipmentDrop.inventoryLimit + 1)
        #expect(g.heroAtk == CharacterClass.wizard.baseATK + g.soulShards / 2 + g.legacyAtkBonus + 500)
        #expect(g.heroMaxHp > CharacterClass.wizard.baseHP + g.soulShards * 5)
        #expect(g.heroHp == g.heroMaxHp)
    }

    @Test func goingOnFromTheEndingOpensTheVaultOnce() {
        let g = richGame(scratchDefaults())
        g.changeCharacter(to: .wizard)
        makeMighty(g)
        g.currentFloor = Journey.lastFloor
        winFight(g)
        let before = g.heroAtk
        g.continueIntoEndless()
        #expect(g.vault.isEmpty)
        #expect(g.gold >= 39_000_000)
        #expect(g.heroAtk == before + g.soulShards / 2 + g.legacyAtkBonus + 500)
        // A second ask changes nothing.
        let after = g.heroAtk
        g.continueIntoEndless()
        #expect(g.heroAtk == after)
    }

    /// Dying mid-journey is a setback, not a new hero.
    @Test func restartingAJourneyKeepsWhatItEarned() {
        let g = game(scratchDefaults())
        g.gold = 120
        g.equip(item: item(.weapon, atk: 4))
        let attack = g.heroAtk
        g.currentFloor = 9
        g.isGameOver = true
        g.restart()
        #expect(g.gold == 120)
        #expect(g.heroAtk == attack)
        #expect(g.equippedItems.count == 1)
        #expect(g.runFalls == 1)
    }

    @Test func aRunAlreadyGoingWhenJourneysArriveKeepsItsPower() throws {
        let defaults = scratchDefaults()
        let old = game(defaults)
        old.currentFloor = 34
        old.gold = 900
        old.soulShards = 50
        old.heroAtk = 77
        old.equip(item: item(.weapon, atk: 10))
        old.save()
        defaults.removeObject(forKey: JourneyRecord.storageKey)
        try rewriteSave(defaults, preJourney: true)

        let new = game(defaults)
        _ = new.handleForeground(adIsShowing: false)
        #expect(new.runMode == .journey)
        #expect(new.usesCarriedPower)
        #expect(new.gold == 900)
        #expect(new.heroAtk == 87)
        #expect(new.equippedItems.count == 1)

        // The hero after them is the first to start with nothing.
        new.changeCharacter(to: .priest)
        expectNothing(new, .priest)
    }

    @Test func startingEndlessAgainInEndlessKeepsTheGold() {
        let g = richGame(scratchDefaults())
        g.continueIntoEndless()
        let gold = g.gold
        g.startRun(.endless)
        #expect(g.gold >= gold)
        #expect(g.currentFloor == 1)
        #expect(g.runMode == .endless)
    }

    // MARK: - Retiring

    @Test func aHeroWhoTurnsBackGetsAGoodbyeAndAPlaceInTheHall() {
        let g = game(scratchDefaults())
        g.currentFloor = 43
        g.deepestFloor = 43
        g.equip(item: item(.weapon, atk: 4))
        g.prestige(switchingTo: .wizard)
        #expect(g.farewell?.placeLine == "turned back on floor 43")
        #expect(g.farewell?.look?.weapon == .rare)   // dressed as they left
        #expect(g.heroLook == .plain)                // the next one owns nothing
        #expect(g.fallenHeroes.first == g.farewell)
        #expect(!g.hasFallenBefore)        // walking out isn't falling
    }

    @Test func aFinishedHeroIsNotSaidToHaveTurnedBack() {
        let g = finishedGame(scratchDefaults())
        g.changeCharacter(to: .wizard)
        #expect(g.farewell == nil)
        #expect(g.fallenHeroes.isEmpty)
    }

    @Test func retiringEarlyNoLongerEarnsTheLegacyBonus() {
        let g = game(scratchDefaults())
        g.deepestFloor = 12
        g.prestige(switchingTo: .wizard)
        #expect(g.characterID == "wizard")
        #expect(g.retiredCharacterIDs.isEmpty)
    }

    // MARK: - The Hall of the Fallen

    @Test func aFallOnTheLastFloorShowsNoNumber() {
        let g = game(scratchDefaults())
        g.currentFloor = Journey.lastFloor
        g.isGameOver = true
        #expect(g.currentFall?.placeLine == "fell on THE LAST FLOOR")
        #expect(g.currentFall?.shareMessage.contains("71") == false)
    }
}
