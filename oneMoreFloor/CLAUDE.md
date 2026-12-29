# Claude Code Context — oneMoreFloor

## About the Developer

**Name:** Josh  
**Background:** QA Engineer with iOS UI test experience (Swift, Java, Appium). Self-taught on the Swift/SwiftUI development side — no formal training. Understands coding fundamentals (OOP, inheritance, basic data flow) but benefits from explanations of *why* decisions are made, not just *what* the code does.  
**Role:** Solo technical driver of a three-person LLC building polished iOS apps, with Android planned for the future.

## How to Work with Josh

- **Teach while you build.** Explain reasoning and patterns, especially when something is non-obvious. Frame explanations using concepts Josh already knows (QA, testing, OOP basics).
- **Present options, but give a clear recommendation** with your reasoning. Don't just list trade-offs and leave it open.
- **Be direct.** Josh is engaged and results-oriented — don't pad responses.
- **Comments in code are expected.** Every file should have organized comments (use `// MARK: -` sections in Swift). No scattered one-liners everywhere; no completely uncommented files either.
- **Keep it simple.** Prefer readable, inferrable code over clever abstractions. If something needs three similar lines instead of a helper, write the three lines.
- **No over-engineering.** Don't add features, fallbacks, or abstractions beyond what was asked for.

## Project Overview

**oneMoreFloor** is an idle/auto-battle dungeon crawler for iOS.

- **Language:** Swift / SwiftUI
- **Game engine:** SpriteKit (for combat animations in `SoldierAnimationScene.swift`)
- **Architecture:** `DungeonGame` is the central game state model. `ContentView.swift` is the root router; `Screens/GameView.swift` owns the UI and drives the game loop via a SwiftUI `.task` that calls `game.tick()` on a timer interval. Views are split by area under `Screens/`, `Battle/`, `Overlays/`, `HUD/`, `Navigation/`, `Tabs/`.
- **Design system:** `Theme/Theme.swift` holds the palette, fonts, `.gamePanel()`, `ChunkyButtonStyle`, and `GameBar`. Fonts: `display` / `number` are the Jersey 10 pixel font (bundled in `Theme/Fonts/`); `label` / `body` are rounded system text for anything players read at length. Use these tokens instead of raw `Color(red:…)` / `.monospaced` fonts in new or touched views. For switching between pages of one screen, use `PageSwitcher` (`Theme/PageSwitcher.swift`; the page enum conforms to `SwitcherPage`) instead of a stock segmented `Picker`.
- **Orientation:** iPhones are portrait only, except the foldable iPhone Duo. Unfolded and sideways, the fight takes the left half; the HUD and buttons take the right half, where the next enemy stands watching and talking (`Battle/WaitingEnemy.swift`). It's an easter egg: only that pose shows it. Closed and sideways, it fills the outer screen with the same top-to-bottom layout and a compact HUD (`isCompactHUD`, `isFoldedSideways`). Bottles of slain enemies (`Bottle/`) are hidden since 2.1.0: kills still fill them in the save, but no screen shows them. The code goes after the release, except `DuoDevice.swift` and `DuoFoldedFit.swift`, which run the Duo layouts. Never use the hinge as a game mechanic. Info.plist lists landscape for the Duo's sake; `AppDelegate` and `GameViewController` hold every other iPhone to portrait. The open Duo also turns upside down, thanks to `UIRequiresFullScreen~iphone` in Info.plist; iOS doesn't allow it on the closed one. A sideways battle layout was built and rejected; read OVERHAUL.md 3h before proposing one.
- **iPad:** every screen fills the whole iPad. A few rules keep phone-designed layouts from stretching badly:
  - Pop-up cards (floor events, game over, horde results…) get `.overlayCardWidth()` (`Theme.swift`) after `.gamePanel(...)`, so they stay card-sized.
  - Sheets get `.presentationSizing(.form)`: a centered card on iPad, no effect on iPhone.
  - The SpriteKit scenes cap their `world` scale (`maxWorldScale`), so sprites don't grow with the screen width.
  - `IPadTopInset` (`ContentView.swift`) adds top headroom, since an iPad with the status bar hidden has no top safe area.
  - The title screen (`TitleBackdrop`) sizes its scenery, Knight and logo from the screen's height, so wide screens simply see more of the landscape. The land never moves; twelve cloud bands do, fastest at the top. It shows one button: CONTINUE with a save, NEW HERO without one. Its art comes from `Tools/backdrops/title_*.py`, run by the same `build.py`.
- **Monetization:** Google Mobile Ads, UMP (consent), StoreKit (IAP via `StoreManager`)
- **Analytics:** PostHog (`AnalyticsManager`). Never starts in the EU, UK, Norway, Iceland, Liechtenstein or Switzerland (`StatisticsRegion`); send events only through `Analytics`, which knows when it's off
- **Persistence:** Custom JSON save/load in `DungeonGame`. `GameView` saves on every floor change and whenever the app goes inactive, so a crash loses at most one fight.

## Key Patterns to Know

- The game loop runs in a `.task` on `GameView`, calling `game.tick()` every `game.tickInterval` seconds. The `isFading` flag pauses ticks during floor transition animations. Ticks also pause for the rest site, a horde (card, fight and result), an open floor event card, the offline summary, menus/sheets, while any ad plays (`AdManager.isShowingAd`), and while the ad consent form or tracking prompt is up (`AdManager.isAskingPlayer`).
- `GameView.onAppear` fires again every time a full-screen ad closes. Anything that must happen once per launch (loading the save, offline catch-up, debug launch arguments) goes inside its `didRunLaunchSetup` block, never loose in `onAppear`.
- Ads: ask `AdManager.shared.isReady(.placement)` and call `show(.placement) { reward }`. A new ad spot is a new `AdPlacement` case plus its slot and ad unit ID in `AdManager.swift`.
- Tests that create a `DungeonGame` pass `defaults: scratchDefaults()` (`oneMoreFloorTests/ScratchDefaults.swift`), so they never share or wipe the real save.
- Scenery: `ParallaxBackdrop.swift` draws nine layers per level and nine more for its boss room, picked by level id and floor *within* the level (never the exact floor number, so levels can repeat). It holds still during fights and scrolls only when the hero walks to the next floor (`CombatScene.walkToNextEnemy`). A new level, a rest site, any jump that isn't one floor deeper, and Reduce Motion all fade instead. The art is generated by `Tools/backdrops/build.py`; change the scripts, not the PNGs.
- Title opening: `TitleShow` (`Screens/TitlePrologue.swift`) walks through the cues in `Prologue` in time with `MusicPlayer`; views only read its `clock`. The music is 240 BPM, so one bar is one second and every cue sits on a quarter second. Move a drum hit in `Tools/title_music/theme.c` and its cue has to move too. The prologue plays on every launch and again after 15 idle seconds, so launch with `-debugSkipPrologue YES` when a test, recording or simulator check needs the button at once.
- Music during a run: `RunMusic.cue` picks the tune from what's on screen (`GameView.musicCue`) and `MusicPlayer` blends to it. A new level needs `music_floor_<zone id>` and `music_camp_<zone id>` of identical length (`RunMusicTests`), made by `Tools/run_music`; change the scripts, not the .m4a files.
- Hero art: `Tools/hero_art/build.py` draws every hero sheet; change the scripts, not the PNGs. Each sheet has ten rows, five armor tiers and then five weapon tiers, and `buildFrames` lays one weapon row over one armor row. Scenes get a dressed hero, `hero.wearing(game.heroLook)`, and need no other gear code (`HeroLook.swift`). A new attack must land its blow on the fourth frame. `-debugArmor epic -debugWeapon rare` tries an outfit on.
- The rest stop: `RestCampView` shows the hero by a fire (`RestCampScene`), with the Rest / Descend choice. The game stays paused because `pendingRestSite` only clears once the resting scene ends. `CampArt` has the fire both camps share.
- Hero selection: `HeroCampScene` (SpriteKit) draws the camp, and `CharacterSelectView` lays the names, taps and panel over it. Both place things with `CampLayout`, and the scene asks where the free space is on every frame (`SceneSpot.swift`), so a turn or a fold moves them together. Its hero spots must match `HEROES` in `Tools/backdrops/camp_scene.py`, because the heroes' shadows are painted into the ground.
- App icon: `oneMoreFloor/AppIcon.icon` (Icon Composer format: light, dark, tinted and clear looks) is drawn by `Tools/app_icon/build.py`; change the script, not the PNGs. The Knight in it comes from `Tools/hero_art`, so rerun it after redrawing him.
- Enemies: each one lives in a single level (`DungeonGame.zoneEnemyPools`), and bosses only appear in boss rooms (`zoneBossEnemies`). Stats are in `CharacterClass.swift`; keep each level's average where it is (`LevelRosterTests`). Art made for the game comes from `Tools/enemy_art`; change the scripts, not the PNGs. `-debugEnemy <id>` starts a fight with one. A new enemy also needs its hyped and scared lines in `Battle/NextEnemyDialog.swift` (30 characters at most; `NextEnemyTests` fails without them).
- `CombatScene` (SpriteKit) is driven entirely by callbacks (`onHeroAttack`, `onMonsterSpawn`, etc.) set up in `GameView.onAppear`. The scene has no direct reference to game state.
- Hordes (`Horde/`): `HordeFight` holds the rules with no drawing, `HordeScene` acts out its events, `HordeGame` is everything around the fight. Change numbers in `HordeKnobs` and run `HordeFightTests`, which plays whole hordes. A horde must never cost the player unbanked gold. `-debugHorde <floor>` starts one.
- Boss deaths: `BossDeath.swift` has the looks, `CombatScene.playBossDeath` plays them, and `GameView.isBossFalling` holds back every screen that follows. A new screen after a boss must wait for it too. A new boss gets its own `BossFarewell` case there.
- `isGameOver` must be reset to `false` on any path that restarts the run (prestige, revive, restart).
- Prestige (Endless only) resets the current run but preserves `soulShards`, `prestigeUpgrades`, `equippedItems`, and `deepestFloorEver`.
- Journeys and Endless (`Journey/`): a journey is 70 floors, then THE LAST FLOOR, which is floor 71 in code. Never show `currentFloor` to players directly; use `game.floorLabel`. Ask `game.isBossFloor(_:)` rather than the static `isBoss(floor:)`, which doesn't know the Keeper. Finished heroes live in `JourneyRecord`, outside the save. Every journey starts with nothing: gold and gear wait in `vault`, and shard upgrades count only when `usesCarriedPower`. A new shard upgrade must read its level through `shardUpgradeLevel(_:)`, or it leaks into journeys.
- Auto: `game.isAutoUnlocked` (first boss beaten, from `deepestFloorEver`) decides whether the switch works. On Auto, `AutoDockView` replaces STRIKE and the rows above it, so a new control under the fight needs a place in both.
- Teaching happens in two layers: the scripted first-session tutorial (`Onboarding/Tutorial.swift`, `TutorialStep`) and one-time post-tutorial hints (`Onboarding/Hints.swift`, `GameHint`). To teach a new mechanic, add a `GameHint` case with a slot in `GameHint.current`'s priority order rather than a text screen. GameView decides which hint shows and BattleTabView draws it.
- First-session tuning (tutorial drop, first-boss grace) is chosen with `Tools/first_run_sim.py`; rerun it after changing early-game combat numbers.
- Notifications are all local. Hero alerts (`NotificationManager`) are news; the come-back reminders (`AwayReminders`) are promotional in Apple's eyes, so they need their own opt-in and never go out on the hero-alert yes. If a reminder changes, the consent text in `ReminderAskView` must still describe it.
- VoiceOver: a button or number shown only as an icon needs an `.accessibilityLabel` in plain words, and text containing ◈ needs one that says "soul shards". Hide purely decorative images with `.accessibilityHidden(true)`.
