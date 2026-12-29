# oneMoreFloor — The Overhaul

**Status:** Phases 1 & 2 complete & compiling clean (2026-06-22), under active playtest/tuning. Phase 3 (UI overhaul) in progress on `feature/glow-up` (2026-10-29): design system, battle screen, and every main screen/overlay restyled; Settings, Store, raid, onboarding and retention loops are done (see 3c–3e), plus a first-session / day-1 retention pass (3g, 2026-12-11); ASO is still to do. Phase 4 (monetization) not started; some Phase 4 rewarded-ad placements landed early.
**Goal:** Turn a passive idle game into the push-your-luck climber its title promises.

This is the living design + build spec for the overhaul. It is the source of truth — keep it current as we build. When a mechanic changes in code, change it here too.

---

## 1. Why we're doing this

The game isn't doing well across the *entire* App Store funnel at once — few downloads, fast bounce, weak spend. Those three don't fail independently; they fail in a chain:

- A weak core loop → players bounce → no D1/D7 retention.
- No retained players → no ratings, no word of mouth → discovery (ASO) tanks → few downloads.
- No engaged players → nobody to monetize → flat revenue.

So this is **mostly one root cause cascading**, plus a store-listing gate that's independently closed. Fix the root and two of the three symptoms start healing on their own.

### The root cause

There is no *you* in the loop. Combat is a `Task.sleep(tickInterval)` timer that auto-resolves while the player watches a health bar. There is not a single tap, swipe, or decision during a fight. And advancing a floor is an automatic `currentFloor += 1` that happens *to* the player.

The game is called **One More Floor** — but "should I push one more floor?" should be an agonizing decision, and right now it's not a decision at all. **The title promises a tension the game never delivers.** That's what we're fixing.

---

## 2. The vision: push-your-luck + tap combat

Three pillars, layered onto the systems that already exist (combat scene, gold economy, equipment drops, floor events):

1. **Tap to strike** — the enemy is a tap target. Active play is *faster* than idle, which hooks the first session. Idle/offline still works underneath.
2. **The Greed meter** — a multiplier on gold and loot that climbs every floor you clear without resting. The number that makes "one more floor" tempting.
3. **Banked vs. at-risk gold + the Descend/Rest choice** — gold earned this descent is at risk until you bank it. Push deeper for a bigger pot and higher greed, or rest to lock it in and heal. *That's* the gamble.

---

## 3. Core loop design

### 3.1 Tap combat

- Tapping the enemy performs a **hero strike**: deals `heroAtk` damage, can crit at `heroCritChance` (same rules as an auto-attack). Rate-limited only by how fast a human can tap.
- The **auto-attack continues underneath** on the tick timer. So idle still progresses; active tapping just adds extra strikes → faster kills → faster climbing. This is the proven idle-game hook (Tap Titans / Clicker Heroes): *active is better, idle still works.*
- **Crucial rule: taps never trigger enemy retaliation.** The enemy only counter-attacks on the auto-tick. Tapping is pure bonus DPS with no extra incoming damage — that's the reward for engaging.
- **Juice** (mostly already built): each tap fires `onHeroAttack` (animation), the floating damage number, crit display, and sound. Add a haptic tap (we have `HapticsManager`) and a small scale-pop on the enemy node.

This requires splitting the current `doCombatTick()` into two pieces:
- `heroStrike(source:)` — hero damage → monster, crit, kill rewards, floor advance. Called by **both** the auto-tick and a tap.
- `enemyRetaliate()` — block check, damage → hero. Called **only** by the auto-tick, after the auto strike, if the monster survived.

### 3.2 The Greed meter

- A `greedMultiplier` starts at **1.0** at run start and after every rest.
- It rises **+0.1 per floor cleared** without resting. (Tunable. At a 14-floor streak that's ×2.4.)
- Capped at **×5.0** initially (tunable).
- It multiplies **gold earned** and shifts the **loot-rarity table upward** (deeper greedy runs drop better gear).
- Resets to **1.0** on Rest and on death.

### 3.3 Banked vs. at-risk gold, and the Descend/Rest choice

The stake model — the heart of the overhaul:

- Split the single `gold` value into **`bankedGold`** (safe, spendable on upgrades/shop) and **`atRiskGold`** (earned this descent).
- **At-risk gold is NOT spendable** until banked. This is the key tension lever: you must *rest* to actually use what you've earned — but resting forfeits the greed climb. (If this feels too restrictive in playtest, the fallback is to make it spendable but still wiped on death. Flagged as the #1 tuning question.)
- **Rest** (at a rest site, or the always-available "Rest now" button): `atRiskGold → bankedGold`, heal to full, `greedMultiplier → 1.0`.
- **Descend** (push past a rest site): keep climbing. Greed keeps rising, enemies keep getting harder, the at-risk pot keeps growing.
- **Death:** lose all `atRiskGold`, `greedMultiplier → 1.0`, run resets to floor 1 (as today). **Banked gold, soul shards, prestige upgrades, equipment, and `deepestFloorEver` are all safe** — so death stings without erasing long-term progress.

**Rest-site cadence (initial):** a guaranteed rest site after every boss (floors 10, 20, 30, …), plus an always-available "Rest now" button so the player always has agency. Deeper rest sites get rarer to raise the stakes (tunable).

### 3.4 How it integrates with prestige

Prestige is unchanged: soul shards still come from `deepestFloor`, and prestige resets the run. The greed/banking loop sits *inside* a single run — it's the moment-to-moment tension; prestige remains the long arc. They don't conflict.

---

## 4. Phased plan

### Phase 1 — Core loop transplant (the retention fix) — ✅ COMPLETE (compiles clean; needs playtest/tuning)
The smallest change that fixes the dead first session. Ship it, watch D1/D7 move.
- [x] **1a. Refactor:** enemy HP/ATK boss scaling (`EnemyType.scaledHp/scaledAtk`) and the gold reward (`DungeonGame.goldReward`) extracted into single helpers used by live combat, offline sim, and death estimate.
- [x] **1b. Greed multiplier:** `greedMultiplier` (start 1.0, +0.1/floor, cap 5.0) applied in `goldReward` and the loot-rarity roll (`EquipmentDrop … luck:`), shown in the descent bar, persisted (v9).
- [x] **1c. Split combat:** `doCombatTick()` is now `heroStrike()` + `enemyRetaliate()`; the auto-tick calls both, a tap calls only `heroStrike()`.
- [x] **1d. Tap to strike:** a bottom-screen strike pad (`StrikePadView`, in the thumb's resting zone) → `playerTap()` (guarded by `canTap`), with `Haptics.impact(.light)` and an instant enemy squash-pop (`CombatScene.tapFeedback()`). *(Moved off the enemy sprite — reaching the top of a tall phone was an awkward grip.)*
- [x] **1e. Banking:** `gold` (banked/spendable) + `atRiskGold` (this descent); `rest()` / `descendPastRestSite()`; death/restart/prestige forfeit at-risk + reset greed; rest site after every boss; offline auto-banks; persisted (v9, old saves migrate `gold → banked`).
- [x] **1f. Battle-screen UI:** `DescentBarView` (greed meter + at-risk gold + always-available Rest button) and `RestSiteCardView` (the Descend/Rest decision), combat paused while the decision is open.

> Implementation notes for whoever picks this up next: the live combat path (`heroStrike`/`enemyRetaliate`) is separate from the headless offline sim by design. The greed/at-risk model only changes the *live* path plus an auto-rest at the top of `simulateOffline`. The stake model (at-risk gold is unspendable until banked) is **open tuning question #1** below — change it there if playtest says so.

### Phase 2 — Skill & depth — ✅ COMPLETE (compiles clean; needs playtest/tuning)
- [x] **2a. Active abilities.** Each class has one signature ability on a cooldown, leaning into its identity: damage *bursts* (Soldier/Swordsman/Lancer/Archer/Wizard — implemented as N reused `heroStrike()` calls, so each hit crits and can land the kill), heals (Knight Templar / Priest), and the Knight's "Shield Wall" guard (temporary incoming-damage cut). Data on `CharacterClass.signatureAbility`; runtime (`abilityCooldownRemaining`, `activateAbility()`, guard window) in `DungeonGame`; `AbilityButtonView` above the strike pad. *This is also what finally makes the 8 classes play differently, not just start differently.* Cooldowns/hit-counts are first-draft — tune in playtest.
- [x] **2b. Telegraphed enemy attacks + dodge/block.** Some enemy turns are *heavy*: the enemy telegraphs (scale-pulse + ⚠ glyph + warning haptic) over `windUpTicks` ticks, and the strike pad flips into a "TAP TO DODGE!" button in the same thumb spot. Dodge in the window → negated; miss → `heavyAttackMultiplier`× damage. Bosses telegraph more often (`heavyChanceBoss`). All knobs are constants in `DungeonGame`. *Window length/feel is the #1 thing to tune in playtest — at the fastest attack speed the window is tight.*
- [x] **2c. Boss gimmicks.** Each zone's boss has a signature behavior (`BossGimmick`, assigned per zone, foreground-only): **Enrage** (+50% damage below 40% HP), **Shield** (every 4 turns it blunts your strikes to 35% for 3 hits), **Lifesteal** (every 3 turns it regenerates 8% max HP). The active state shows as a badge under the boss's name; all knobs are constants in `DungeonGame`.

**Tap-zone layout principle (2026-06-22):** the bottom of the battle screen is the player's thumb zone — it holds only intended actions (the strike pad, which doubles as the dodge button; the ability button just above it). Status that's tappable-but-incidental (blessings, consumables) was moved up next to the combat status, and the rest-site / floor-event decision cards now appear *centered* instead of sliding up from the bottom. This prevents a rapid tapper from accidentally opening a sheet, burning a consumable, or triggering an ad.

**Combat model — turn-based (2026-06-22):** playtesting showed the real-time auto-tick + tap blend felt disconnected, and combat ran on behind open menus (no time to manage). Foreground combat is now **turn-based**: each tap is the hero's turn (`playerStrike` → `enemyTurn` responds); the timer no longer auto-attacks in manual mode (it only handles regen + spawning). A heavy telegraph becomes a turn-based choice — **Dodge** (negate it, no attack) or **Strike through** (attack but take the hit). An **Auto-battle toggle** in the header re-enables timer-driven turns for hands-off grinding (`tick(auto:)` → `autoTurn`), and *all* ticking pauses whenever a menu/sheet is open. Background stays the offline auto-sim, unchanged. The old real-time dodge window (`windUpTicks`) is gone — turn-based has no twitch timing.

**QoL (2026-06-22):** the Upgrades sheet shows spendable gold up top (the sheet hides the status bar), and drops auto-equip when they out-score the worn piece, gated by a Settings toggle (default on; scores by raw stats, so it can break a matched set — hence the toggle).

**Prestige rework (2026-06-22):** the original 9 prestige upgrades were all old-idle stats; none touched the new mechanics. Added three that do, appended to the array so existing saves keep their by-index levels: **Soul Anchor** (keep 15%/level of the at-risk pot when you fall, applied in `restart()`), **Avarice** (+1/level greed cap via `effectiveGreedCap`), **Adrenaline** (−10%/level ability cooldowns via `abilityCooldownScale`). Also reframed **Undying Will** (auto-restart) to offline-only and **Battle Hardened** (speed) to "auto-battle & offline speed," since neither affects manual turn-based play.

**Fixes (2026-06-22):** the Auto toggle now actually drives combat — auto-battle state moved onto the `@Observable` model (`game.autoBattle`), mirrored from the toggle, because a long-lived `.task` was reading a stale `@AppStorage` snapshot. And foreground death always shows the revive/restart overlay now, even with Undying Will, so auto-restart no longer skips the Second Wind ad or silently dumps the at-risk pot.

**Idle fallback — tried, then removed (2026-06-22):** an idle fallback briefly auto-took turns after 3s of no tap so the screen wouldn't freeze. But it fired regardless of the Auto toggle, so turning Auto *off* still auto-battled — confusing. Removed: the **Auto toggle is now the sole auto-battle control** (off = pure manual, waits for taps; on = hands-off). Idle progress comes from turning Auto on, or backgrounding the app (offline sim). Lesson: one explicit control beats an implicit one that contradicts it.

### Phase 3 — UI overhaul ("the glow-up") + onboarding + the App Store listing

**Diagnosis (2026-10-29):** the systems were good but the game was *dressed like a settings screen*: five equal-weight bordered cards stacked vertically, monospaced system font everywhere, the (good) pixel art squeezed into a 230pt letterbox, a fifth of the screen spent on an empty strike pad, and greed — the game's identity — shown as a 7pt progress bar.

**Principles:**
- **The dungeon is the screen.** Art runs full-bleed; UI floats over it.
- **One design system.** All color/type/panels/buttons/bars come from `Theme/Theme.swift`. No new raw `Color(red:…)` or `.monospaced` in views.
- **Feel it, don't read it.** Greed heats the screen; hits shake and freeze; the pot bounces.
- **Thumb zone rule still holds:** bottom = intended actions only (ability + STRIKE). REST moved to the *top* so mashing can't bank by accident.
- **Healthy loops only:** no guilt streaks, fake-scarcity timers, or selling greed / at-risk gold for real money.

**3a. Foundation — ✅ done**
- [x] Split the 3,645-line `ContentView.swift` into per-screen files: `Screens/`, `Battle/`, `Overlays/`, `HUD/`, `Navigation/`, `Tabs/` (Xcode synchronized folders pick them up automatically). Code moved verbatim; only `GameTab` / `CustomGameTabBar` lost `private`.
- [x] `Theme/Theme.swift`: warm torch-lit palette, `Theme.greedColor(_:)` heat ramp, rounded heavy display type + `.gameShadow()` (hard pixel drop shadow), `.gamePanel()` bevelled stone panels, `ChunkyButtonStyle` (3D press-down buttons), `GameBar` (glossy meter with a lagging "ghost" damage trail).

**3b. Battle screen — ✅ done (needs playtest)**
- [x] Full-bleed arena: `CombatScene` now uses `.resizeFill` + a `world` container (design space 200 wide, scaled to the view width) with the zone backdrop filling the view and its floor band under the fighters' feet. Fixes the crop/zoom a tall view caused with the old `.aspectFill`.
- [x] Floating HUD: `BattleHeaderView` (floor, zone, **personal-best marker** "BEST 14 · 2 to go" / "NEW BEST" once your record is floor 5+), `GreedGaugeView` (flame + heat-colored multiplier + at-risk pot + REST), `VersusBarsView` (fighting-game HP bars draining toward the center).
- [x] Tap-anywhere-to-strike on the open dungeon, plus a chunky STRIKE button beside a square ability button with a draining cooldown shade. Heavy telegraph splits STRIKE into DODGE / STRIKE and disables tap-anywhere (the choice must be deliberate) with a pulsing `HeavyWarningView`.
- [x] Juice: greed heat vignette + embers scale with greed; screen shake on crits/death; red edge flash on hero hurt; crit hit-stop (`CombatScene.hitStop`); outlined heavy damage numbers; pot bounce.

**3c. Screen restyles**
- [x] Title buttons → chunky (gold primary).
- [x] Tab bar → stone/gold theme with glowing selected icon.
- [x] Upgrades → icon tiles per stat, level badges, gold chunky buy buttons.
- [x] Rest site card → pot as the headline number, chunky DESCEND / REST.
- [x] Game over → "YOU FELL / on floor N", pot as headline, chunky Second Wind / Restart.
- [x] **Token migration (pass 2):** every monospaced system font in the app → `Theme.Fonts`; cold blue-grey fills → stone palette (incl. Settings, Store, Raid).
- [x] Character select → atmospheric backdrop, role-colored pedestal glow per hero, equal-height cards.
- [x] Overlays (offline summary, boss victory, zone unlock, item/blessing banners) → `.gamePanel`, chunky buttons, palette tokens.
- [x] Items → gear row pinned to natural height (was ballooning to ~340pt), ghosted gear-art empty slots (the weapon slot's SF Symbol "sword" doesn't exist, so it showed nothing), chunky sell/optimize.
- [x] Quests → display header, themed gold/green progress bars. Prestige → chunky PRESTIGE / RETIRE.
- [x] Floor-event cards → centered glowing icon, category tag, display title, shrine cost line ("Costs 40 · you have 52", red when short), chunky choice buttons. The curse category is labelled **GAMBLE** (they're optional 50/50s, not something that already happened).
- [x] Quests → claimable first / claimed last, icon tile per quest type, gold progress bars, pulsing chunky CLAIM; Daily Champion moved to the top as a bonus card. Fixed: its progress bar always drew full — now claimed / total.
- [x] **Hand-polish (2026-10-30):**
  - Settings and Store dropped their stock navigation bars for a display-font title and `.gamePanel` cards. Settings rows have tinted icon tiles and gold toggles.
  - The Store leads with an honest "Support the game" header, tints each card per product, uses chunky gold price buttons and an OWNED badge, and has a close button.
  - Zone icons moved from Unicode glyphs (▪ ✦ ◆…, which drew a stray black square beside "Entrance") to SF Symbols.
  - `MapView` was dead code (never shown anywhere) and was deleted rather than restyled.
- [x] PRESTIGE now asks for confirmation (it resets the run; Retire already did).
- [x] **Dailies cut from 12 to 3** (2026-10-29): one easy, one medium, one stretch per day (`DungeonGame.questTiers`), chosen deterministically from the date with no repeated quest type. Multi-hour goals (350 kills, 12 bosses, 2,000 gold, floor 40+) were removed from the daily pool. Daily Champion is now "claim all 3" (still 20 ◈). Covered by `oneMoreFloorTests/DailyQuestTests.swift` across every day of 2026. Note: on update day, players mid-day see their list change once (old ids drop out).
- [x] **Pixel font** (2026-10-30): Pixelify Sans (SIL OFL; `Theme/Fonts/`, registered in `UIAppFonts`, license text bundled, credited in Settings) now drives `Theme.Fonts.display` and `.number`: headings, buttons, names and every big number. `label` / `body` stay rounded system text for readability. `Theme.pixelFontScale` (1.12) makes up for the pixel font looking smaller, so existing layouts kept their weight. Some secondary buttons use `label` and so stay rounded (e.g. WATCH AD next to a pixel CONTINUE); switch them to `display` case by case if the mix bothers you.
- [x] **Clearer pixel font** (2026-12-28): Jersey 10 (SIL OFL) replaced Pixelify Sans, whose C/O, G/B and 2/5/S were hard to tell apart (48,620 gold read as 48,680). `Theme.pixelFontScale` is now 1.35, and `.number` uses fixed-width digits so totals don't jitter. Silkscreen (no lowercase) and Press Start 2P (too wide) were tried on the real screens and passed over.
- [x] **Merged Upgrades + Items into one HERO tab** (2026-10-30, `Tabs/HeroTab.swift`): an UPGRADES / GEAR picker over the existing pages, remembered between visits. The tab bar is down to four tabs: HERO · BATTLE · PRESTIGE · QUESTS. The pages lost their own titles, since the picker names them. The Codex button now sits on the GEAR page.
- [ ] Hide Prestige until it unlocks: deliberately not done yet. The Prestige tab also holds the Hall of the Fallen and is where raid shards are spent, so hiding it needs a rule that covers those too.

**3c-raid. Raid glow-up — replaced by hordes (2026-12-28), see 3q**

The three-wave raid launched from camp is gone. Two lessons from it still hold:
- An enemy that comes in a crowd needs a share of its normal stats (raids used 45% HP and 55% ATK). At full stats, the first raid was unwinnable however you played.
- In real time a heavy hits for 1.5×, not the dungeon's 2×. At 2×, players who didn't tap were punished far too hard.

**3d. Onboarding (FTUE) — ✅ done (2026-10-29)**
- [x] The text-wall `IntroCardView` (with its stale "auto-battles on its own" copy) is gone. `Onboarding/Tutorial.swift` drives in-the-moment `CoachBubble`s through a persisted `TutorialStep` (strike → greed → atRisk → campAhead → firstCamp → done): **TAP TO STRIKE** over the STRIKE button the moment an enemy is up; **GREED RISING** under the gauge on floor 2; **GOLD AT RISK** on floor 3 (each advances on GOT IT or by reaching the next beat).
- [x] Scripted first run: a guaranteed drop on floor 3 (`DungeonGame.grantTutorialDrop`; a Rare weapon since the 3g retention pass, it used to be a random boss-tier piece) and an early camp on floor 5 with a one-line explainer of Rest vs Descend (raid + ad buttons hidden). No random floor events until the tutorial is done (one fired on floor 2 on top of the greed hint in testing).
- [x] The first enemy spawns immediately on entering the battle screen (`immediateSpawn` in onAppear) — a fresh run used to open on ~4s of "…".
- [x] UMP consent + ATT (was at launch in `GameViewController`) now wait for the tutorial's first camp (`.tutorialFinished`). Returning players (tutorial done, or saw the old intro) are unaffected. Verified on a clean install: zero prompts until after the first REST.
- [x] **No prompt on the title screen (2026-12-29, Josh).** Returning players who still have to answer consent or tracking are asked a second after CONTINUE or NEW HERO (`.titleDone`), never over the prologue. Ads wait for the answer as before. Players who already answered see nothing, and their ads still load at launch, so the while-you-were-away offer is ready. Game Center signs in after the button too, for everyone: its banner would cover the prologue. Tests: `AdPromptTests`.
- [x] **Ad consent follows Google's rules (2026-12-29).** Ads are only requested once `canRequestAds` allows it; without an answer yet (first launch offline) the check repeats on `AdManager.retryDelay`, and the tracking prompt waits with it. Where Google requires it, Settings has an "Ad Privacy Choices" row that reopens the form, and a new answer replaces the ads already loaded. The fight holds still behind both prompts. The form needs the European message published in AdMob. QA (debug builds): `-debugEurope YES`, `-debugForgetConsent YES`.
- [x] **No statistics in Europe (2026-12-29, Josh).** PostHog doesn't start in the EU, UK, Norway, Iceland, Liechtenstein and Switzerland: no ID, no events, no requests. `StatisticsRegion` decides at launch from the phone's region and time zone; either one is enough, and when in doubt it stays off. What 2.0.0 stored there is deleted (`Analytics.forgetPlayer`). So PostHog charts leave those players out from 2.1.0 on. QA: launch with `-AppleLocale de_DE`. Tests: `StatisticsRegionTests`.
- [x] Notification permission (was at launch in `AppDelegate`) moved to where it obviously helps: the "while you were away" summary after the hero **died while the player was away**. A soft ask ("Want a heads-up next time your hero falls?" + NOTIFY ME) appears only while iOS has never asked (`NotificationManager.canAskForPermission()`); the real iOS dialog only on NOTIFY ME, so a "no" to us doesn't burn the one-time system prompt. Players who never die offline are never asked (Settings has the toggle). Verified both paths in the simulator. DEBUG: `-debugOfflineDeath YES` fakes the summary.
- [x] Death notification softened from "Your hero has fallen!" to "<Hero> fell in the dungeon — banked gold and upgrades are safe" (engagement chart: no guilt mechanics).
- [x] `Analytics.tutorialCompleted()` → PostHog `tutorial_completed`; compare with `character_selected` for the funnel.

**3e. Retention loops (from the engagement-loop brainstorm)**
- [x] **Hall of the Fallen** (2026-10-29, `Legacy/`): every run that ends in death (recorded on RESTART; a Second Wind revive doesn't count) is kept as a `FallenHero` — hero, floor, gold lost, greed, slayer, date — under its own UserDefaults key so "New Hero" doesn't wipe it (newest 50). Shown as a section in the Prestige tab (deepest fall crowned; tap for the tombstone card). The killer is saved with the run (SaveData v11 `lastSlayer`) so a relaunch still says "slain by X". Tests: `HallOfTheFallenTests`.
- [x] **Shareable death card**: SHARE YOUR FALL on the game-over screen (and SHARE on each Hall entry) sends the tombstone as a PNG via the system share sheet, rendered only when shared (`FallenCardImage: Transferable`). Since 2026-12-24 it travels with a dare and an App Store link (`FallenHero.shareMessage`), and the image itself says "Free on the App Store" for apps that drop the text.
- [x] **Bestiary + gear codex** (2026-10-30, `Legacy/Codex.swift` + `CodexViews.swift`): a CODEX button (with overall found/total) on the Hero tab's GEAR page opens two pages. **Bestiary:** every zone boss and every monster type, shown as a black silhouette with "???" until slain, then in full color with its name and kill count. Undiscovered bosses say which floor they wait on; monsters say which zones they live in. **Gear:** every gear piece with five rarity pips that fill in its rarity color as you find each version (10 pieces × 5 rarities = 50). Kills are recorded live and in the offline sim, and drops count even when auto-sold. The codex has its own UserDefaults key (it survives New Hero) and is written in `save()`, not on every kill. Gear a player already owns counts on first load, so returning players don't start at zero. Tests: `CodexTests`.
- [x] **Loot reveal** (2026-10-30, `ItemDropBanner` in RunOverlays.swift): every drop pops its icon out of a burst of its rarity color, a shine sweeps the card, and the headline scales with rarity (ITEM FOUND → RARE DROP! → LEGENDARY!!). Epic and Legendary add spinning rays, a stronger glow and 6s on screen instead of 4. The haptic also scales with rarity, from a light tap for Common to a success buzz for Epic and Legendary. An EQUIPPED / TO BAG tag says where the item went. It stays a non-blocking banner because drops are frequent in an idle loop. DEBUG: `-debugDrop <rarity>`.
- [x] **Next-boss preview** (2026-10-30, `Battle/NextBossPreview.swift`): a plate under the floor counter shows the zone boss as a black silhouette (its first idle frame, trimmed to the drawing and template-filled), a countdown (BOSS IN n / BOSS NEXT FLOOR) and a one-line hint of its gimmick (`BossGimmick.teaser`). Within 3 floors it turns red and pulses; it hides on the boss floor itself. Model: `nextBossFloor`, `floorsUntilBoss`, `nextBossEnemy`, `nextBossGimmick`. Tests: `NextBossTests`.
- [x] **Shrine prices and rewards grow with depth** (2026-12-28, `ShrinePrice` in `FloorEvents.swift`): the five paid offers were a flat 30–50g, which was nothing by floor 192. A 50g offer now costs `5 + floor / 10` floors' pay (an ordinary kill at that floor, with Eye for Loot and Gold Rush, without greed), rounded to two digits and never below the old price. Life Vessel stays at 80% of that and Strange Altar at 60%. It follows what the floor pays, not what the player has, so saving up isn't punished. The roll, the card and the charge all ask `DungeonGame.goldCost(of:)`. Tests: `ShrinePriceTests`. What you buy grows too (`ShrineReward`: `base × (1 + floor / 20)`), so Blood Pact's +5 ATK is +53 on floor 192 and Life Vessel's +40 Max HP is +424. Strange Altar's gifts and its ATK curse grow the same way. Free blessings, the GAMBLE events and the 50g Gold Cache are still flat.
- [ ] Rare surprise events (mimic, golden goblin, merchant).
- [ ] Later: daily seeded dungeon with a Game Center board.

**3e½. Analytics for the new features — ✅ done (2026-10-30, `AnalyticsManager.swift`)**
So the glow-up can be judged by numbers, not vibes. Every new PostHog event and what it answers:
- [x] `tutorial_step` (`step`: greed / atRisk / campAhead / firstCamp) plus the existing `character_selected` → `tutorial_completed` make up the **FTUE funnel**, showing which beat loses new players. The first step (strike) is where every run starts, so `character_selected` stands in for it.
- [x] `rest_site_choice` (`choice`: rest / descend, with `floor`, `greed`, `pot` logged *before* the choice resets them) answers **is the gamble tempting?** If nearly everyone rests, descending isn't worth it.
- [x] `horde_choice` (`choice`: stand / hide / auto_hide, with `floor`, `greed`) answers **do players take the fight?** (It replaced the raid briefing events.)
- [x] `horde_ended` (`overrun`, `waves`, `kills`, `floor`, `shards`) shows **how long players last**. Most should end around 5 to 7 waves.
- [x] `notification_ask_shown` → `notification_ask_answered` (`granted`) shows **whether the soft ask converts**.
- [x] `fall_share_tapped` (`source`: game_over / hall) counts **interest in the death card**. ShareLink can't report a completed share, so this counts taps that open the sheet, not sends.
- No personal data: only game numbers and button choices. The hero name is never sent.

**3e¾. Sound pass — ✅ done (2026-10-30)**
The game had 16 sounds. The hero's swing (every ~0.9 s) alternated between 2 files, and every enemy hit and death played the same `crunch_quick`, so combat sounded looped. Crits, heavies, dodges, boss arrivals and menus had no sound at all.
- [x] **`SoundManager` plays sound groups.** A group is several takes of one sound. It plays a random take, never the same one twice in a row, and combat groups also get a ±5% random pitch shift. Old single-file names still work.
- [x] **New sources, each family picked by name and measured length and level (nobody has listened yet):**
  - **Helton Yan's Pixel Combat** (`hy_*`): Sword Slash for swings, Smack for enemy hits, Gut Punch for hits on the hero, Sword Critical, Bit Bomb for deaths, Energy Riser for the heavy wind-up (0.7 s, so it builds into the 0.9 s raid wind-up), Simple Whoosh for dodges, Sword Parry for a dodged heavy, Simple Heal, Skill Ready, Magic Item and Sparkly Star for loot, and Bass Hit for bosses.
  - **ObsydianX Interface SFX Pack 1** (`ui_*`, CC0): confirm, back and tab tones.
  - Both mix with the old sounds: swing, enemy_hit, hero_hurt, heal and loot keep their original file as one take.
- [x] **Processing:** `Tools/process_sounds.py` takes each file to mono, trims the trailing silence (with a 30 ms fade), peak-levels it by role (combat about −2 dB like the old hits, pings about −14 dB like the old jingles) and converts it to AAC. That's 69 files and 812 KB, against 3.8 GB of source WAVs.
- [x] **New moments with sound:** crit, heavy wind-up, dodge, dodged heavy, ability ready, boss arrival, loot (brighter for Rare and up), tab switch, Rest/Descend confirm, and the drums before a horde.
- [x] **Credits** in Settings: Helton Yan, plus ObsydianX (a courtesy, since CC0 doesn't require it). Pixel Combat's [page](https://heltonyan.itch.io/pixelcombat) licenses it under CC BY 4.0 (checked 2026-12-28): commercial use is fine with credit. So its credit names Helton Yan and Beto Bezerra, links the pack and the license, and says the sounds were edited. Keep it as long as any `hy_*` file ships.
- [ ] **Listen and adjust.** Every pick was made without hearing it. To swap one, change the family in `Tools/process_sounds.py`, rerun it, and keep the same output names.
- [x] **Per-floor gold sound:** it was the 1.3 s `coin_collect` jingle on every kill, which Josh flagged as really annoying. It's now `gold_tick`, a 0.2 s Coin Zap tink with 6 takes, quiet (−16 dB) and pitch-varied. `coin_collect` is kept for quest claims.
- [ ] Still silent: blessings and curses, and can't-afford taps.

**3e⅞. Performance pass — ✅ done (2026-10-30)**
Measured on a Release build in the simulator with macOS `sample` and `footprint`. The Mac was heavily loaded, so the absolute numbers run high; the before/after comparison is what counts. Confirm on a real phone with Instruments.
- **Baseline:**
  - Memory: 35 MB on the title screen, about 125 MB in battle, flat over time (no leak).
  - Battle while idle: the main thread is about 93% free. The background CPU is mostly the Google Mobile Ads SDK preloading video ads.
  - Auto combat: the main thread was about 48% busy.
- [x] **Sound playback moved off the main thread.** `AVAudioPlayer.play()` and seeks wait on the system audio service. That cost about 1.2 s of main-thread time per 15 s of combat, made worse by the sound pass adding more sounds per hit. `SoundManager` now does all loading and playback on its own serial queue. It also only rewinds a player that's still playing.
- [x] **No more first-hit hitch.** Building about 90 players took about 140 ms and landed on the first sword swing. AppDelegate now starts the sound system at launch, and the loading runs on the sound queue.
- [x] **Sprite frames are cached.** `buildFrames` rendered every sheet offscreen on every enemy spawn (every floor, and every horde enemy). It now caches by sheet name and frame count, so each sheet is built once per launch. Tests: `SpriteFrameCacheTests`.
- **After:** the same auto-combat sample shows the main thread **about 29% busy (was 48%)**. `SoundManager.play` is gone from the main thread, and the enemy-spawn cost fell from about 160 samples to 26.
- [ ] Left alone:
  - AVAudioPlayer's own "finished playing" callback, about 1% of the main thread. It always lands on main; AVAudioEngine would remove it.
  - The title screen's 16 SwiftUI embers plus 3 looping animations, about 36% CPU in the simulator. They could be a single SpriteKit emitter or a `Canvas`.
  - The ad web view's display link running while hidden (ads SDK).
  - The offline catch-up simulation, which runs on the main thread when the app reopens. Timed 2026-12-28 at its largest (24 hours at top speed, 288,000 turns): 0.13 s optimized, 0.4 s in a debug build, on the Mac's simulator. Not timed on a phone.
  - Running the unit tests on a simulator wipes that simulator's game save (`clearSave()` in the save tests). The tests should get their own UserDefaults suite.
  - Same root cause, and it shows up as a flaky test: `SaveStateTests` is `.serialized`, but `CodexTests` and `HallOfTheFallenTests` also call `save()` / `clearSave()` on the same key, in parallel. `SaveStateTests/restSiteChoiceSurvivesARelaunch` fails about one full run in two and passes alone (seen 2026-12-11). Giving `DungeonGame` an injectable UserDefaults suite fixes both.

**3g. Retention pass: first session → day 1 (2026-12-11, branch `feature/retention-ftue`)**

Why: App Store Connect cohorts for the 12 months to Nov 2026 showed 265 downloads, ~4.5% D1 and ~4.9% D7. Nearly all of those players had the pre-2.0 game, so treat those numbers as a baseline, not a verdict on 3d. The audit of the v2 first session found five gaps: the tutorial taught banking but never *spending*; the floor-10 boss was a near-certain first-run death; heavy attacks (from floor 1) turned off tap-anywhere with no explanation; nothing gave a reason to come back tomorrow; and a Game Center sign-in sheet could open at launch.

Tuned with `Tools/first_run_sim.py`, a Monte Carlo of a fresh Soldier's first run, mirroring live turn-based combat and including the Entrance boss's Enrage. Chance a brand-new player beats the first boss:
- Before: **~14%**.
- Rare weapon: ~38%.
- + spends banked gold: ~61%.
- + low-HP REST hint: ~67%.
- + first-boss grace: **~90%**.

- [x] **Straight into play.** *(Replaced 2026-12-28: with no save the title shows only NEW HERO, which opens the hero picker. `isFirstLaunch` is gone.)* On a true first launch (no save, tutorial never started) the title shows one big **PLAY** (starts as the Soldier) plus a quiet "or choose your hero" link, instead of NEW HERO → an 8-card picker (`TitleScreenView.isFirstLaunch`, `ContentView`). Seen on a clean install: in the fight about 2s after PLAY.
- [x] **A tutorial drop you feel.** The floor-3 drop is always a **Rare weapon** (`EquipmentDrop.tutorialWeapon`): about +6 to +10 ATK on a 9-ATK Soldier. It used to be a random Uncommon+ piece, which two times in three was a ring or armor you'd barely notice.
- [x] **No heavies during the tutorial** (`DungeonGame.heaviesAllowed(tutorialStep:)`).
- [x] **First-boss grace.** The first floor-10 boss a player ever meets has **×0.85 HP and no Enrage** (`firstBossHpScale`, `appliesFirstBossGrace`). This applies until it's beaten once (`deepestFloorEver` reaches 11), and only in live combat. The offline sim and death estimate stay full strength, which errs safe.
- [x] **One-time hints after the tutorial** (`Onboarding/Hints.swift`). `GameHint` covers dodge, lowHealth, spendGold, ability, autoBattle and awayClimb. Each shows the first time its moment comes, one at a time, most urgent first (`GameHint.current`, a pure function), and never during the tutorial or on AUTO. A hint finishes when the player does the thing (dodges, rests, buys, uses the ability, turns on AUTO) or taps GOT IT. It's stored per install under `com.oneMoreFloor.hint.*`.
  - **HEAVY ATTACK!** shows on the first heavy and explains DODGE vs STRIKE-through.
  - **LOW HEALTH** shows at ≤35% HP and points at REST.
  - **SPEND YOUR GOLD** shows when banked gold covers an upgrade and none has been bought. It has an OPEN HERO button, and the HERO tab glows and bounces (`CustomGameTabBar.highlightHero`).
  - **<ABILITY> READY** shows the first time the class ability is up after the tutorial.
  - **AUTO UNLOCKED** shows in the first calm moment after the first boss is beaten (see 3s), with the AUTO switch bouncing.
  - **THE CLIMB GOES ON** shows after the first death (offline progress) and offers NOTIFY ME while iOS has never asked. Until 2.1.0 these two were one hint, LET IT FIGHT, shown after the first death. `GameHint.splitOldAutoHint` carries over what a player had already seen.
- [x] **GET STRONGER on the game-over card.** When banked gold can buy an upgrade, the card restarts the run and opens HERO → UPGRADES (`GameOverOverlay.onUpgrade`).
- [x] **Daily supply crate** (Quests tab, `DungeonGame.claimSupplyCrate`).
  - One free crate of `25 + 5 × deepestFloorEver` gold per calendar day, so a new player's first one is about 30–60g.
  - No streak, nothing lost for missing a day. The claimed day has its own key, so New Hero can't re-claim it.
  - It lights the Quests badge only after the tutorial. The offline summary mentions an unclaimed crate.
- [x] **"New quests in 5h 12m"** replaces the static "Resets at midnight", and a claimed crate shows "Next crate in …" (`QuestsTabView.timeUntilMidnight`).
- [x] **Camp-report notification.** On backgrounding, schedule *one* local notification: the existing "hero fell" one if a death is predicted, otherwise a positive "camp report is ready" when the offline window runs out (4h, or 24h with Night Watch). It only goes out if notifications are allowed and on in Settings. The offline window now lives in one place (`DungeonGame.offlineCapSeconds`).
- [x] **Crate and return reminders (2.1.0).** For players who said yes: a crate reminder the next day, one after 3 days, one after 7, then nothing. All at 6 PM local time (`AwayReminders.swift` has the wording and rules).
  - At most one a day, and a hero alert due that day replaces the reminder. Coming back cancels everything.
  - Hero alerts (fell, last door, camp report) due between 10 PM and 8 AM wait until 8 AM (`AwayReminders.heldUntilMorning`).
  - They have their own yes, because Apple's guideline 4.5.4 wants a clear opt-in for promotional notifications. It's asked under the opened crate (NOTIFY ME / NO THANKS, and a no is final there). A yes to the older hero-alert asks does **not** turn them on.
  - Settings has "Crate & Return Reminders" under "Notifications", which still switches everything off.
  - No new analytics. Tests: `AwayRemindersTests`. DEBUG: `-debugReminderSeconds 10`.
  - Checked in the simulator, reading what iOS had scheduled: the ask under the crate, the three dates at 6 PM, all cleared on resume and on a fresh launch, both switches, and a fall at 6:21 AM held until 8:00.
- [x] **Game Center sign-in moved off launch.** It now starts after the consent/tracking chain (`GameViewController.signInToGameCenter`), which waits for the tutorial. On sign-in, `DungeonGame.syncGameCenter()` re-reports everything the save already qualifies for, so nothing earned before sign-in is lost (e.g. the tutorial's first equip).
- [x] **Analytics.**
  - `first_upgrade_bought`.
  - `hint_finished` (`hint`, `by_action`, `was_shown`).
  - `supply_crate_claimed`.
  - `session_ended` (floor, deepest, tutorial step).
  - `hero_died.is_first_death`.
  - `notification_ask_shown.source` (`offline_death` / `auto_hint`).
- [x] Tests: `oneMoreFloorTests/RetentionTests.swift` covers hint picking and priority, the grace rule, the tutorial weapon, the crate's once-a-day rule and size, the midnight countdown, and the offline window.
- Verified in the simulator on a clean install: PLAY → tutorial → Rare axe on floor 3 → first camp → tracking prompt after REST → SPEND YOUR GOLD + glowing HERO → upgrade bought → ability hint → crate (+60, "Next crate in 6h 20m") → first heavy shows the DODGE hint → the first boss (99 HP, graced) beaten in the first session.
- Not seen on screen yet: LOW HEALTH, LET IT FIGHT / NOTIFY ME, GET STRONGER, the camp-report notification, and Game Center sign-in with a real account.
- [ ] **Measure:** compare the next cohort's D1/D7 and the PostHog funnel. Use `hero_died` with `is_first_death` and `first_upgrade_bought`; if the first death still clusters on floor 10, revisit the grace.

**3h. iPhone Duo: the next enemy watches, and the bottle of slain enemies (2026-12-23, next enemy 2026-12-28)**

- [x] **The next enemy (2026-12-28).** Unfolded and held sideways (951×669), the fight is on the left half. The HUD and buttons are on the right, and between them stands the enemy from one floor down. It gets hyped when the hero is hit and scared when the hero lands one, and says so in a bubble. When the fight ends, it's the one the hero walks up to. It replaced the bottle that used to stand beside the game, which felt tacked on. A Duo-only easter egg (Josh's call): no other device or pose shows it.
  - `DungeonGame.nextEnemyType` picks one floor ahead for everyone, live and offline, so the preview is always true. Saved with the run (`SaveData` v13, optional), so it survives a relaunch.
  - Behavior is in `Battle/WaitingEnemy.swift`, lines in `Battle/NextEnemyDialog.swift`: three hyped and three scared for each enemy. Reduce Motion keeps the words and drops the hopping and shaking.
  - Hordes use the same split, without a waiting enemy. Tests: `NextEnemyTests`.
- [x] One room, no seam: the fight's half is a leading *safe-area margin* (`GameView.fittedGame`, `@Environment(\.fightMargin)`), not a column. The dungeon, greed glow, hurt flash, tab bar stone and pop-up dimming ignore that margin and run the full width; text and buttons respect it. The scenes keep the fighters on the left with `DuoDevice.fightArea`. A new full-bleed layer must ignore the leading safe area too, or the seam comes back.
- [x] Compact HUD in that half: it is phone-wide but only about 480 pt tall. Views read `isCompactHUD` and shrink: a two-row header, a slim greed gauge and shorter buttons. Health bars, effects and vials sit on the left, *below* the fighters (`BattleTabView.underTheFight`), who stand lower on the floor. Everywhere else keeps the full layout.
- [x] Kills are counted on every device, live and offline, by `DungeonGame.recordKill`. Horde kills count too, here and in the codex (`recordHordeKill`).
- [x] A bottle holds 50. Filling it corks it and sends it to the cellar; the next kill starts a new one. It survives death and prestige; New Hero empties it. Saved with the run (`SaveData` v12). `SlainBottle` decodes field by field on purpose: a missing field must never make the whole run save fail to load.
- [x] **Living bottle (2026-12-28).** Tilting the phone slides the pile (Core Motion gravity, no permission needed, never stored; off with Reduce Motion; the sensor only runs while a bottle is open in the cellar). The tilt sets the *direction* of the pull, never its strength, or a reclined phone makes bodies fall in slow motion. Refills pour straight down first, because tilting mid-pour jammed the neck. On iOS 27 gravity is read relative to the bottle's own view (`CMMotionManager.deviceMotionBody`): an unfolded Duo reports "landscape" while its body is upright, so turning the reading by the interface orientation made the pile fall left. The simulator has no sensor, so check tilt changes on a real Duo. Tapping the glass rattles the pile (and doesn't strike). Bosses are bigger, glow, and land with a thud.
- [x] **Bottles and cellar hidden (2026-12-29).** Josh wants them gone, so 2.1.0 shows them nowhere: not in the Prestige tab, the battle log or the Erase Progress warning. They never gave a bonus. Kills still fill them in the save, so saves are unchanged. Deleting the code comes after the release.
- [x] **The cellar (2026-12-28, `Bottle/Cellar.swift`, `CellarViews.swift`).** Every full bottle, numbered, with its floors and boss count. In the Prestige tab on every iPhone and iPad. Opening one gives a live bottle to tilt, tap and share as a picture (PostHog `bottle_share_tapped`, `deepest_floor` only). Keeps the newest 60 under its own UserDefaults key, so New Hero doesn't wipe it.
- Body sizes (`BottleArt.bodySize`) are tuned so 50 bodies with 5 bosses fill to the shoulders and leave room for the cork. Bigger overflows, smaller looks half empty.
- **Don't use the hinge as a game mechanic.** Josh ruled it out (2026-12-28): it's too delicate to fold as part of play.
- [x] Rotation: only the Duo may rotate. `DuoDevice` recognizes it by model ID (`iPhone19,4`; add future Duos there), because a portrait-locked app can't see the real screen size. Info.plist has to list landscape for this to work, so `AppDelegate` holds every other iPhone to portrait.
- [x] **Upside down (2026-12-28).** The open Duo turns all four ways. `UIRequiresFullScreen` was what blocked upside down, even with every orientation allowed, so Info.plist switches it off with `UIRequiresFullScreen~iphone`. Don't delete the base key: without it, iPads start rotating the game. The *closed* Duo can't turn upside down in any app; iOS leaves that orientation out on the outer screen.
- [x] Closed Duo, upright (466×678): `DuoFoldedFit` uses the full width and starts the HUD below the corner camera. It gets the compact HUD too (2026-12-28): the full one hid the fighters behind the greed gauge. `DuoDevice.needsCompactHUD` decides, for the HUD and the scene alike.
- [x] **Closed Duo, sideways (678×466, 2026-12-28).** Full screen, in the usual top-to-bottom order (not side by side). It used to show the upright game shrunk into a strip in the middle. `@Environment(\.isFoldedSideways)` marks this pose. It uses the same compact HUD as the unfolded Duo (`isCompactHUD`), with effects and vials sharing one row. iOS keeps a margin on the camera's side, whichever way it's turned: the HUD stays out of it. The four tabs stand in that margin as a rail (`TabRail`), clear of the camera and on whichever side it is, so the fight gets the height the bottom tab bar used to take. The fight itself keeps its top-to-bottom layout. No next enemy here, there's no room.
- [x] **The effects list never moves the fight (2026-12-29).** It used to unfold inside the row under the arena, so nine blessings pushed the hero's hat behind the greed gauge, and it stayed open until closed by hand. Now that row is always one line of icons. Tapping it slides the list up over the buttons (`ActiveEffectsListView`), and the fight pauses meanwhile. Holy Vials always stay in view with USE, in one row that tightens up on narrow iPhones rather than wrapping. Same on every device. On an iPhone SE the fighters also stand nearer the front of the floor (`CombatScene.layoutForSize`), clear of the health bars. QA: `-debugFullBag YES` gives nine blessings and three vials.
- [x] **The ability button is on the right on a Duo (2026-12-29).** Josh found it too small and out of reach. In every Duo pose it's 150 pt wide (it was 76 or 84) and on the right, by the thumb, with STRIKE to its left. On Auto it's on the right too. The row only got taller on the open, sideways Duo, where the arena runs behind the buttons, so the fight is the same size and place as before. iPhones and iPads keep it small and on the left.
- [x] Pop-up cards shrink to 74% in that pose, inside `overlayCardWidth()`, so a new card fits as long as it uses that modifier. The tallest one (a death while away plus the notification offer) only just fits; keep new cards shorter than that.
- [x] Gear page in that pose (2026-12-28): worn gear used to stay pinned on top and left the bag about one row to scroll in. When the page is under 500 pt tall (`ItemsTabView.scrollsAsOnePage`), worn gear and bag scroll together. Taller screens keep worn gear pinned.
- QA: `-debugBottle 45` nearly fills a bottle (`-debugBottle 245` also stocks the cellar); `-debugTilt 0.5` fakes a lean, since the simulator has no motion sensor.
- Tried and dropped: a sideways battle layout for all devices (arena left, controls in a right-hand column). Josh didn't like the side-by-side UI.

**3i. Accessibility (started 2026-12-28)**

- [x] VoiceOver can't reach the screen behind a pop-up: `GameView` hides the battle screen while `isAnyFullScreenOverlayActive`, and that covers hordes too. A new full-screen pop-up must be added to `isAnyFullScreenOverlayActive`.
- [x] Reduce Motion turns off the screen shake (`ArenaSceneView`, battle and hordes) and the bottle's tilt.
- [x] VoiceOver names across the game: icon-only buttons (`iconButton` takes a `label`), health, gold, greed, hordes, quests and upgrades. Decorative icons are hidden, and ◈ is spoken as "soul shards". `VoiceOverUITests` checks the battle buttons.
  - Behind a pop-up, the fight is out of VoiceOver's reach. Checked at camp by listing the app's accessibility elements. XCUITest and the simulator's element list also show hidden elements, so they can't check this.

**3j. Scrolling levels and boss rooms (2026-12-28)**
- [x] **New scenery for all seven levels.** `ParallaxBackdrop.swift` stacks nine layers per level; each slides by its own share of the walking distance, which is what gives it depth. It replaced the single flat picture in `CombatScene` and `HordeScene`.
- [x] **It scrolls only between fights.** The hero walks one window to the next enemy. During a fight everything holds still (Josh's call after seeing it drift). A new level, a rest site, and Reduce Motion fade instead.
- [x] **A boss room at the end of every level.** The far end of the same hall, with one huge opening and something gone wrong outside it. The hero walks three windows into it. The room stands there finished before it comes into view and slides in whole (2026-12-29); the view through the windows used to fade over mid-walk, which looked like it popped in. On wide screens (iPad, Duo) floor 9 also had a gap at the right edge until the walk began.
- [x] **Pace:** a floor change now takes about 1.65 s with a sword and 2 s with an arrow (the old fade took 1.05 s), and about 3.3 s into a boss room.
- [x] Placed by level and floor within the level, so levels can repeat. Art: `Tools/backdrops/build.py`. Tests: `ParallaxBackdropTests`.
- [x] **No more stutter walking into a boss room (2026-12-29).** The boss's animation sheets were all cut on the first step of the walk, which froze the picture. They're now readied a little at a time during the fight before, and the room's pictures load one by one. Longest frame as the walk starts, debug build in the simulator: 47 to 61 ms before, 17 to 22 ms after (17 is a normal frame). Not measured on a phone yet. Tests: `SpriteFrameCacheTests`.
- [x] **Title screen (2026-12-28).** A Knight breathes on a cliff under a gold logo on fire, in rich 32-bit-era color. The land stands still while twelve bands of cloud cross the sky, fastest at the top and slowest at the horizon, like the first Sonic games. (An earlier version scrolled the mountains and trees, which made the cliff look like it was moving.) Everything loops without a visible jump, and Reduce Motion holds it all still. One button: CONTINUE with a save, NEW HERO without one, so a stray tap can't erase a run. `TitleBackdrop` and `LogoFire` in `TitleScreenView.swift`; art in `Tools/backdrops/title_*.py`. It replaced the doorway painting, so `title_bg` and `title_wall_left/right` are no longer used. The Knight is the battle Knight (2026-12-29): `title_knight.py` reads his helmet, armor and sword from `Tools/hero_art/knight.py`.

**3k. Every level has its own enemies (2026-12-28)**
- [x] **24 new enemies.** The same handful used to repeat across levels. Now each level has at least four of its own plus a boss that fights nowhere else.
- [x] **Difficulty stays put.** Werewolf, Werebear, Armored Orc, Elite Orc and Greatsword Skeleton changed levels and got that level's stats. Each level's average enemy is within 6% of before, and every boss has the stats of the one it replaced.
- [x] **Bestiary:** monsters are listed by level and bosses once, under BOSSES. Beating a level's old boss doesn't reveal its new one, so returning players get fresh silhouettes to fill in.
- QA: `-debugEnemy reefCrab` fights one enemy on its own level. Art: `Tools/enemy_art`. Tests: `LevelRosterTests`, `CodexTests`.

**3l. The hero camp (2026-12-28)**
- [x] **Hero selection is a camp.** All eight heroes stand around a fire with tents behind them, under the title screen's mountains (`Screens/HeroCampScene.swift`, `Screens/CharacterSelectView.swift`). It replaced the grid of cards. The same camp serves New Hero, Change Hero and choosing an heir at prestige.
- [x] **Tap to meet, press to choose.** Tapping a hero moves a ring in their role color to their feet, plays their attack once, and fills the panel: what they do, their signature ability (never shown before choosing until now) and stats. Only the gold button chooses. One tap used to start at once.
- [x] **Change Hero is honest about the cost.** The note says the run restarts at floor 1. Picking the hero you already have reads STAY AS and just goes back; it used to restart the run.
- [x] **One layout for every screen.** `CampLayout` centers the ring of heroes in whatever space is left. The panel goes under the camp on tall screens and to its right on wide ones. Reduce Motion holds the camp still.
- [x] The heroes are the battle sprites, so new hero art shows up here by itself. The one thing painted into the ground is each hero's shadow, so moving a hero means changing `CampLayout.spots` *and* `HEROES` in `Tools/backdrops/camp_scene.py`. Tests: `HeroCampTests`.
- [x] **The camp survives a fold.** Folding or turning a closed Duo moved the names but not the painting. The scene now asks where the free space is on every frame (`SceneSpot`), instead of being told. `HeroCampTests` turns and folds the real screen.
- [ ] A banner by the name of each hero who has finished their journey, once journeys are in.

**3m. Title music and prologue (2026-12-28)**
- [x] **A theme for the title: "The Lone Knight".** Original, composed in code with Genesis-style FM synthesis (`Tools/title_music/theme.c`, run `build.sh`). 240 beats a minute, because Josh likes them fast, so one bar lasts exactly one second. That's what makes the pictures easy to keep in time.
- [x] **A 16-second prologue** (`Screens/TitlePrologue.swift`). The land comes out of the dark a piece at a time while four lines set up the Keeper story without giving it away. "just / one / more / floor." gets a drum hit per word, then the logo slams down as the loop starts. A tap skips to the slam.
- [x] **It plays every time the game starts** (Josh, 2026-12-29; at first it played only once). A tap skips to the slam, with the button up a moment later. Coming back from the background opens on the slam.
- [x] **It comes back when the title sits idle** (Josh's idea). After 15 seconds without a touch the title goes dark and the prologue plays, like an arcade demo, for as long as nobody touches it. A touch goes back to the title without pressing the button. The count waits for pop-ups, and never runs with VoiceOver or Switch Control, whose users need the button to stay put.
- [x] **Reduce Motion:** the same story with fades. No flashes, shaking or falling logo.
- [x] **Good manners** (`MusicPlayer.swift`): its own Music switch in Settings, obeys the silent switch, stays quiet if the player's own music or podcast is on, fades when leaving the title. The pictures follow the moment the sound is really heard, Bluetooth delay included. If the music can't start, the prologue plays without it.
- The Knight is only tinted dark before the slam, so new Knight art works here with no second picture.
- QA: `-debugSkipPrologue YES` opens on the slam and keeps the prologue from coming back (debug builds). UI tests, filming and simulator checks need it. Tests: `TitlePrologueTests`.

**3r. Music for the run (2026-12-28)**
- [x] **A tune for every level, one for bosses, one for hordes.** All original, on the title theme's homemade synth (`Tools/run_music`, run `build.sh`). 180 to 240 beats a minute. The horde runs at 200: at 240 Josh found it rushed. Hell's Gate brings back the title theme's chorus in a darker key, because whoever gets that far has nearly reached the Keeper.
- [x] **Camps are the same song without the drums.** Each level's floor and camp versions are the same length to the sample, so `MusicPlayer` blends between them on the beat. The drums also drop out for menus, the "while you were away" card and a fallen hero. Hero selection plays the first level's camp tune, so choosing a hero brings the drums in.
- [x] **`RunMusic.cue` is the one place that picks a tune.** The music dips while a boss falls and for the victory card after it, and goes silent for ads. It shares the title's Music switch, which now works mid-run.
- Tunes stream from disk, two laps ahead, because one unpacked is about 27 MB. All sixteen add about 17 MB to the app.
- Tests: `RunMusicTests`.

**3n. Hold to upgrade (2026-12-28)**
- [x] **Hold a gold upgrade's buy button to keep buying** (`Theme/HoldToBuy.swift`). A tap still buys one level. After 0.4 s of holding, levels come one by one, each gap 10% shorter, from about 4 a second up to 20. It stops when the finger lifts or slides off, when the list scrolls, or when the gold runs out. Gold upgrades have no max level.
- [x] **Quiet while it runs.** Coin clinks and light haptics at most every 0.12 s, then one clang at the end.
- [x] **One report per hold.** A hold sends a single `upgrade_purchased` event, now with `levels_bought`. To count levels sold in PostHog, sum that property; older events don't have it and count as 1. Buying never wrote the save by itself and still doesn't: `GameView` saves on floor changes and when the app goes inactive.
- [x] **VoiceOver:** the button's Actions menu buys up to ten levels, or everything the gold covers, with the total price in the name.
- [x] **Soul shard upgrades stay tap-only.** They have 1 to 5 levels, so a hold saves little and a slip costs shards.
- Tests: `HoldToBuyTests`, `HoldToBuyUITests`.

**3o. Bosses die in slow motion (2026-12-28, `Battle/BossDeath.swift`)**
- [x] **Before ZONE CLEARED, the boss gets a death.** The last blow freezes everything for a moment, the dungeon darkens, the boss topples at quarter speed, and then its body comes apart into the pixels it's drawn with. About 2.5 s with a sword, 2.8 s with an arrow. It used to be covered by ZONE CLEARED before the blow even landed.
- [x] **One effect, seven farewells** (`BossFarewell`): leaves (Elder Treant), bones (Greatsword Skeleton), dust (Elite Orc), bubbles (Anchor Shark), implosion (Star Eater), explosion (Furnace Golem), embers (Pit Lord). The pieces are read from the boss's own art, so a new boss works without extra drawing; it gets dust until you pick one.
- [x] **A tap skips it, hammering STRIKE doesn't** (`MashGuard`): a tap only counts after half a second without one. ZONE CLEARED uses the same rule, so leftover taps can't reach the camp card.
- [x] **Reduce Motion:** no freeze, shake or flying pieces. The boss topples and fades out.
- [x] **Nothing is at stake.** Gold, loot and camp are settled and saved at the kill; only the screens wait. Away progress never plays it. Hordes don't use it.
- QA: `-debugEnemy pitLord -debugWeak YES`, then strike once. Tests: `BossDeathTests`.

**3p. Resting by the fire (2026-12-28)**
- [x] **The rest stop is a place, not a card.** After a boss, your hero stands by a fire in the room the boss just lost, with the pot and the choices under it (`Battle/RestCampView.swift`, `Battle/RestCampScene.swift`). It replaced `RestSiteCardView`. A new player's first camp, on floor 5, is in the ordinary hall, so the boss room stays a surprise.
- [x] **REST moves in on the hero.** The buttons fade, the camera comes in until the hero and the fire fill the screen, they sit down, and the gold is shown going into the bank. It lasts two seconds and a tap moves on sooner. The game banks the gold when the moment ends, so closing the app halfway loses nothing and counts nothing twice.
- [x] Only looks. What Rest, Descend and the doubled pot do is unchanged. The greed bar's REST stays instant, with no scene.
- [x] There's no sitting art: the log hides the hero's legs. The Lancer stays on the horse. The log on the right is empty on purpose, for heroes you've freed once journeys are in.
- Art: `Tools/backdrops/rest_scene.py`, painted from the finished boss rooms. Tests: `RestCampTests`. QA: `-debugCamp 10` opens on the camp after floor 10.

**3q. Hordes replace raids (2026-12-28, branch `feature/hordes`)**

Raids felt tacked on: a third button at camp, the same nine enemies every time, no record of having done it. Josh's idea was a random event that overwhelms you until you can't keep up. The mockup and the reasoning are in `one-more-floor-plans/horde-raid-mockup`.

- [x] **Two promises.** A horde never touches the unbanked pot, because meeting one wasn't the player's choice. And the waves you held are yours however it ends: leaving, being overrun, or closing the app.
- [x] **Drums (`HordeDrums`).** 8% per floor cleared, times greed, at least 8 floors apart: about one every 16 to 18 floors. Two floors of warning under the greed gauge, enough to rest first. Never arrives at a boss or right after a camp, and never during the tutorial.
- [x] **Stand or hide.** Hiding is free. On AUTO the horde passes by itself after 15 seconds.
- [x] **The fight (`HordeFight`, no drawing in it).** A wave every 13 seconds whether or not the last one is dead, each 14% stronger, growing from 4 enemies to 12. The level's boss leads every fifth. Ten fit in the room, six can reach you, the rest wait at the door. Clearing the room heals 6% and calls the next wave early. One heavy at a time, so there's only ever one "!" to answer.
- [x] **Ending.** LEAVE works at any moment and shows what you'd take home. Overrun leaves a third of your health. Health is the real price: it's what lets you keep your greed.
- [x] **Rewards.** Five waves pay what a whole raid did (a third of the floor, times greed); seven almost double it, ten 3.7 times. Boss loot for each boss wave held. Best wave per level with trophies at 5, 10 and 15, in the codex. Kills count in the codex, bottles and quests.
- [x] **Away.** No hordes while the app is closed. After 4 hours away, or if one was already coming, the next is due soon.
- **Balance:** Soldier on floor 16: nobody tapping holds 3 waves, casual tapping 5, busy tapping 7. Five times as strong, about 19. `HordeFightTests` plays 60 whole hordes for each of those and fails if a knob moves them.
- QA: `-debugHorde 16` opens the stand or hide card on that floor. Add `-debugDrums YES` to start one floor earlier with the drums, or `-debugHordeTaps 3` to have it play itself. (`-debugRaid` is now `-debugCamp`.) Tests: `HordeFightTests`, `HordeGameTests`.
- [ ] Unfolded Duo: the next wave gathering on the right (`HordeFight.upcoming` already knows who's in it).
- [x] App Store text for 2.1.0 has hordes, endings and Endless (`STORE_LISTING.md`).
- [ ] The App Store screenshots still say "Raid for Glory".

**3s. Auto is earned, and STRIKE steps aside (2026-12-29)**

- [x] **Auto unlocks after the first boss (floor 10).** Until then its switch wears a lock, and tapping it says how to open it. Once per player: `DungeonGame.isAutoUnlocked` is worked out from `deepestFloorEver`, not saved as a flag, so older saves already know, and a new hero, a prestige or a fall can't take it away. Erase Progress does. A boss beaten while away counts. Progress while away never looks at Auto and is unchanged.
- [x] If Auto was on for someone it now locks for, the stored switch goes off at launch, so it can't start by itself the moment it unlocks.
- [x] **No STRIKE on Auto.** Nobody presses it then. The ability, the effects list and the Holy Vials (one button with a count) share one short row, `AutoDockView`, and the fight gets the rest. The AUTO switch in the header is the only way in and out, so it must be on screen in every layout. The row is the same height whatever is in it.
- [x] The arena's new height is animated (0.35 s), so the fighters settle instead of jumping. Reduce Motion skips the animation.
- [x] The open Duo, sideways, already has a full-height arena behind the buttons. There STRIKE just disappears and nothing else moves.
- Tests: `AutoUnlockTests`, `RetentionTests`.

**3f. ASO**
- [x] **Review prompt (2026-12-24, `Onboarding/ReviewPrompt.swift`).** Asks once per app version, at the camp right after a live boss win (`GameView.askForReviewAfterBoss`). The game is paused there, so the hero can't die behind Apple's dialog. PostHog `review_requested` (`floor`) counts asks; Apple never reports whether the dialog appeared. Debug builds always show it, TestFlight never does. Tests: `ReviewPromptTests`.
- [ ] New screenshots that show the greed tension (the new battle screen is the hero shot), keyword/title pass. (Partly outside the code.)

### Phase 4 — Monetization rework
Mostly waits until retention is proven. **Principle: rewarded / opt-in only — no forced interstitials, which would worsen the very retention we're fixing.**

Started early (2026-06-22, by request — both rewarded, both reinforce the loop):
- [x] **Second Wind** — the game-over screen now surfaces the at-risk pot + greed, and the revive ad is reframed as "keep your gold." Reuses the existing `reviveAd` unit, so no AdMob setup needed.
- [x] **Double pot** — a rewarded "double your at-risk pot" button on the rest-site card (`bonusAd` in `AdManager`). Automatic for Remove Ads buyers (2026-12-29, below). Has its own release ad unit; debug builds use Google's test ID.
- [x] **Ad loading fixes (2026-12-18).** Three leaks were costing views without changing anything players see. They're fixed in `AdManager.swift`, where each placement is now a `RewardedSlot`:
  - A failed load used to leave its button on "LOADING AD…" for the whole session. It now retries on a backoff: 10s, 20s, 40s… then every 5 min (`AdManager.retryDelay`).
  - Ads used to be requested at launch, before consent and tracking were asked. Since 3g, those wait for the tutorial, so a new player's first ads went out without either. Loading now starts at the end of that chain (`GameViewController.startAds` → `AdManager.startLoading`).
  - An expired ad (rewarded ads last about an hour) or a failed show used to leave the slot empty. Unshown ads are now swapped for fresh ones after 55 min, and a failed or finished show loads the next ad. Ads also present from the top-most view controller, so an open sheet can't block them.
  - Checked in the simulator: the offline 2× test ad loaded, played, and paid the reward. Tests: `oneMoreFloorTests/AdManagerTests.swift`.
- [x] **Ad analytics (2026-12-18).** Each placement (`AdPlacement`: `offline`, `revive`, `bonus`) reports to PostHog:
  - the funnel `ad_offered` (with `ready`: false means the button showed LOADING AD…) → `ad_started` → `ad_rewarded`
  - `ad_failed` (`stage` load / show, AdMob `error_code`; load failures only at the start of a run)
  - `ad_revenue` (`value`, `currency`, `precision`) from AdMob's paid-event callback
  - Only game facts are sent: no ad or device IDs.
  - `ad_revenue` arrives only after **impression-level ad revenue** is turned on in AdMob (Settings → Account). `TODO(Josh)`.
  - Checked in the simulator: the offline 2× test ad played, granted the reward and closed cleanly with the new hooks in place.
- [x] **Double today's supply crate (2026-12-18).** After opening the daily crate (3g), a dashed WATCH AD · +N MORE button under it pays the crate's gold again, once per day.
  - `DungeonGame.canDoubleSupplyCrate` / `doubleSupplyCrate`. It uses its own UserDefaults keys for the crate's amount and the day it was doubled, so the double matches what was opened and New Hero can't reset it.
  - Analytics placement `crate`, with its own AdMob unit.
  - Remove Ads buyers get the double automatically when they open the crate (the OPEN button shows the doubled amount, and the Store card says so), the same as their offline gold.
  - Checked in the simulator: a 35g crate, then the ad, made 70g. The ad played over the Quests sheet, and the button was gone afterwards.
- [x] **Sealed Chest floor event (2026-12-18).** A rare floor event (about 1 in 10 events, ~1.7% of floors): OPEN IT plays a rewarded ad for a guaranteed Rare-or-better item; LEAVE IT costs nothing. It replaces the planned rest-site descent-boost ad, which would have split views with double-the-pot. This is the game's first mid-run ad moment, so the views are new rather than moved.
  - `FloorEventTemplate.sealedChest` (category `treasure`, `opensWithAd`), loot from `EquipmentDrop.sealedChest` (boss rarity table, lifted to Rare at minimum, greed counts as luck).
  - Analytics placement `chest`, with its own AdMob unit.
  - Remove Ads buyers open it free (a plain OPEN IT button).
  - Fixes found while testing it: the game loop now pauses while a floor event card is up and while any ad plays (on AUTO the hero used to keep fighting behind both, floor 1 → 11 in one test), and `-debugEvent` / other debug arguments now apply once per launch (closing a full-screen ad re-runs GameView's onAppear).
  - Checked in the simulator: the card, the test ad, and a Rare Enchanted Staff equipped on a fresh floor-1 hero afterwards.
- [x] **Follow-ups (2026-12-22).**
  - **Ads rolled the game back (bug, in 2.0).** Closing any full-screen ad re-runs `GameView.onAppear`, which called `handleForeground()`: that reloaded the last save and ran offline catch-up for the ad's length. Seen in the simulator: a Second Wind revive was undone and the hero died again a floor later. A doubled pot or a chest item could be lost the same way. The launch-only part of `onAppear` now runs once per GameView (`didRunLaunchSetup`); real returns from the background still go through `didBecomeActive`.
  - The Sealed Chest's loot banner says FROM THE SEALED CHEST and stays until tapped; ordinary drops no longer replace it (`pendingDropIsFromChest`).
  - Remove Ads buyers got a free DOUBLE THE POT button at camp (automatic since 2026-12-29). The Store card lists every free reward.
  - `AdManager` moved into the source folder; the per-spot `isXAdReady` / `showXAd` pairs became `isReady(_:)` and `show(_:onReward:)`.
  - Tests use `scratchDefaults()`: `DungeonGame(character:defaults:)`, `Codex` and `HallOfTheFallen` take the UserDefaults to use. This fixed the flaky `SaveStateTests` (parallel suites shared one save) and stops test runs from wiping the simulator's real save. The `.serialized` suites aren't needed anymore.
- [x] **Away-progress fixes (2026-12-28).** Both bugs are in 2.0.0.
  - **Dying, then leaving the app for 10+ seconds, banked the pot.** `simulateOffline` made camp before checking whether the hero was dead. Now a death is settled first, including one caught in the single turn between 0 HP and the game-over screen. The game-over screen waits with pot and greed intact. With Undying Will, the hero restarts through `restart()`, so the pot is lost (minus Soul Anchor's share) and the fall goes in the Hall. A Second Wind ad on screen holds that restart off.
  - **Night Watch stopped at 50,000 turns,** 4 to 11 hours depending on speed. It now plays out the full 24. The free 4 hours is at most 48,000 turns, so it never changed.
  - The result of a trip away is saved immediately. The save format is unchanged. Tests: `SaveStateTests`.
- [x] **Remove Ads: the pot doubles by itself (2026-12-29).** The camp was the only double an owner had to tap for.
  - `DungeonGame.openCamp()` doubles it once, at the moment the boss falls. REST banks the doubled pot; DESCEND carries it on, and the next camp doubles it again, as the button always did.
  - "Already doubled" is saved with the run (`isCampPotDoubled`, optional, so older saves load). It used to live on the screen, so quitting at camp and returning within 10 seconds offered the ad or button again.
  - The free button remains for one case: Remove Ads arriving while the player is already at camp. The tutorial's scripted first camp has no doubling, as before.
  - Doubling stops at a quadrillion gold (`potDoublingCeiling`), because about 50 camps in a row without resting would overflow an Int and crash.
  - **The "hero fell" notification now reaches Remove Ads owners.** It skipped them for a free offline revive that never existed.
  - Tests: `CampPotTests`. The notification itself has no unit test.

Still to do:
- ~~Boss-victory double-gold~~ dropped (2026-12-18): boss gold joins the at-risk pot, and the rest card's double-the-pot ad comes up a second later and already doubles it. A second ad there would mostly move views from double-the-pot and stack two ad prompts every 10 floors.
- Re-tune "Remove Ads" and "Night Watch" around the banking loop.

### Phase 5 — Journeys, Endless and hero stories — 🚧 step 1 built, steps 2 on still to come

Agreed with Josh on 2026-12-28, and step 1 ships in 2.1.0. **Decided:** 70 numbered floors, then THE LAST FLOOR. Endless opens after the first ending. The Keeper story is in.

**Step 1 so far (2026-12-28), in `Journey/`:**
- [x] Rules: `RunMode`, `Journey.zone(forFloor:mode:)`, `Journey.strength`. In code THE LAST FLOOR is floor 71 of a journey; anything shown to players goes through `DungeonGame.floorLabel`.
- [x] The Keeper (a nameless one, in an Armored Skeleton's body with the Hell's Gate boss's strength), no REST once the last camp is behind you, and `finishJourney()`. Finishing banks the pot and earns the hero's legacy bonus.
- [x] `JourneyRecord` (finished heroes, Endless unlocked) in its own storage. Save format v15, with old runs adopted by `adoptPreJourneyRun()`.
- [x] Away progress stops at the last door. `awayForecast()` and `NotificationManager.scheduleLastDoor` are ready for it.
- [x] The title screen shows only CONTINUE with a save, and only NEW HERO without one (Josh's call). Heroes change with CHANGE HERO in the Prestige tab. ERASE PROGRESS is in Settings. Retiring early no longer earns a legacy bonus.
- [x] The JOURNEY / ENDLESS card in the Prestige tab, `EndingOverlay`, and draft endings (`HeroEnding.swift`, Josh to edit).
- [x] Blazing pixel fire behind every ending (`Theme/PixelFire.swift`). It follows the title logo's fire: same colors, wind and speed, all set in `FireLook`, so change both together. Matched to the repainted fire of `9cedf88` (`Tools/backdrops/title_fire.py`); its curved underside isn't needed here, where the fire runs off the bottom of the screen. The 32 frames are worked out when the screen opens, off the main thread. Reduce Motion shows one still frame.
- [x] Tests: `JourneyTests`. The offline-window tests in `SaveStateTests` now run in Endless, because a journey stops at the last door.
- [x] **Every new hero starts with nothing** (Josh, 2026-12-28: "No shards, no money, no gear, nothing."). See "Starting with nothing" below. `usesCarriedPower` decides whether shards, shard upgrades and legacy bonuses count; every shard effect reads `shardUpgradeLevel(_:)`, so none slips through. Gold and gear wait in the `Vault`.
- [x] **Battle screen:** `EndingOverlay` while `isEndingPending`, the hero picker from NEXT HERO, `floorLabel` in the header, no REST in front of the Keeper, Hell's Gate's boss room for THE LAST FLOOR (`sceneryFloor`), the last-door notification.
- [x] **The finish:** the Keeper falls in slow motion and leaves as gold light (`BossFarewell.release`, built on the `boss-death` branch). Then the hero stands in front of the fire while the story appears line by line, then their falls, their legacy bonus, and their portrait lighting up among the eight. A tap shows the rest at once. Reduce Motion and VoiceOver get the whole page right away.
- [x] **Turning back:** retiring early gets a short goodbye (`FarewellOverlay`) and a place in the Hall, but no ending and no legacy bonus.
- [x] **Hero looks:** the ending, the goodbye and the eight portraits show heroes in their own gear. The outfit a hero finished in is saved in `JourneyRecord.looks`, ready for the Keeper in step 3.
- [ ] Play-test the Keeper. Its strength has only been simulated.
- To see the ending: `-debugEnemy keeper -debugWeak YES`, then strike once.

#### The short answer

Yes, it's a good trade, on one condition: endless opens after the **first** hero finishes, not after all eight. Today's game already is an endless mode, since Hell's Gate starts at floor 61 and never stops. So we aren't taking anything away. We're adding an ending in front of it.

The design:

* A hero's journey is **70 floors**, ending with the Hell's Gate boss, and then one more: **THE LAST FLOOR**. It has no number.
* The first ending unlocks **Endless** for good, for every hero.
* Each hero who finishes becomes the **Keeper** of the dungeon, and the next hero has to beat them on THE LAST FLOOR.
* The game writes a short **tale** of every run from what really happened in it. The Keeper quotes your own tale back at you.
* Finishing all eight reveals why the dungeon always has one more floor.

#### The story: why finish with everyone

##### The secret

Whoever reaches the bottom can't leave. The dungeon makes them its Keeper and builds itself deeper out of their story. That's why there is always one more floor: every floor is someone who got there first.

So you finish with the Knight and win. Then you start the Wizard, climb down 70 floors, take one more, and the Knight is standing there. It's *your* Knight, and he remembers how you played him.

That gives four reasons to do the next hero:

* **You left someone down there.** The final boss is your own last finisher, and beating them sets them free.
* **Each ending answers a different question.** Every hero came down for their own reason, and each ending gives one piece of the secret.
* **A permanent reward.** The hero's legacy bonus (already in the game) is earned by finishing.
* **The eighth ending is different.** The last hero is offered the Keeper's place, with nobody left to come and free them.

It's also cheap. Heroes and enemies use the same kind of animation data, so a hero can stand on the enemy side without new art. Your very first journey ends against a nameless Keeper, drawn with a monster the game already has.

##### The eight heroes

These are first drafts for you to edit. Each has a reason to go down and a piece of truth at the bottom.

* **Soldier:** following the orders of a captain who never came back. *Truth: the orders were written after the captain was already the Keeper.*
* **Knight:** sworn to seal the dungeon. *Truth: it can't be sealed from outside.*
* **Knight Templar:** looking for a holy relic. *Truth: the relic is a Keeper's armor, and it fits.*
* **Swordsman:** wants an opponent worth losing to. *Truth: the dungeon picks its Keepers. It has been watching him.*
* **Lancer:** looking for a missing sister. *Truth: she made it to the bottom once. One of the floors is her.*
* **Archer:** hunting the thing that took her village. *Truth: the monsters are running from the deep too.*
* **Wizard:** wants to know how deep it goes. *Truth: exactly as deep as the number of people who asked.*
* **Priest:** came to bury the dead properly. *Truth: nobody down here is dead. They're waiting to be relieved.*

The heroes can finish in any order, so no ending may depend on another one. Only the eighth is special, whoever it turns out to be.

**The last page (eighth ending, draft):**

> Seven came before you, and you sent every one of them home.
> The chair is empty. The dungeon is very quiet, and it is asking.
> You sit down. Somewhere far above, a door opens, and someone says: *just one more floor.*

##### The tale generator

This is the "unlimited stories, little code" part. During a run the game notes **deeds**: small facts, not text.

* The hero, the floor, and the zone
* Your **nemesis**: the monster that has killed this hero the most
* The closest call: the lowest health you survived on
* The greediest moment: the biggest pot, and whether you banked it or lost it
* Camps skipped, raids won or fled, altars gambled on, the best item found

A tale is an opening, two deeds, and a closing. Each line says which facts it needs, and the game picks from the ones that fit, most unusual first, avoiding lines you saw recently.

With only 10 openings, 24 deed lines and 10 closings, that's 27,600 combinations before your own numbers and names go in. To be straight with you, a heavy player will start to recognize lines after a few dozen tales. New lines are just more text in one file, so that's easy to keep topping up.

Where tales appear, always short and always skippable:

* **At camp:** one line.
* **When you fall:** two sentences on the tombstone, which is already shareable.
* **When you finish:** the full tale, then the hero's handwritten ending.
* **On THE LAST FLOOR:** one line from the Keeper about the run that put them there.

##### Sample tales

The events here are made up, but the game would have every one of these facts.

**A fall, on the tombstone**

> The Wizard walked past two camps with 1,240 gold on his back. On floor 38 a Werebear explained why the camps are there.

**A fall to a nemesis**

> Skeleton Archers have now killed this Lancer six times. The seventh time, she got close enough to learn that they laugh.

**A quiet line at camp**

> Four health left when the Orc Rider dropped. The Priest calls it faith. His hands are still shaking.

**A finished journey**

> The Knight went down to seal the dungeon. It took nineteen lives and one Ancient Plate Mail.
> At the Iron Citadel he stood with nine health and did not rest. In the Abyss he gambled on a strange altar, and it cursed him, and he laughed.
> On the last floor the door closed behind him. He had always meant to seal it. He had only been wrong about which side he'd be on.

**That Knight, met later by your Wizard**

> "Nineteen times I died getting here. You look like you'll need twenty."

##### Why not AI-written stories

I'd skip it for now.

* **Apple's on-device AI** is free and works offline, but only on phones with Apple Intelligence. The game supports iOS 18.6, so some players' phones won't have it. We'd need the handwritten version anyway.
* **Online AI** costs money for every story, fails without a connection, and sends play data to a server, which means changing the privacy policy.
* Either one can write something off, wrong, or bland, and nobody checks it before a player reads it.

The deeds would also be the right input for AI later, so this choice closes no doors.

#### The journey

##### Why 70 floors and then one more

Seventy is the whole map: seven zones of 10 floors, so every zone gets its boss and all seven new backgrounds get seen. As a bare number it looks random, though, so the ending isn't a number. After the Hell's Gate boss the floor counter just says **THE LAST FLOOR**, and the Keeper is waiting. It's the game's title paying off.

A hundred was the other option. It would need three more zones, or a Hell's Gate 40 floors long, so 100 stays a milestone in Endless.

THE LAST FLOOR should feel like its own place. Step 1 can use the Hell's Gate boss room until it has its own art.

 I simulated journeys using the game's real combat numbers:

* **First hero to floor 50:** about 1.5 to 3 hours of active play
* **First hero to floor 70:** about 2 to 5 hours
* **First hero to floor 100:** about 3 to 7 hours

Going to 70 adds up to about two hours over stopping at 50, and lands on a real climax. The simulation is simplified (no floor events or raids), so trust the comparisons more than the exact hours. For the later heroes below, I assumed half of each finish's shards get spent.

##### Problem 1: later heroes would be a walkover (solved: start with nothing)

Gear and soul shards used to carry over. Josh retired a maxed hero on floor 192 and said restarting "felt like cheating". The simulation agrees: a maxed player reaches the ending in about three minutes, and stronger enemies don't fix it. At double strength it's still three minutes, and at four times it's five hours, because it depends entirely on what you own.

**Starting with nothing.** A new hero's journey starts with no gold, gear, shards, shard upgrades or legacy bonuses.

* **Nothing is lost.** Gold and gear wait in the vault. Shards, shard upgrades and legacy bonuses stay owned and simply don't count. It all comes back in Endless, whether that's a new run or carrying on after an ending.
* **Falling isn't starting over.** RESTART keeps the gold, upgrades and gear this journey has earned.
* **No PRESTIGE button on a journey**, only RETIRE. It would take your gear and give back shards you can't use yet.
* **Shards earned on a journey** can be spent any time, and count in Endless. The Prestige tab says so.
* **The daily crate** is sized by this journey's own depth. One sized for floor 190 would pay for all the early upgrades on day one.
* **Things bought with real money** (Remove Ads, Night Watch) work everywhere. Neither gives power.

**No strength increase per ending.** The earlier plan had +15%. Without carried power it isn't needed: from zero, each hero takes roughly 2 to 4 hours by themselves, about 21 hours for all eight. Even +3% per hero makes that 28 hours, and +5% makes it 36.

Those hours are for a player who rarely uses REST mid-fight. One who rests before a killing blow needs about an hour to an hour and a half per hero.

**Shrines fit too** (checked 2026-12-28 with the depth-based prices). A hero from zero can pay for about half the shrines they meet if they spend everything on upgrades, and over 90% if they keep one shrine's price back. On floors 61 to 70 that's about 730 gold for +21 ATK on a hero with about 70. In the simulation shrines shorten a journey by roughly a fifth. The price follows this journey's own gold bonus, because Gold Rush doesn't count here.

##### Problem 2: REST would spoil the final fight

REST works at any moment, even in the middle of a fight, and heals you to full. That would take all the danger out of the Keeper. So on THE LAST FLOOR there's **no resting**. The camp after the Hell's Gate boss is your last one, and says so: "The door only opens one way."

##### Problem 3: the hero could finish while you're asleep

Heroes keep climbing while the app is closed. On a journey they'd stop outside THE LAST FLOOR and wait: "Your Knight has reached the last door." That's also a much better notification than "your camp report is ready".

#### Endless

* It's today's game: start at floor 1, no last floor, greed and all.
* It has no Keeper and no LAST FLOOR. After floor 70 the seven zones repeat, so you see all the backgrounds again instead of Hell's Gate forever. Enemies keep getting stronger by floor, as they do now. The monsters repeat too, but past floor 70 they fight with Hell's Gate strength (`Journey.strength`). With their own numbers, a floor 71 Slime has less than half the strength of a floor 70 enemy, and Endless would get easier as it began.
* It unlocks with your first ending. After that you choose JOURNEY or ENDLESS when you start a run.
* Right after an ending, that hero can also keep going down into Endless from floor 71 with everything they have.
* The existing "deepest floor" leaderboard and the floor 100 achievement keep working, and now they belong to Endless.

#### Players who already have the game

The rule: nobody loses anything, and nobody has to re-earn anything.

* **Everything carries over:** shards, upgrades, gear, codex, cellar, Hall of the Fallen, and legacy bonuses already claimed.
* **In the middle of a run, on floors 1 to 70:** that run becomes the hero's journey, on the same floor, with all its gear, gold and power. Only the next hero starts with nothing.
* **In the middle of a run, on floor 71:** the hero is at THE LAST FLOOR.
* **In the middle of a run, deeper than 71:** it becomes an Endless run, on the same floor, and the hero gets their ending.
* **Already beaten floor 70 with any hero:** Endless is open from the start.
* **Credit for past heroes:** the save only stores one "deepest floor" for the whole account, not one per hero. We can credit the current hero from this run, and others from the Hall of the Fallen, which remembers the last 50 falls. Older finishes can't be traced to a hero, so those players keep Endless but not that ending.

Two things in today's game work against an eight-hero goal and should change with this:

* **NEW HERO on the title screen erases shards, upgrades and gear.** Someone who just finished the Soldier could easily tap it and lose everything. It should switch heroes and keep progress, with a full erase moved to Settings.
* **Legacy bonuses can be claimed by retiring at floor 5.** New ones should come from finishing. Bonuses already claimed stay.

Finished heroes and tales get their own storage, like the codex, so no reset can wipe them.

#### Build order

Each step can ship by itself.

1. **Journey and Endless.** The last floor, mode choice, save changes, waiting at the door, no rest on THE LAST FLOOR, NEW HERO fix. The ending is a simple screen with the hero's handwritten text.
2. **Tales.** Deeds, the line picker, camp lines, tombstone text, the full tale at the end.
3. **Keepers.** Your finished hero as the boss of THE LAST FLOOR, the Keeper's line, the last page.

Step 1 alone doesn't give people a strong reason to finish all eight. I'd build in this order but announce it as one big update once step 3 is in.

**Staying out of the way:** several pieces of work change the battle screen, so step 1 goes last: scrolling backgrounds and boss rooms, then new enemies per level, then the Duo-only layout, then this.

**Building on the Duo layout:** it will pick each enemy one floor ahead and save it, instead of choosing at random on spawn. So:

* The pick after floor 70 is the Keeper on a journey, and a normal enemy in Endless.
* Which hero is the Keeper gets saved with that pick, so a relaunch can't change it.
* Switching hero or mode, restarting, or prestiging picks again. Offline play and old saves with no saved pick need to be covered too.

**Tests:**

* New: the journey goes from floor 70 to THE LAST FLOOR and ends there, offline play stops at the door, each kind of old save loads correctly, no tale ever has a blank in it.
* Need updating: `SaveStateTests`, `NextBossTests` and `HallOfTheFallenTests`.

**How we'll know it worked:** count journeys finished, which hero is started after an ending, and Endless runs. The number that matters is how many people who finish one hero start a second. Tales stay on the phone and are never sent.

**A good first piece for you:** the line picker in step 2. It's a small function with no screens involved: facts in, sentence out. With your QA background, write the tests first, like "a line that needs a nemesis is never picked when there isn't one."

### Phase 6 — Bringing players back — 💡 ideas, nothing agreed or built

Ranked 2026-12-29 by likely effect for the work. The order is judgment, not data: item 1 is there to check it. The crate and return reminders (3g) ship in 2.1.0 and aren't repeated here.

1. **Look at the numbers we already collect.** Small, no code. Day 1 and day 7 retention, and where first sessions end, from `session_ended`, `hero_died`, `tutorial_step` and `supply_crate_claimed`. Needs Josh's PostHog login. If most players leave in the first ten minutes, nothing below matters as much as fixing that.
2. **Crates that pile up.** Small. Unopened crates wait, up to three. Someone back after a few days finds a pile instead of one, and nobody is punished for missing a day. Needs a change to `claimSupplyCrate` (which day each crate belongs to, what the double-it ad pays) and new tests.
3. **Home Screen widget.** Medium. The hero, their floor, and whether the crate is in. It reaches players who said no to notifications. Needs a widget target and an App Group, so the widget can read a small summary of the save.
4. **Tales and Keepers.** Large, already planned as Phase 5 steps 2 and 3. The strongest long-term reason to return: your finished hero is waiting at the bottom for the next one.
5. **iCloud save.** Medium. The save lives only on the phone, so a player who switches phones without restoring a backup starts from zero, and many won't. Needs the iCloud entitlement, a rule for two phones with different saves, and a line in the privacy policy.
6. **Dungeon of the Day.** Large. Everyone gets the same floors that day, one try, one daily leaderboard. Game Center challenges between friends can be built on that leaderboard. Needs repeatable randomness (floors use the system's random numbers today) and a fixed starting hero, so a maxed player has no edge.
7. **A weekly quest.** Small. One bigger goal beside the three dailies, paid in soul shards, for people who play at weekends. Reuses the quest code and needs its own weekly date key.
8. **An App Store event for the Keepers update.** Small, no code. Shows on the App Store to people who left as well as new players. Runs up to 31 days, needs artwork and Apple's approval.

Not recommended: login streaks, energy timers, or a reward for allowing notifications. The first two work by punishing people, which this game has avoided on purpose. Apple's guideline 5.1.2(i) rules out the third.

Paused, not listed: GO DARK (branch `feature/power-save`), which keeps people playing longer rather than bringing them back.

---

## 5. Technical notes

### Files in play
- `DungeonGame.swift` — the model. All combat/economy/state changes live here.
- `CombatScene` (`SoldierAnimationScene.swift`) — callback-driven; add the tap target + tap juice.
- `Screens/GameView.swift` — `GameView` owns the loop (`.task` calling `tick()`), wires combat callbacks, hosts overlays. The battle UI lives in `Battle/BattleViews.swift`; shared styling in `Theme/Theme.swift`.

### The duplicated-combat-logic problem (fix in 1a)
Combat rules are currently written **three times**: `doCombatTick()` (live), `simulateOffline()` (offline), and `estimatedSecondsUntilFirstDeath()` (death-notification timing). Any combat change must touch all three or they silently drift. Phase 1a extracts the shared *formulas* (enemy scaling, gold reward) into single helpers so the rules live in one place. We deliberately do **not** merge the whole loop — the offline sim is intentionally headless/simplified (no callbacks, no crit) for speed. We only de-duplicate the formulas, not the orchestration. (Keep it simple — no over-engineering.)

### Persistence
`SaveData` is versioned with optional fields for backward compatibility. New state (`greedMultiplier`, `bankedGold`, `atRiskGold`) is added as **optional** fields so existing saves load cleanly. Migration: an old save with a single `gold` value maps to `bankedGold = gold`, `atRiskGold = 0`.

### Offline sim under the new model
Offline play is the idle baseline (no taps). Decision: the offline sim **auto-rests at every rest site** — it banks conservatively rather than gambling on the player's behalf. So offline can't lose at-risk gold to a death it didn't choose. A hero who was already dead when the player left doesn't get this: that death still costs the pot. (Tunable; the alternative is an "auto-push" prestige upgrade later.)

---

## 6. Open questions / tuning knobs

These need playtesting — don't treat the numbers above as final:
1. **Is at-risk gold spendable?** (Recommended: no — it's the core tension. Fallback: yes-but-wiped-on-death if it frustrates.)
2. **Greed curve:** +0.1/floor and ×5.0 cap are guesses. Tune against how a real run feels.
3. **Rest-site cadence:** every boss to start. Should deep floors really get rarer rest sites?
4. **Tap damage:** flat `heroAtk` per tap to start. May need a combo/Focus system (Phase 2) if mashing feels mindless.
