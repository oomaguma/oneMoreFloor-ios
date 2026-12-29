// GameView.swift
// GameView owns the game loop (.task -> game.tick()), wires the SpriteKit
// combat callbacks, and hosts the tabs, sheets, and overlays.

import StoreKit
import SwiftUI
import UIKit

// MARK: - Game View

struct GameView: View {
    let character: CharacterClass
    let onChangeCharacter: (DungeonGame) -> Void

    @State private var game: DungeonGame
    @State private var combatScene: CombatScene
    /// Settings > Accessibility > Motion: fade between floors instead of walking.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var spriteOpacity    = 1.0
    @State private var isFading         = false
    @State private var offlineSummary: OfflineSummary?
    private let adManager               = AdManager.shared
    @State private var selectedTab: GameTab = .battle
    // true only after didEnterBackground fires; prevents spurious summaries from
    // temporary interruptions (phone calls, notification banners, control center)
    @State private var didEnterBackground = false
    // True once the launch-only setup in onAppear has run. onAppear fires
    // again every time a full-screen ad closes, and that setup must not:
    // handleForeground() reloads the last save, so a second run rolled the
    // game back to it (undoing a Second Wind revive, a doubled pot or a
    // Sealed Chest item) and then ran offline catch-up for the ad's length.
    @State private var didRunLaunchSetup = false
    @State private var showStore    = false
    @State private var showSettings = false
    /// The list of blessings and curses, opened from the row under the fight.
    /// The fight waits while it's open: it covers STRIKE and DODGE, and nobody
    /// should take a heavy hit for reading up on a blessing.
    @State private var showEffects  = false
    @AppStorage("com.oneMoreFloor.notificationsEnabled") private var notificationsEnabled = true
    @AppStorage(AwayReminders.optedInKey)                private var remindersOptedIn     = false
    @AppStorage("com.oneMoreFloor.autoBattleEnabled")    private var autoBattle           = false
    // Players who saw the old text-wall intro have already learned the basics.
    @AppStorage("com.oneMoreFloor.seenIntro")            private var seenIntro            = false
    // First-session tutorial progress (see Onboarding/Tutorial.swift).
    @AppStorage(TutorialStep.storageKey)                 private var tutorialStepRaw      = 0
    @AppStorage(TutorialStep.dropGivenKey)               private var tutorialDropGiven    = false
    // One-time post-tutorial hints (see Onboarding/Hints.swift). Held as
    // @AppStorage so finishing one redraws the screen straight away.
    @AppStorage(GameHint.dodge.storageKey)      private var hintDodgeSeen      = false
    @AppStorage(GameHint.lowHealth.storageKey)  private var hintLowHealthSeen  = false
    @AppStorage(GameHint.spendGold.storageKey)  private var hintSpendGoldSeen  = false
    @AppStorage(GameHint.ability.storageKey)    private var hintAbilitySeen    = false
    @AppStorage(GameHint.autoBattle.storageKey) private var hintAutoSeen       = false
    @AppStorage(GameHint.awayClimb.storageKey)  private var hintAwaySeen       = false
    /// The AUTO hint can offer NOTIFY ME while iOS has never asked.
    @State private var canOfferHintNotifications = false
    /// Hints that have been on screen this launch (for honest analytics).
    @State private var shownHints: Set<GameHint> = []
    /// Which page the Hero tab opens on; OPEN HERO forces UPGRADES.
    @AppStorage("com.oneMoreFloor.heroTabPage") private var heroTabPage: HeroTabView.Page = .upgrades
    /// Set when a returning player's hero died while away and iOS has never
    /// asked about notifications — the offline summary then offers a soft ask.
    @State private var offerNotificationAsk = false
    // Juice triggers: each bump plays one screen shake / red hurt flash.
    @State private var shakeTrigger = 0
    @State private var hurtTrigger  = 0
    // Review prompt (see Onboarding/ReviewPrompt.swift): a boss just fell in a
    // live fight, so the camp that follows is a good moment to ask.
    @State private var justBeatBoss = false
    @Environment(\.requestReview) private var requestReview
    // A boss is dying in slow motion (see Battle/BossDeath.swift). The kill is
    // already settled and saved; this only holds back the screens that follow.
    @State private var isBossFalling = false
    @State private var bossFall: Task<Void, Never>?
    @State private var skipGuard = MashGuard()

    init(character: CharacterClass, onChangeCharacter: @escaping (DungeonGame) -> Void) {
        self.character = character
        self.onChangeCharacter = onChangeCharacter
        let g = DungeonGame(character: character)
        let initialEnemy = g.currentEnemyType ?? EnemyType.slime
        _game = State(initialValue: g)
        _combatScene = State(initialValue: CombatScene(hero: character.wearing(g.heroLook), initialEnemy: initialEnemy, initialZoneID: g.currentZone.id,
                                                               initialFloor: g.sceneryFloor))
    }

    /// The game, fitted to the screen. Only the iPhone Duo needs any fitting.
    ///
    /// Unfolded and sideways, the fight moves to the left half, and the next
    /// enemy watches it from the right, under the controls (WaitingEnemy).
    ///
    /// The fight's half is a *safe-area margin*, not a separate column.
    /// Everything you read or press stays out of it, so the game keeps its
    /// phone-shaped portrait layout on the right (STRIKE under the right
    /// thumb). But anything that ignores the safe area, like the dungeon, the
    /// greed glow, the tab bar's stone and the pop-ups' dimming, fills both
    /// halves. That's what makes it one room with no seam.
    ///
    /// GeometryReader measures the *screen*, from outside. Measuring the game
    /// itself doesn't work: the margin makes the game wider, so after folding
    /// it would still look wide enough for two halves and never let go of them.
    private var fittedGame: some View {
        GeometryReader { screen in
            let fightMargin = DuoDevice.showsNextEnemy(in: screen.size) ? screen.size.width / 2 : 0
            let foldedSideways = DuoDevice.isFoldedSideways(in: screen.size)
            let margin = screen.safeAreaInsets
            let rail = foldedSideways
                ? TabRail(side: margin.leading >= margin.trailing ? .leading : .trailing,
                          width: max(margin.leading, margin.trailing))
                : nil
            gameScreen(rail: rail)
                .environment(\.isCompactHUD, DuoDevice.needsCompactHUD(in: screen.size))
                .environment(\.isFoldedSideways, foldedSideways)
                .environment(\.fightMargin, fightMargin)
                .safeAreaPadding(.leading, fightMargin)
                .frame(width: screen.size.width, height: screen.size.height)
        }
    }

    /// Hands the scene both enemies: the one to fight and the one waiting.
    private func showFighters(_ enemy: EnemyType) {
        combatScene.updateEnemy(enemy)
        combatScene.playEnemyIdle()
        combatScene.updateNextEnemy(game.nextEnemyType, label: game.nextEnemyLabel, isBoss: game.nextEnemyIsBoss)
    }

    /// The battle screen with its banners and pop-ups on top.
    private func gameScreen(rail: TabRail?) -> some View {
        ZStack {
            Theme.Palette.abyss
                .ignoresSafeArea()

            battleColumn(hasBottomBar: rail == nil)

            if let rail {
                tabBar(rail: rail)
                    .frame(maxWidth: .infinity, alignment: rail.side == .leading ? .leading : .trailing)
                    .ignoresSafeArea(edges: .horizontal)
                    // Out of VoiceOver's reach behind a pop-up, like the battle screen.
                    .accessibilityHidden(isAnyFullScreenOverlayActive)
            }

            // Item drop banner — non-blocking top banner; hidden when a full-screen overlay is up
            if let drop = game.pendingDrop, !isAnyFullScreenOverlayActive {
                VStack {
                    ItemDropBanner(item: drop,
                                   wasEquipped: game.equippedItems[drop.slot.rawValue]?.id == drop.id,
                                   fromChest: game.pendingDropIsFromChest,
                                   onDismiss: { game.dismissDrop() })
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                    Spacer()
                }
                .animation(.spring(response: 0.4), value: game.pendingDrop?.id)
            }

            // Blessing banner — auto-applied free buff; brief and non-blocking,
            // held back behind a drop banner or any full-screen overlay.
            if let blessing = game.pendingBlessing, game.pendingDrop == nil, !isAnyFullScreenOverlayActive {
                VStack {
                    BlessingBanner(template: blessing, onDismiss: { game.dismissBlessing() })
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .padding(.top, 8)
                    Spacer()
                }
                .animation(.spring(response: 0.4), value: game.pendingBlessing)
            }

            fullScreenOverlays
        }
    }

    var body: some View {
        fittedGame
        .sheet(isPresented: showSheet) {
            sheetContent
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                // .form: on iPad, a centered card about the size of a phone
                // screen, which is what these screens are designed for
                // (.page spread them across the whole iPad). Sheets are
                // presented outside ContentView's PhoneColumn, so they need
                // this on their own. No effect on iPhone.
                .presentationSizing(.form)
        }
        .preferredColorScheme(.dark)
        .background(retentionObservers)
        .onAppear {
            // MARK: Launch-only setup (once per GameView)
            // Loading the save and the offline catch-up happen here exactly
            // once. Later returns from the background go through the
            // didBecomeActive handler below instead.
            if !didRunLaunchSetup {
                didRunLaunchSetup = true
                // The "app became active" moment passed while the title screen
                // was still up, so a fresh launch clears its notifications here.
                NotificationManager.shared.cancelPendingNotifications()
                // Anyone who saw the old intro skips the new tutorial.
                if seenIntro && tutorialStepRaw == TutorialStep.strike.rawValue {
                    tutorialStepRaw = TutorialStep.done.rawValue
                }
                if let summary = game.handleForeground() {
                    offlineSummary = summary
                }
                #if DEBUG
                // QA shortcuts (-debugCamp / -debugHorde / -debugBlessings) — see Debug/DebugLaunch.swift.
                // Applied after the offline sim so it can't immediately undo them.
                game.applyDebugLaunchArguments()
                if UserDefaults.standard.integer(forKey: "debugCamp") > 0
                    || UserDefaults.standard.integer(forKey: "debugHorde") > 0
                    || UserDefaults.standard.string(forKey: "debugEnemy") != nil { offlineSummary = nil }
                if let fake = DungeonGame.debugOfflineDeathSummary { offlineSummary = fake }
                #endif
                // Only now is the best floor known: the save is loaded and the
                // time away has been played out. If AUTO isn't earned yet, the
                // switch goes off for real, so it can't start by itself the
                // moment it unlocks.
                GameHint.splitOldAutoHint(autoUnlocked: game.isAutoUnlocked, autoBattle: autoBattle)
                if !game.isAutoUnlocked { autoBattle = false }
                game.autoBattle = autoBattle
                game.log("You descend into the dungeon...")
                game.log("Combat begins shortly.")
            }

            // MARK: Every appearance
            // Safe to repeat: refresh the scene and re-attach its callbacks.
            // Put an enemy in front of the player right away. A fresh run used to
            // open on ~4s of "…" before the first fight — dead air in exactly the
            // minute that decides whether a new player sticks around. (No-op if a
            // fight is already in progress.)
            game.immediateSpawn()
            combatScene.updateBackdrop(zoneID: game.currentZone.id, floor: game.sceneryFloor)
            if let enemy = game.currentEnemyType { showFighters(enemy) }
            combatScene.playHeroIdle()

            game.onHeroAttack = {
                combatScene.playHeroAttack()
            }
            game.onHeroHurt = {
                combatScene.playHeroHurt()
                hurtTrigger += 1
            }
            game.onHeroDeath = {
                combatScene.playHeroDeath()
                shakeTrigger += 1
                SoundManager.shared.play("8_bit_defeated")
                Haptics.notify(.error)
            }
            game.onHeroBlock = {
                combatScene.playHeroBlock()
                Haptics.impact(.rigid)
            }
            game.onHeroCrit = { dmg in
                combatScene.showMonsterCritDamage(dmg)
                SoundManager.shared.play("crit")
                Haptics.impact(.heavy)
                shakeTrigger += 1
            }
            game.onHeroHeal = { amt in
                combatScene.showHeroHeal(amt)
                combatScene.playHeroHeal()
            }
            game.onHeroDodge   = {
                combatScene.showDodge()
                SoundManager.shared.play("dodge")
                SoundManager.shared.play("dodged")
            }
            game.onEnemyWindup = {
                combatScene.showTelegraph()
                SoundManager.shared.play("heavy_windup")
                Haptics.notify(.warning)
            }

            game.onMonsterSpawn  = { enemy in
                showFighters(enemy)
                // A boss walking in gets a bass hit, so the moment lands.
                if game.isBossFloor(game.currentFightFloor) { SoundManager.shared.play("boss_arrives") }
            }
            game.onMonsterHurt   = { combatScene.playEnemyHurt() }
            game.onMonsterAttack = { combatScene.playEnemyAttack() }
            game.onMonsterDeath  = {
                if game.isBossFloor(game.currentFightFloor) { startBossFall() } else { combatScene.playEnemyDeath() }
            }

            game.onHeroDamageTaken    = { dmg  in combatScene.showHeroDamage(dmg) }
            game.onMonsterDamageTaken = { dmg  in combatScene.showMonsterDamage(dmg) }
            game.onGoldEarned         = { gold in combatScene.showGoldReward(gold) }
        }
        .onChange(of: game.pendingBossVictory != nil) { _, hasVictory in
            if hasVictory {
                justBeatBoss = true
                if !isBossFalling { celebrateBoss() }
            }
        }
        .onChange(of: game.pendingZoneUnlock != nil) { _, hasUnlock in
            if hasUnlock, !isBossFalling { Haptics.notify(.success) }
        }
        .onChange(of: game.pendingDrop?.id) { _, newID in
            // A boss's loot waits until the boss is done dying (endBossFall).
            if newID != nil, !isBossFalling { announceDrop() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
            // Save state on any inactivity (phone calls, banners, etc.) for crash safety.
            game.save()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
            // Record that we truly entered background so the foreground handler can
            // distinguish a real background session from a brief interruption.
            didEnterBackground = true
            // Where did this session end? (FTUE: how far does a first session get?)
            Analytics.sessionEnded(floor: game.currentFloor, deepestEver: game.deepestFloorEver,
                                   tutorialStep: String(describing: TutorialStep(rawValue: tutorialStepRaw) ?? .done))
            scheduleAwayNotification()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            NotificationManager.shared.cancelPendingNotifications()
            // A boss mid-fall: after a real absence, wrap it up before the away
            // progress moves the hero on. After a passing banner, let it play;
            // refreshing the scene below would stand the boss back up.
            if isBossFalling {
                guard didEnterBackground else { return }
                endBossFall()
            }
            // Only run offline simulation when returning from a true background session.
            if didEnterBackground {
                didEnterBackground = false
                if let summary = game.handleForeground() {
                    offlineSummary = summary
                }
            }
            combatScene.updateBackdrop(zoneID: game.currentZone.id, floor: game.sceneryFloor)
            if let enemy = game.currentEnemyType { showFighters(enemy) }
            combatScene.playHeroIdle()
        }
        .onChange(of: offlineSummary?.deaths ?? 0) { _, deaths in
            // Hero died while away → check whether iOS can still be asked.
            guard deaths > 0 else { offerNotificationAsk = false; return }
            Task {
                offerNotificationAsk = await NotificationManager.shared.canAskForPermission()
                if offerNotificationAsk { Analytics.notificationAskShown(source: "offline_death") }
            }
        }
        .onChange(of: tutorialStepRaw) { _, raw in
            // Tutorial funnel: log each hint step as it's reached. "done" is
            // skipped — finishTutorial() already sends tutorial_completed, and
            // returning players jump straight to done without seeing any step.
            guard let step = TutorialStep(rawValue: raw), step != .done else { return }
            Analytics.tutorialStepReached(String(describing: step))
        }
        .onChange(of: game.pendingRestSite) { _, isUp in
            // The first camp was just resolved (Rest or Descend): the
            // tutorial is done, and now is a fair moment to ask for permissions.
            if !isUp && tutorialStepRaw == TutorialStep.firstCamp.rawValue {
                finishTutorial()
            }
        }
        .onChange(of: game.canUseAbility) { wasReady, isReady in
            // A soft ping when the class ability comes off cooldown mid-fight.
            if !wasReady && isReady && game.canTap { SoundManager.shared.play("ability_ready") }
        }
        .onChange(of: autoBattle) { _, newValue in
            game.autoBattle = newValue   // keep the model's live flag in sync with the toggle
            if newValue { finishHint(.autoBattle, byAction: true) }
        }
        // New weapon or armor: the hero puts it on right away.
        .onChange(of: game.heroLook) { _, look in combatScene.dressHero(look) }
        .onChange(of: game.currentFloor) { _, floor in
            advanceTutorial(forFloor: floor)
            // Save every floor, so a crash costs one fight instead of the whole
            // session. By the time SwiftUI calls this, the kill is completely
            // settled (gold, loot, greed, camp), and the tutorial line above has
            // had its say too, so the save never catches a half-finished floor.
            game.save()
            isFading = true
            // One floor deeper in the same zone, the hero simply walks on. A new zone
            // is a different place and a camp is a stop, so both still fade out
            // and back in. So does Reduce Motion: a scrolling screen is exactly
            // the kind of movement that setting is there to avoid.
            if game.currentZone.id == combatScene.currentZoneID, floor == combatScene.currentFloor + 1,
               !game.pendingRestSite, !reduceMotion {
                Task {
                    // Let the killing blow land and the enemy fall first.
                    try? await Task.sleep(for: .seconds(combatScene.killSettleTime))
                    let walk = combatScene.walkToNextEnemy(floor: floor) { game.immediateSpawn() }
                    try? await Task.sleep(for: .seconds(walk))
                    isFading = false
                }
                return
            }
            // The boss needs the stage a moment longer. endBossFall() fades.
            if !isBossFalling { fadeToNextFloor() }
        }
        // Foreground death always shows the revive/restart overlay now — even with
        // Undying Will — so the Second Wind ad and the at-risk gold aren't skipped.
        // Auto-restart applies only to offline farming (see simulateOffline).
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(game.tickInterval))
                // Combat ticks only on the battle screen with nothing blocking:
                // paused during transitions, the rest decision, and whenever a
                // menu/sheet is open so the player has time to manage. In manual
                // mode the tick only handles regen/spawn; taps drive the fight.
                //
                // Also paused while a floor event card waits for an answer and
                // while an ad is playing. Before 2026-12-18 neither was checked:
                // on AUTO the hero kept fighting behind event cards (one test run
                // went from floor 1 to 11 with a Sealed Chest still on screen)
                // and behind ad videos, where they could die mid-ad.
                let menuOpen = selectedTab != .battle || showStore || showSettings || showEffects
                //
                // And while the "while you were away" card is up (2026-12-24):
                // on AUTO the hero climbed from floor 36 to 41 behind it,
                // boss included, and could just as easily have died there.
                let waitingOnPlayer = game.pendingFloorEvent != nil || adManager.isShowingAd
                    || offlineSummary != nil || game.farewell != nil
                    // The ad consent form or the tracking question is up.
                    || adManager.isAskingPlayer
                if !isFading && !game.pendingRestSite && !game.isHordeInTheWay && !menuOpen && !waitingOnPlayer {
                    game.tick()
                }
            }
        }
    }

    /// Fades the dungeon out and back in on the next floor.
    private func fadeToNextFloor() {
        withAnimation(.easeOut(duration: 0.45)) { spriteOpacity = 0 }
        Task {
            try? await Task.sleep(for: .milliseconds(600))
            game.immediateSpawn()
            combatScene.updateBackdrop(zoneID: game.currentZone.id, floor: game.sceneryFloor)
            combatScene.playHeroIdle()
            withAnimation(.easeIn(duration: 0.45)) { spriteOpacity = 1 }
            try? await Task.sleep(for: .milliseconds(450))
            isFading = false
        }
    }

    // MARK: - A boss falls

    /// Plays the boss's death and keeps ZONE CLEARED waiting until it's done.
    ///
    /// The scene only draws. The clock is here, in a plain Task, so even a scene
    /// that isn't being drawn can't leave the player stuck without the screens
    /// that come next.
    private func startBossFall() {
        isBossFalling = true
        skipGuard = MashGuard()
        // Asked directly: this runs from a callback made when the screen first
        // appeared, so the @Environment value in it could be out of date.
        let calm = UIAccessibility.isReduceMotionEnabled
        // The Keeper has just fallen: this one gets its own way of leaving.
        let timing = combatScene.playBossDeath(calm: calm, farewell: game.isEndingPending ? .release : nil)
        bossFall = Task {
            try? await Task.sleep(for: .seconds(timing.impact))
            guard !Task.isCancelled else { return }
            Haptics.impact(.heavy)
            shakeTrigger += 1   // ArenaSceneView holds still with Reduce Motion
            try? await Task.sleep(for: .seconds(timing.crumble - timing.impact))
            guard !Task.isCancelled else { return }
            Haptics.impact(.medium)
            try? await Task.sleep(for: .seconds(timing.end - timing.crumble))
            guard !Task.isCancelled else { return }
            endBossFall()
        }
    }

    /// The death is over, or the player skipped it: on with the celebration.
    private func endBossFall() {
        guard isBossFalling else { return }
        bossFall?.cancel()
        bossFall = nil
        combatScene.endBossDeath()
        isBossFalling = false
        celebrateBoss()
        // After the Keeper there's no next floor to fade to, only the ending.
        guard !game.isEndingPending else { return }
        if game.pendingDrop != nil { announceDrop() }
        fadeToNextFloor()
    }

    /// ONE MORE FLOOR: past the ending and on into Endless. The floor number
    /// stays the same (it only stops being the last), so the usual "new floor"
    /// fade doesn't run by itself.
    private func descendIntoEndless() {
        isFading = true
        game.continueIntoEndless()
        fadeToNextFloor()
    }

    private func celebrateBoss() {
        SoundManager.shared.play("8_bit_positive_long")
        Haptics.notify(.success)
    }

    /// The sound and buzz of new loot. They scale with rarity, so a Legendary
    /// *feels* different in the hand before you've even read the banner.
    private func announceDrop() {
        guard let rarity = game.pendingDrop?.rarity else { return }
        // Rare and up get the sparkly sound, matching the bigger reveal.
        SoundManager.shared.play(rarity == .common || rarity == .uncommon ? "loot" : "loot_rare")
        switch rarity {
        case .common:          Haptics.impact(.light)
        case .uncommon:        Haptics.impact(.medium)
        case .rare:            Haptics.impact(.heavy)
        case .epic, .legendary: Haptics.notify(.success)
        }
    }

    // MARK: - Body pieces
    //
    // Split out of `body` so the Swift type checker can cope: one giant
    // ZStack with every overlay inline got too big to type-check in time.

    /// The battle screen plus the tab bar under it (and the Store / Settings sheets).
    private func battleColumn(hasBottomBar: Bool) -> some View {
        VStack(spacing: 0) {
            // The battle screen now owns its own floating header (floor,
            // currencies, controls) so the dungeon art can run full-bleed
            // underneath it. GameView just hands it the controls it needs.
            BattleTabView(game: game,
                          combatScene: combatScene,
                          spriteOpacity: spriteOpacity,
                          autoBattle: $autoBattle,
                          onSettings: { showSettings = true },
                          onStore: { showStore = true },
                          onEffects: { showEffects = true },
                          shakeTrigger: shakeTrigger,
                          hurtTrigger: hurtTrigger,
                          tutorialStepRaw: $tutorialStepRaw,
                          hint: currentHint,
                          canOfferNotifications: canOfferHintNotifications,
                          onHintGotIt: { finishHint($0, byAction: false) },
                          onHintAction: handleHintAction,
                          onRest: {
                              game.rest()
                              finishHint(.lowHealth, byAction: true)
                          })
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            if hasBottomBar { tabBar(rail: nil) }
        }
        // A pop-up dims this screen and catches every touch, but VoiceOver
        // doesn't go by touch: it could still swipe to STRIKE behind the camp
        // card and press it. Hiding the screen leaves only the pop-up to find.
        .accessibilityHidden(isAnyFullScreenOverlayActive)
        .sheet(isPresented: $showStore) {
            StoreSheetView()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .presentationSizing(.form)
        }
        .sheet(isPresented: $showEffects) {
            ActiveEffectsListView(effects: game.activeEffects)
                .presentationDetents([.custom(EffectsListDetent.self)])
                .presentationDragIndicator(.visible)
                .presentationBackground(Theme.Palette.abyss)
                .presentationSizing(.form)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .presentationSizing(.form)
        }
    }

    private func tabBar(rail: TabRail?) -> some View {
        CustomGameTabBar(selectedTab: $selectedTab,
                         hasClaimableQuest: game.hasClaimableQuest,
                         highlightHero: currentHint == .spendGold,
                         rail: rail)
    }

    /// Full-screen overlays in strict priority order — only one is ever shown at a time.
    @ViewBuilder
    private var fullScreenOverlays: some View {
        // Full-screen overlays in strict priority order — only one is ever shown at a time
        if isBossFalling {
            // Nothing to see here: just a sheet of glass over the whole screen,
            // so a tap skips the death and never reaches the buttons under it.
            Color.clear
                .contentShape(Rectangle())
                .ignoresSafeArea()
                .onTapGesture { if skipGuard.isDeliberate() { endBossFall() } }
                .accessibilityElement()
                .accessibilityLabel("The boss falls")
                .accessibilityHint("Skips to your rewards")
                .accessibilityAddTraits(.isButton)
        } else if game.isEndingPending {
            EndingOverlay(hero: game.character.wearing(game.heroLook),
                          finishedIDs: game.journeyRecord.finishedHeroIDs,
                          looks: game.journeyRecord.looks,
                          falls: game.knownFalls,
                          shards: game.prestigeShardValue(),
                          onNextHero: { onChangeCharacter(game) },
                          onEndless: descendIntoEndless)
        } else if let leaving = game.farewell {
            FarewellOverlay(leaving: leaving) { game.farewell = nil }
        } else if let victory = game.pendingBossVictory {
            BossVictoryOverlay(victory: victory) { game.dismissBossVictory() }
        } else if let zone = game.pendingZoneUnlock {
            ZoneUnlockOverlay(zone: zone) { game.dismissZoneUnlock() }
        } else if game.isGameOver {
            GameOverOverlay(
                game: game,
                adManager: adManager,
                onRevive: {
                    game.revive()
                    game.save()
                    combatScene.playHeroIdle()
                    combatScene.playEnemyIdle()
                },
                onRestart: {
                    game.restart()
                    combatScene.playHeroIdle()
                    combatScene.playEnemyIdle()
                },
                onUpgrade: {
                    // "Get stronger" from the game-over card: restart the
                    // run, then land straight on the upgrades they can buy.
                    game.restart()
                    combatScene.playHeroIdle()
                    combatScene.playEnemyIdle()
                    openHeroUpgrades()
                }
            )
        } else if let summary = offlineSummary {
            OfflineSummaryView(
                summary: summary,
                adManager: adManager,
                offerNotifications: offerNotificationAsk,
                onEnableNotifications: { NotificationManager.shared.requestPermission() },
                crateWaiting: game.canClaimSupplyCrate && tutorialStepRaw == TutorialStep.done.rawValue,
                onDoubleGold: { game.gold += summary.goldEarned },
                onDismiss: { offlineSummary = nil }
            )
        } else if game.pendingRestSite {
            // The camp covers the battle, so VoiceOver shouldn't find the STRIKE
            // button and a second REST behind it.
            RestCampView(game: game, adManager: adManager)
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(.isModal)
                .transition(.opacity)
        } else if let event = game.pendingFloorEvent {
            ZStack {
                Color.black.opacity(0.55)
                    .ignoresSafeArea()
                VStack {
                    Spacer()
                    FloorEventCardView(game: game, event: event)
                    Spacer()
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            .animation(.spring(response: 0.5, dampingFraction: 0.8), value: event.id)
        } else if game.isHordeWaiting && !isFading {
            // Waits for the walk to the next floor to finish.
            ZStack {
                Color.black.opacity(0.55).ignoresSafeArea()
                HordeCardView(game: game, isAuto: autoBattle)
            }
            .transition(.opacity)
        } else if game.horde != nil {
            // The whole screen, until the hero leaves or falls.
            HordeView(game: game)
                .transition(.opacity)
        } else if let outcome = game.hordeOutcome {
            ZStack {
                Color.black.opacity(0.75).ignoresSafeArea()
                HordeResultView(outcome: outcome, zoneName: game.currentZone.name) { game.dismissHordeOutcome() }
            }
            .transition(.opacity)
        }
    }

    // MARK: - Tutorial

    /// Floor-driven tutorial beats (first run only):
    ///   floor 2 → GREED hint · floor 3 → AT RISK hint + a guaranteed drop ·
    ///   floor 5 → a scripted early camp, so the Rest / Descend decision shows
    ///   up in the first minute or two instead of at floor 10.
    private func advanceTutorial(forFloor floor: Int) {
        guard let step = TutorialStep(rawValue: tutorialStepRaw), step != .done else { return }

        if step == .strike && floor >= 2 {
            tutorialStepRaw = TutorialStep.greed.rawValue
        }
        if floor >= TutorialStep.guaranteedDropFloor && !tutorialDropGiven {
            tutorialDropGiven = true
            game.grantTutorialDrop()
        }
        if floor >= TutorialStep.guaranteedDropFloor && tutorialStepRaw == TutorialStep.greed.rawValue {
            tutorialStepRaw = TutorialStep.atRisk.rawValue
        }
        if floor >= TutorialStep.firstCampFloor && tutorialStepRaw < TutorialStep.firstCamp.rawValue {
            tutorialStepRaw = TutorialStep.firstCamp.rawValue
            game.pendingRestSite = true
        }
    }

    private func finishTutorial() {
        tutorialStepRaw = TutorialStep.done.rawValue
        // Ad consent / tracking can start now (GameViewController listens).
        // Notifications are asked later, when they obviously help: the first
        // time the player comes back to a hero who died while they were away.
        NotificationCenter.default.post(name: .tutorialFinished, object: nil)
        Analytics.tutorialCompleted()
    }

    // MARK: - Hints

    /// Invisible view that carries the hint + Game Center observers. They live
    /// here (attached as a background) rather than on `body`'s modifier chain,
    /// which had grown too long for the Swift type checker.
    private var retentionObservers: some View {
        Color.clear
            .onChange(of: musicCue, initial: true) { _, cue in MusicPlayer.shared.playRun(cue) }
            .task(id: isCampInFront) { await askForReviewAfterBoss() }
            .onChange(of: game.hordeDrums) { _, floorsLeft in
                // Two beats on every floor of the warning.
                guard floorsLeft != nil else { return }
                Task {
                    for _ in 0..<2 {
                        SoundManager.shared.play("horde_drum")
                        Haptics.impact(.heavy)
                        try? await Task.sleep(for: .milliseconds(420))
                    }
                }
            }
            .onChange(of: game.abilityCooldownRemaining > 0) { _, cooling in
                // The ability was just used: the ABILITY hint has done its job.
                if cooling { finishHint(.ability, byAction: true) }
            }
            .onChange(of: game.incomingHeavy) { wasHeavy, isHeavy in
                // The first heavy after the tutorial was just answered (dodged or
                // struck through), so the DODGE hint is learned.
                if wasHeavy && !isHeavy && tutorialStepRaw == TutorialStep.done.rawValue {
                    finishHint(.dodge, byAction: true)
                }
            }
            .onChange(of: game.hasBoughtAnyUpgrade) { _, bought in
                if bought { finishHint(.spendGold, byAction: true) }
            }
            .onChange(of: currentHint) { _, hint in
                if let hint { shownHints.insert(hint) }
                // AUTO just opened: a small fanfare to go with the bubble.
                if hint == .autoBattle {
                    SoundManager.shared.play("ui_confirm")
                    Haptics.notify(.success)
                }
                // The hint about climbing while away may offer NOTIFY ME, but only
                // while iOS's one-time dialog is still available (same rule as the
                // offline-summary ask).
                guard hint == .awayClimb else { return }
                Task {
                    canOfferHintNotifications = await NotificationManager.shared.canAskForPermission()
                    if canOfferHintNotifications { Analytics.notificationAskShown(source: "away_hint") }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .gameCenterAuthenticated)) { _ in
                // Catch up on achievements earned before sign-in (see syncGameCenter).
                game.syncGameCenter()
            }
    }

    // MARK: - Music

    /// What this moment sounds like (RunMusic.swift decides). SwiftUI works it out
    /// again whenever the game changes, and MusicPlayer only hears about real changes.
    private var musicCue: RunMusic.Cue? {
        let menuOpen = selectedTab != .battle || showStore || showSettings
        let isResting = menuOpen || game.pendingRestSite || game.isGameOver
            || game.hordeOutcome != nil || offlineSummary != nil
            || game.isEndingPending || game.farewell != nil
        // A falling boss keeps its tune, turned down. The game has already moved on
        // by then: the next floor is set and the camp is waiting behind the scenes.
        return RunMusic.cue(zoneID: game.currentZone.id,
                            isBossFloor: isBossFalling || game.isBossFloor(game.currentFloor),
                            isStampede: game.horde != nil,
                            isResting: isResting && !isBossFalling,
                            isBigMoment: isBossFalling || game.pendingBossVictory != nil
                                || game.isEndingPending || game.farewell != nil,
                            isAdPlaying: adManager.isShowingAd)
    }

    // MARK: - Review prompt

    /// True when the camp card is what the player is actually looking at, not
    /// just waiting its turn behind the boss-victory or new-zone screens.
    /// (Same order as `fullScreenOverlays`.)
    private var isCampInFront: Bool {
        game.pendingRestSite
            && game.pendingBossVictory == nil
            && game.pendingZoneUnlock == nil
            && !game.isGameOver
            && offlineSummary == nil
    }

    /// Asks for an App Store review at the camp right after a boss win.
    ///
    /// Why at camp and not on the victory screen: that screen closes itself
    /// after 4 seconds, and the dialog would cover the celebration. At camp the
    /// game loop is paused until the player chooses, so on AUTO the hero can't
    /// die behind Apple's dialog.
    ///
    /// `.task(id:)` cancels this if the player leaves camp during the short
    /// wait, so the dialog never pops up mid-fight.
    private func askForReviewAfterBoss() async {
        guard isCampInFront, justBeatBoss else { return }
        // Let the camp card finish sliding in first.
        try? await Task.sleep(for: .seconds(1))
        guard !Task.isCancelled else { return }
        justBeatBoss = false   // this win has had its chance
        guard !adManager.isShowingAd, ReviewPrompt.shouldAsk() else { return }
        ReviewPrompt.markAsked()
        Analytics.reviewRequested(floor: game.currentFloor)
        requestReview()
    }

    /// The one-time hint to show right now (Onboarding/Hints.swift decides).
    private var currentHint: GameHint? {
        GameHint.current(
            tutorialDone: tutorialStepRaw == TutorialStep.done.rawValue,
            seen: hintSeen,
            incomingHeavy: game.incomingHeavy,
            // Calm, visible battle screen only: no overlay, sheet, or fade.
            canTap: game.canTap && !isFading && selectedTab == .battle
                && !isAnyFullScreenOverlayActive && game.pendingDrop == nil,
            autoBattle: autoBattle,
            heroHpFraction: Double(game.heroHp) / Double(max(1, game.heroMaxHp)),
            canAffordUpgrade: game.canAffordAnyUpgrade,
            hasBoughtUpgrade: game.hasBoughtAnyUpgrade,
            abilityReady: game.canUseAbility,
            hasFallenBefore: game.hasFallenBefore,
            autoUnlocked: game.isAutoUnlocked)
    }

    private func hintSeen(_ hint: GameHint) -> Bool {
        switch hint {
        case .dodge:      return hintDodgeSeen
        case .lowHealth:  return hintLowHealthSeen
        case .spendGold:  return hintSpendGoldSeen
        case .ability:    return hintAbilitySeen
        case .autoBattle: return hintAutoSeen
        case .awayClimb:  return hintAwaySeen
        }
    }

    /// Finish a hint for good. Safe to call for one already finished.
    private func finishHint(_ hint: GameHint, byAction: Bool) {
        // Logs once and writes UserDefaults. A hint can be "learned" before it
        // was ever shown (e.g. the ability used during the tutorial).
        hint.finish(byAction: byAction, wasShown: shownHints.contains(hint))
        switch hint {
        case .dodge:      hintDodgeSeen     = true
        case .lowHealth:  hintLowHealthSeen = true
        case .spendGold:  hintSpendGoldSeen = true
        case .ability:    hintAbilitySeen   = true
        case .autoBattle: hintAutoSeen      = true
        case .awayClimb:  hintAwaySeen      = true
        }
    }

    /// A hint's extra button.
    private func handleHintAction(_ hint: GameHint) {
        switch hint {
        case .spendGold:
            // Doesn't finish the hint: buying the upgrade does. If they back
            // out without buying, the bubble and HERO glow are still there.
            openHeroUpgrades()
        case .awayClimb:
            canOfferHintNotifications = false
            NotificationManager.shared.requestPermission()
        default:
            break
        }
    }

    /// Open the Hero tab on its UPGRADES page.
    private func openHeroUpgrades() {
        heroTabPage = .upgrades
        selectedTab = .hero
    }

    // MARK: - Away notifications

    /// Schedule what this trip to the background needs.
    ///
    /// At most one hero alert, the news:
    ///   • the hero is predicted to die while away → "fell in the dungeon"
    ///   • they'll reach THE LAST FLOOR → "the last door", where they wait
    ///   • otherwise → the "camp report" when the offline window runs out.
    /// (None on the game-over screen, because nothing is happening offline.)
    ///
    /// Then, only for players who said yes to them, the reminders for the days
    /// after (AwayReminders.swift). Nothing at all when notifications are
    /// switched off in Settings.
    private func scheduleAwayNotification() {
        // Start clean, so an alert from an earlier trip can't linger.
        NotificationManager.shared.cancelPendingNotifications()
        guard notificationsEnabled else { return }

        let name = game.character.name
        let now = Date()
        // News that breaks at night waits for the morning.
        func held(_ seconds: Double) -> Date {
            AwayReminders.heldUntilMorning(now.addingTimeInterval(seconds))
        }
        var alertAt: Date?
        switch game.isGameOver ? nil : game.awayForecast() {
        case .falls(let seconds):
            // For everyone. Remove Ads owners used to be skipped here, as if
            // they got a free revive while away. They don't: their Second Wind
            // waits on the game-over screen like anyone else's.
            let date = held(seconds)
            NotificationManager.shared.scheduleDeathNotification(in: date.timeIntervalSince(now), characterName: name)
            alertAt = date
        case .reachesLastDoor(let seconds):
            let date = held(seconds)
            NotificationManager.shared.scheduleLastDoor(in: date.timeIntervalSince(now), characterName: name)
            alertAt = date
        case .keepsClimbing:
            let climbed = DungeonGame.offlineCapSeconds
            let date = held(climbed)
            NotificationManager.shared.scheduleCampReport(in: date.timeIntervalSince(now), climbed: climbed, characterName: name)
            alertAt = date
        case nil:
            break   // nothing is happening out there
        }

        guard remindersOptedIn else { return }
        NotificationManager.shared.scheduleReminders(AwayReminders.plan(leavingAt: now, heroAlertAt: alertAt))
    }

    // True whenever any full-screen overlay is displayed, so the item drop banner stays hidden
    private var isAnyFullScreenOverlayActive: Bool {
        isBossFalling ||
        game.isEndingPending ||
        game.farewell != nil ||
        game.pendingBossVictory != nil ||
        game.pendingZoneUnlock != nil ||
        game.isGameOver ||
        offlineSummary != nil ||
        game.pendingRestSite ||
        game.pendingFloorEvent != nil ||
        game.isHordeInTheWay
    }

    private var showSheet: Binding<Bool> {
        Binding(
            get: { selectedTab != .battle },
            set: { if !$0 { selectedTab = .battle } }
        )
    }

    @ViewBuilder
    private var sheetContent: some View {
        switch selectedTab {
        case .hero:
            HeroTabView(game: game)
        case .prestige:
            PrestigeTabView(game: game, combatScene: combatScene,
                            onChangeCharacter: { onChangeCharacter(game) },
                            onRetired: { selectedTab = .battle })   // the goodbye is on the battle screen
        case .quests:
            QuestsTabView(game: game)
        case .battle:
            EmptyView()
        }
    }
}
