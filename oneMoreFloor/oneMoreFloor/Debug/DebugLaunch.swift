// DebugLaunch.swift
// QA shortcuts driven by launch arguments. DEBUG builds only — none of this
// exists in a Release (App Store) build.
//
// Why: some features sit deep in a run. Reaching the first real camp means beating
// the floor-10 boss, which a fresh hero often can't. These arguments jump
// straight to the moment you want to test.
//
// Usage (launch arguments land in UserDefaults' argument domain for that one
// launch only, so nothing sticks around afterwards):
//
//   xcrun simctl launch booted jmyers.oneMoreFloor -debugCamp 10
//   xcrun simctl launch booted jmyers.oneMoreFloor -debugCamp 10 -debugBlessings YES
//
// In Xcode: Edit Scheme → Run → Arguments → "Arguments Passed On Launch".
//
//   -debugCamp <floor>    Put the hero at the rest site after <floor>'s boss
//                         (so on floor <floor>+1) with 100 gold at risk, with
//                         the Rest / Descend card up. Use a boss floor: 10, 20, …
//   -debugHorde <floor>   A horde is waiting on that floor: the stand or hide card.
//   -debugDrums YES       With -debugHorde: start with the drums, one floor earlier.
//   -debugHordeTaps <n>   Play hordes by itself, tapping n times a second.
//   -debugBlessings YES   With -debugCamp: also grant War Surge, Thorn Mantle, and Blood Rush.
//   -debugFullBag YES     Nine blessings and three Holy Vials: the most that ever
//                         has to fit under the fight.
//   -debugEvent <name>    Show a floor event card now (a FloorEventTemplate case,
//                         e.g. lifeVessel, cursedSigil, bloodRush, strangeAltar).
//   -debugDrop <rarity>   Drop an item of that rarity now (common, uncommon,
//                         rare, epic, legendary) to see the loot reveal.
//   -debugEnemy <id>      Fight that enemy now (an EnemyType id, e.g. reefCrab),
//                         on its own level, or in its boss room if it's a boss.
//   -debugWeak YES        With -debugEnemy: it has 1 HP left, so the first strike
//                         kills it. The quick way to watch a boss die.
//   -debugBottle <count>  Drop that many random enemies in the bottle, every
//                         tenth one a boss. Each 50 fills a bottle for the
//                         cellar. (The live bottle needs an iPhone Duo,
//                         unfolded and sideways; the cellar shows anywhere.)
//   -debugTilt <-1...1>   Pretend the phone leans left (-1) or right (1), since
//                         the simulator has no motion sensor.
//   -debugOfflineDeath YES  Show a "while you were away" summary with one death,
//                         to check the notification soft ask without waiting.
//   -debugReminderSeconds <n>  Send the come-back reminders n, 2n and 3n seconds
//                         after leaving the app instead of days later. (Turn
//                         reminders on first: open the crate, NOTIFY ME.)
//   -debugShowcase YES    Turn the current hero into a strong mid-game one
//                         (floor 34, Epic/Legendary gear, a full codex) for
//                         App Store screenshots. It saves, so launch once with it.

#if DEBUG
import Foundation

extension DungeonGame {

    // MARK: - Launch-argument shortcuts

    /// A fake offline summary with one death (-debugOfflineDeath YES), or nil.
    static var debugOfflineDeathSummary: OfflineSummary? {
        guard UserDefaults.standard.bool(forKey: "debugOfflineDeath") else { return nil }
        return OfflineSummary(goldEarned: 42, deaths: 1, floorsCleared: 7,
                              deepestFloor: 9, duration: 1800, stoppedByDeath: true)
    }

    func applyDebugLaunchArguments() {
        let args = UserDefaults.standard

        // -debugEvent <template>: summon a floor event card, e.g. lifeVessel,
        // cursedSigil, bloodRush, strangeAltar (any FloorEventTemplate case).
        if let raw = args.string(forKey: "debugEvent"),
           let template = FloorEventTemplate(rawValue: raw) {
            pendingFloorEvent = FloorEvent(template: template)
            log("🛠 DEBUG: summoned floor event \(raw)")
        }

        // -debugFullBag YES: the busiest the rows under the fight can get.
        // (No stat changes: this is for looking at the layout.)
        if args.bool(forKey: "debugFullBag") {
            let blessings = [("War Surge", "💥"), ("Blood Pact", "🩸"), ("Blood Rush", "❤️‍🔥"),
                             ("Iron Will", "🛡️"), ("Thorn Mantle", "🌿"), ("War God's Mark", "⚔️"),
                             ("Rune Surge", "💀"), ("Blood Rush", "❤️‍🔥"), ("War God's Mark", "⚔️")]
            activeEffects = blessings.map { ActiveEffect(name: $0.0, icon: $0.1, isBlessing: true) }
            usableItems = (0..<DungeonGame.usableItemLimit).map { _ in
                UsableItem(id: UUID(), name: "Holy Vial", icon: "⛩️", kind: .fullHeal)
            }
        }

        // -debugDrop <rarity>: hand out one item of that rarity (loot reveal).
        if let raw = args.string(forKey: "debugDrop"),
           let rarity = ItemRarity(rawValue: raw) {
            receiveDrop(EquipmentDrop.debugItem(rarity: rarity, floor: currentFloor))
        }

        // -debugBottle <count>: see a full pile without the kills.
        debugFillBottle(args.integer(forKey: "debugBottle"))

        // -debugShowcase YES: a strong mid-game hero for App Store screenshots.
        if args.bool(forKey: "debugShowcase") {
            applyShowcase()
        }

        // -debugEnemy <id>: meet one particular enemy.
        // "keeper" goes to THE LAST FLOOR; with -debugWeak YES, one strike
        // from the ending.
        if let id = args.string(forKey: "debugEnemy") {
            if id == "keeper" { debugMeetKeeper(weak: args.bool(forKey: "debugWeak")) } else { debugMeet(id) }
        }

        // -debugHorde <floor>: straight to the stand or hide card. With
        // -debugDrums YES, one floor of drums first, and the horde on the next.
        let hordeFloor = args.integer(forKey: "debugHorde")
        if hordeFloor > 0 {
            let drums = args.bool(forKey: "debugDrums")
            currentFloor     = hordeFloor
            deepestFloor     = max(deepestFloor, hordeFloor)
            deepestFloorEver = max(deepestFloorEver, hordeFloor)
            heroHp           = heroMaxHp
            isGameOver       = false
            pendingRestSite  = false
            isHordeWaiting   = !drums
            hordeDrums       = drums ? 1 : nil
        }

        let campFloor = args.integer(forKey: "debugCamp")
        guard campFloor > 0 else { return }

        // Match the real flow: beating floor N's boss advances to N+1, and the
        // rest site appears there. (Staying on N would respawn the boss after.)
        currentFloor     = campFloor + 1
        deepestFloor     = max(deepestFloor, campFloor + 1)
        deepestFloorEver = max(deepestFloorEver, campFloor + 1)
        heroHp           = heroMaxHp
        atRiskGold       = 100
        isGameOver       = false
        openCamp()   // the real thing, so Remove Ads doubles this pot too

        if args.bool(forKey: "debugBlessings") {
            // These three carry no flat stat mods, so appending them directly
            // (instead of going through the floor-event path) is accurate.
            activeEffects.removeAll { $0.isBlessing }
            activeEffects += [
                ActiveEffect(name: "War Surge",    icon: "💥",  isBlessing: true, splashDamagePercent: 0.40),
                ActiveEffect(name: "Thorn Mantle", icon: "🌿",  isBlessing: true, thornsDamagePercent: 0.20),
                ActiveEffect(name: "Blood Rush",   icon: "❤️‍🔥", isBlessing: true, onKillHealPercent: 0.08),
            ]
        }
        log("🛠 DEBUG: jumped to floor \(campFloor) rest site")
    }

    /// Moves the run to the enemy's own level and spawns until it's the one
    /// that shows up, so the fight is exactly what a player would get.
    private func debugMeet(_ id: String) {
        guard let zone = DungeonGame.zones.first(where: { zone in
            DungeonGame.zoneBossEnemies[zone.id]?.id == id
                || DungeonGame.zoneEnemyPools[zone.id]?.contains { $0.id == id } == true
        }) else { return }
        let isBoss = DungeonGame.zoneBossEnemies[zone.id]?.id == id
        currentFloor     = zone.minFloor + (isBoss ? 9 : 1)
        deepestFloor     = max(deepestFloor, currentFloor)
        deepestFloorEver = max(deepestFloorEver, currentFloor)
        heroHp           = heroMaxHp
        isGameOver       = false
        pendingRestSite  = false
        debugSpawn(id, weak: UserDefaults.standard.bool(forKey: "debugWeak"))
    }

    // MARK: - Screenshot showcase

    /// Dresses the current hero up as a player a few days in: deep in the
    /// Sunken City, decked out in Epic and Legendary gear, a well-thumbed
    /// codex, and a couple of blessings glowing. A fresh level-1 hero makes
    /// for sad App Store screenshots.
    ///
    /// It runs once, on the launch that has the argument. The game saves when
    /// it goes to the background, so after that a normal launch keeps the
    /// showcase hero.
    private func applyShowcase() {
        // Where the run stands: floor 34 (Sunken City), with a best of 52.
        currentFloor     = 34
        deepestFloor     = 37
        deepestFloorEver = 52
        soulShards       = 340
        gold             = 48_620
        isGameOver        = false
        pendingRestSite   = false
        pendingFloorEvent = nil

        // Upgrades: set the levels directly and add the same stats buyUpgrade
        // would. Going through buyUpgrade would also send a PostHog event per
        // level, and screenshot setup shouldn't show up in the real analytics.
        // Strong enough to beat the floor-40 Anchor Shark boss while you're busy
        // taking screenshots: at 30/14/24 the Knight fell to it.
        let levels = ["atk": 70, "def": 30, "maxhp": 50, "regen": 15, "goldmult": 10, "speed": 8]
        for i in upgrades.indices {
            let target = levels[upgrades[i].id] ?? 0
            let added  = max(0, target - upgrades[i].level)
            upgrades[i].level += added
            switch upgrades[i].id {
            case "atk":   heroAtk   += added
            case "def":   heroDef   += added
            case "maxhp": heroMaxHp += added * 10
            case "regen": heroRegen += added
            default:      break   // gold and speed are read from the level itself
            }
        }

        // The codex: every monster and boss up to the Abyss slain plenty of
        // times. The last two levels stay as silhouettes, so the bestiary
        // shows what discovering one looks like.
        var filled = codex
        for zoneID in ["entrance", "crypts", "orc", "sunken", "abyss"] {
            for enemy in DungeonGame.zoneEnemyPools[zoneID] ?? [] {
                filled.kills[enemy.id, default: 0] += Int.random(in: 60...420)
            }
            if let boss = DungeonGame.zoneBossEnemies[zoneID] {
                // A boss kill counts in both places, as in Codex.recordKill.
                let slain = Int.random(in: 2...7)
                filled.kills[boss.id, default: 0] += slain
                filled.bossKills[zoneID, default: 0] += slain
            }
        }

        // Gear: Legendary and Epic pieces in every slot. equip() moves
        // whatever was worn into the bag and applies the stat and set bonuses.
        for (i, slot) in EquipmentSlot.allCases.enumerated() {
            let item = EquipmentDrop.debugItem(rarity: i.isMultiple(of: 2) ? .legendary : .epic,
                                               floor: currentFloor, slot: slot)
            filled.recordGear(item)
            equip(item: item)
        }
        // A few lesser finds waiting in the bag, and a spread of codex pips.
        for rarity in [ItemRarity.rare, .rare, .uncommon, .epic] {
            let item = EquipmentDrop.debugItem(rarity: rarity, floor: currentFloor)
            filled.recordGear(item)
            inventory.append(item)
        }
        for _ in 0..<30 {
            let rarity = ItemRarity.allCases.randomElement()!
            filled.recordGear(EquipmentDrop.debugItem(rarity: rarity, floor: currentFloor))
        }
        debugReplaceCodex(filled)

        // Healthy but not untouched, with two blessings showing in the HUD.
        heroHp = heroMaxHp * 4 / 5
        activeEffects.removeAll { $0.isBlessing }
        activeEffects += [
            ActiveEffect(name: "War Surge",  icon: "💥",  isBlessing: true, splashDamagePercent: 0.40),
            ActiveEffect(name: "Blood Rush", icon: "❤️‍🔥", isBlessing: true, onKillHealPercent: 0.08),
        ]
        save()
        log("🛠 DEBUG: showcase hero ready")
    }
}
#endif
