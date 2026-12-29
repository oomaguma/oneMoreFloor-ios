// BattleViews.swift
// Everything on the battle tab: the full-bleed arena, floating HUD (header,
// greed gauge, versus bars), the strike/ability thumb zone, active effects,
// consumables, and floor event cards.

import SwiftUI
import SpriteKit

// MARK: - Battle Tab
//
// The glow-up layout. The old screen stacked five equal-weight bordered cards
// with the art squeezed into a 230pt letterbox in the middle — it read like a
// settings page. Now the dungeon *is* the screen:
//
//   ┌──────────────────────────────┐
//   │ header (floor, best, gold)   │  ← floats over the art
//   │ greed gauge + REST           │  ← top of screen, far from the thumb
//   │ hero HP  ⚔  enemy HP         │  ← fighting-game style, over the sprites
//   │                              │
//   │     full-bleed dungeon       │  ← tap anywhere here to strike
//   │                              │
//   ├──────────────────────────────┤
//   │ effects / consumables        │
//   │ [ability] [   STRIKE     ]   │  ← thumb zone: intended actions only
//   └──────────────────────────────┘
//
// On AUTO nobody strikes by hand, so STRIKE leaves and everything that's left
// shares one short row (AutoDockView). The fight gets the difference.
//
// Tap-zone rule (from OVERHAUL.md) still holds: REST lives at the top, so a
// player mashing STRIKE at the bottom can never bank by accident.

struct BattleTabView: View {
    let game: DungeonGame
    let combatScene: CombatScene
    let spriteOpacity: Double
    @Binding var autoBattle: Bool
    let onSettings: () -> Void
    let onStore: () -> Void
    /// Opens the list of blessings and curses.
    let onEffects: () -> Void
    // Bumped by GameView's combat callbacks; each bump plays one shake / flash.
    let shakeTrigger: Int
    let hurtTrigger: Int
    /// First-session tutorial progress (persisted by GameView).
    @Binding var tutorialStepRaw: Int
    /// The one-time hint to show right now, if any (GameView decides; see
    /// Onboarding/Hints.swift). Only ever one, and never during the tutorial.
    var hint: GameHint? = nil
    /// Offer NOTIFY ME on the hint about climbing while away (iOS hasn't asked yet).
    var canOfferNotifications = false
    /// GOT IT on a hint.
    var onHintGotIt: (GameHint) -> Void = { _ in }
    /// A hint's extra button: OPEN HERO (spendGold) or NOTIFY ME (awayClimb).
    var onHintAction: (GameHint) -> Void = { _ in }
    /// REST in the greed gauge (GameView also uses it to finish the low-HP hint).
    var onRest: (() -> Void)? = nil

    /// An iPhone Duo that's closed, or open and sideways: smaller HUD, health bars at the bottom.
    @Environment(\.isCompactHUD) private var compact
    /// Closed *and* sideways: even less height, so effects and vials share a row.
    @Environment(\.isFoldedSideways) private var foldedSideways

    /// The left half of an open, sideways Duo, where the fight is. 0 elsewhere.
    @Environment(\.fightMargin) private var fightMargin
    /// How tall the rows under the arena are. On that Duo they only take up the
    /// right half, so the dungeon reaches down behind them to the tab bar.
    @State private var controlsHeight: CGFloat = 0
    /// Goes up each time someone taps AUTO while it's locked, to say how to open it.
    @State private var lockedAutoTaps = 0
    @State private var showsAutoLock = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var tutorialStep: TutorialStep { TutorialStep(rawValue: tutorialStepRaw) ?? .done }

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                // One group, so all four layers stay the same size as each other.
                ZStack {
                    // 1. The dungeon itself, edge to edge (shakes on big hits).
                    ArenaSceneView(scene: combatScene, opacity: spriteOpacity, shakeTrigger: shakeTrigger)

                    // 2. Greed heat — the screen literally heats up as greed climbs.
                    GreedHeatOverlay(fraction: greedFraction(game))

                    // 3. Red edge flash when the hero takes a hit.
                    HurtFlashOverlay(trigger: hurtTrigger)

                    // 4. Tap catcher: the open dungeon is a giant strike button.
                    //    Disabled during a heavy telegraph so mashing can't
                    //    accidentally "strike through" — that choice must be deliberate.
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture {
                            guard !autoBattle, !game.incomingHeavy else { return }
                            performStrike(game: game, combatScene: combatScene)
                        }
                        .ignoresSafeArea(edges: .horizontal)
                }
                // A negative margin: this much taller than the space it's given.
                .padding(.bottom, fightMargin > 0 ? -controlsHeight : 0)

                // 5. The HUD, floating over the art.
                VStack(spacing: compact ? 6 : 10) {
                    BattleHeaderView(game: game, autoBattle: $autoBattle,
                                     celebratesAuto: hint == .autoBattle,
                                     onLockedAuto: { lockedAutoTaps += 1 },
                                     onSettings: onSettings, onStore: onStore)
                    GreedGaugeView(game: game, onRest: {
                        if let onRest { onRest() } else { game.rest() }
                    })
                    if let floors = game.hordeDrums {
                        HordeDrumsView(floorsLeft: floors)
                            .allowsHitTesting(false)
                            .transition(.scale.combined(with: .opacity))
                    }
                    // Tutorial: explain greed and the at-risk pot right under
                    // the gauge, the moment each one starts to matter.
                    if tutorialStep == .greed {
                        CoachBubble(icon: "flame.fill", title: "GREED RISING",
                                    message: "Every floor without resting raises it: more gold, better loot.",
                                    tint: Theme.Palette.flame, pointsUp: true,
                                    onGotIt: { tutorialStepRaw = TutorialStep.atRisk.rawValue })
                    } else if tutorialStep == .atRisk {
                        CoachBubble(icon: "bag.fill", title: "GOLD AT RISK",
                                    message: "It's only yours once you bank it at a camp. Fall, and it's gone.",
                                    tint: Theme.Palette.gold, pointsUp: true,
                                    onGotIt: { tutorialStepRaw = TutorialStep.campAhead.rawValue })
                    }
                    // Post-tutorial hints about things at the top of the
                    // screen (REST, AUTO) sit up here, pointing at them.
                    if showsAutoLock {
                        CoachBubble(icon: "lock.fill", title: "AUTO IS LOCKED",
                                    message: "Beat the first boss, on floor \(DungeonGame.autoUnlockBossFloor).",
                                    tint: Theme.Palette.dust, pointsUp: true)
                    } else if let hint, hint == .lowHealth || hint == .autoBattle || hint == .awayClimb {
                        hintBubble(hint)
                    }
                    if !compact {
                        VersusBarsView(game: game)
                            .allowsHitTesting(false)   // taps fall through to the strike catcher
                    }
                    if game.incomingHeavy {
                        HeavyWarningView()
                            .allowsHitTesting(false)
                            .transition(.scale.combined(with: .opacity))
                    }
                    // On the open Duo the next enemy stands right above the
                    // buttons, so those tips go over its head instead. Down
                    // there they'd cover its name.
                    if fightMargin > 0 { thumbZoneTips }
                    Spacer(minLength: 0)
                        .frame(maxWidth: .infinity)
                        .overlay { nextEnemyForVoiceOver }
                    // Tips about the buttons sit right above them.
                    if fightMargin == 0 { thumbZoneTips }
                    // With the compact HUD the health bars go under the fighters'
                    // feet. Up top they'd cover their faces. (On the open Duo the
                    // fighters are in the other half: see underTheFight.)
                    if compact && fightMargin == 0 {
                        VersusBarsView(game: game)
                            .allowsHitTesting(false)
                            .padding(.bottom, 4)
                    }
                }
                .padding(.horizontal, 12)
                .animation(.spring(response: 0.3), value: game.incomingHeavy)
                .animation(.spring(response: 0.3), value: game.hordeDrums)
                .animation(.spring(response: 0.35), value: tutorialStepRaw)
                .animation(.spring(response: 0.35), value: hint)
                .animation(.spring(response: 0.35), value: showsAutoLock)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            VStack(spacing: 0) {
                let docksForAuto = autoBattle && fightMargin == 0
                if fightMargin == 0 && !docksForAuto { statusRows }

                // The thumb zone: ability + strike, side by side.
                Group {
                    if docksForAuto {
                        AutoDockView(game: game, onEffects: onEffects)
                    } else {
                        ActionRowView(game: game, combatScene: combatScene, autoBattle: autoBattle)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, compact ? 2 : 6)
                .padding(.bottom, compact ? 8 : 10)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { controlsHeight = $0 }
        }
        .background(Theme.Palette.abyss)
        .overlay(alignment: .bottomLeading) { underTheFight }
        // STRIKE coming or going changes how tall the arena is. The fight
        // settles into its new height instead of jumping there.
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: autoBattle)
        .task(id: lockedAutoTaps) {
            // Long enough to read one line. Tapping again starts over.
            guard lockedAutoTaps > 0 else { return }
            showsAutoLock = true
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { showsAutoLock = false }
        }
    }

    /// Secondary status — run buffs + consumables, kept out of the tap zone.
    private var statusRows: some View {
        let layout = foldedSideways ? AnyLayout(HStackLayout(spacing: 0))
                                    : AnyLayout(VStackLayout(spacing: 0))
        return layout {
            ActiveEffectsBarView(game: game, onOpen: onEffects)
            // Where the two share a row, the vials get the width they need first.
            ConsumablesBarView(game: game).layoutPriority(1)
        }
    }

    // MARK: - The open Duo's left half

    /// What belongs with the fighters goes under their feet: health bars, then
    /// effects and vials. It hangs in the margin GameView leaves for the fight.
    @ViewBuilder private var underTheFight: some View {
        if fightMargin > 0 {
            VStack(spacing: 2) {
                VersusBarsView(game: game)
                    .allowsHitTesting(false)
                    .padding(.horizontal, 20)
                statusRows
            }
            // From just below the feet down to the tab bar.
            .frame(minHeight: 106, alignment: .top)
            .frame(width: fightMargin)
            .frame(maxWidth: .infinity, alignment: .leading)
            .ignoresSafeArea(edges: .leading)
        }
    }

    /// The waiting enemy is drawn inside the SpriteKit scene, where VoiceOver
    /// can't see it. This invisible stand-in covers its spot and says who it is.
    @ViewBuilder private var nextEnemyForVoiceOver: some View {
        if fightMargin > 0 {
            Color.clear
                .allowsHitTesting(false)
                .accessibilityElement()
                .accessibilityLabel(game.nextEnemyIsBoss ? "Next, boss: \(game.nextEnemyLabel)"
                                                         : "Next: \(game.nextEnemyLabel)")
        }
    }

    // MARK: - Hint bubbles

    /// Tips about the thumb zone: STRIKE, DODGE, the ability button, the HERO tab.
    @ViewBuilder private var thumbZoneTips: some View {
        // Tutorial: the very first thing to learn, pointing down at STRIKE.
        if tutorialStep == .strike && game.canTap && !autoBattle {
            CoachBubble(icon: "hand.tap.fill", title: "TAP TO STRIKE",
                        message: "Hit STRIKE, or tap anywhere in the dungeon.",
                        tint: Theme.Palette.blood)
                .padding(.bottom, 6)
        }
        if let hint, hint == .dodge || hint == .spendGold || hint == .ability {
            hintBubble(hint)
                .padding(.bottom, 6)
        }
    }

    /// The coach bubble for each one-time hint. Copy is short on purpose: one
    /// line of "what", one of "why", read in a second mid-fight.
    @ViewBuilder
    private func hintBubble(_ hint: GameHint) -> some View {
        switch hint {
        case .dodge:
            // No GOT IT: it finishes when the player answers the heavy, and
            // a bubble without buttons lets taps fall through to DODGE/STRIKE.
            CoachBubble(icon: "figure.run", title: "HEAVY ATTACK!",
                        message: "DODGE to take no damage, or STRIKE through and take a double hit.",
                        tint: Theme.Palette.frost)
        case .lowHealth:
            CoachBubble(icon: "heart.fill", title: "LOW HEALTH",
                        message: "REST up top heals you to full and banks your gold. Greed resets.",
                        tint: Theme.Palette.blood, pointsUp: true,
                        onGotIt: { onHintGotIt(.lowHealth) })
        case .spendGold:
            CoachBubble(icon: "arrow.up.circle.fill", title: "SPEND YOUR GOLD",
                        message: "Banked gold buys upgrades that make your hero stronger for good.",
                        tint: Theme.Palette.gold,
                        onGotIt: { onHintGotIt(.spendGold) },
                        actionTitle: "OPEN HERO",
                        onAction: { onHintAction(.spendGold) })
        case .ability:
            let ability = game.ability
            CoachBubble(icon: ability.icon, title: "\(ability.name.uppercased()) READY",
                        message: "\(ability.blurb). Tap the glowing button beside STRIKE.",
                        tint: Theme.Palette.flame,
                        onGotIt: { onHintGotIt(.ability) })
        case .autoBattle:
            CoachBubble(icon: "play.fill", title: "AUTO UNLOCKED",
                        message: "The first boss is down. Flip AUTO up top and your hero fights hands-free.",
                        tint: Theme.Palette.life, pointsUp: true,
                        onGotIt: { onHintGotIt(.autoBattle) })
        case .awayClimb:
            let hours = Int(DungeonGame.offlineCapSeconds / 3600)
            CoachBubble(icon: "moon.stars.fill", title: "THE CLIMB GOES ON",
                        message: canOfferNotifications
                            ? "Your hero climbs for \(hours)h while you're away. Want a ping when the camp report's ready?"
                            : "Your hero climbs for \(hours)h while you're away.",
                        tint: Theme.Palette.life, pointsUp: true, hasArrow: false,
                        onGotIt: { onHintGotIt(.awayClimb) },
                        actionTitle: canOfferNotifications ? "NOTIFY ME" : nil,
                        onAction: canOfferNotifications ? { onHintAction(.awayClimb) } : nil)
        }
    }
}

/// One hero strike plus its feedback. Shared by the STRIKE button and the
/// tap-anywhere dungeon so both feel identical.
func performStrike(game: DungeonGame, combatScene: CombatScene) {
    guard game.canTap else { return }
    game.playerStrike()
    combatScene.tapFeedback()
    Haptics.impact(.light)
}

/// How far greed is from ×1.0 toward its cap, as 0…1. Drives every greed visual.
func greedFraction(_ game: DungeonGame) -> Double {
    let span = game.effectiveGreedCap - 1.0
    guard span > 0 else { return 0 }
    return min(1.0, max(0, (game.greedMultiplier - 1.0) / span))
}

// MARK: - Arena Scene (full-bleed)

/// The SpriteKit fight, stretched edge to edge and under the status bar. The
/// bottom fades into the page so there's no hard "box" edge, and a dark wash
/// at the top keeps the floating HUD readable.
/// Shared by the battle screen (CombatScene) and hordes (HordeScene).
///
/// It ignores the side safe areas as well as the top. On an unfolded iPhone Duo
/// the fight's half is a leading margin (see GameView.fittedGame), and on a
/// folded, sideways one there's a margin beside the camera. The dungeon runs
/// under both. Other devices have no side margins.
struct ArenaSceneView: View {
    let scene: SKScene
    let opacity: Double
    let shakeTrigger: Int

    /// Settings > Accessibility > Motion. Shaking the whole screen is exactly
    /// what it's there to stop. The haptics and red flash still mark the hit.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        SpriteView(scene: scene, options: [.allowsTransparency])
            .opacity(opacity)
            // Screen shake: a quick, decaying side-to-side jolt per trigger bump.
            .keyframeAnimator(initialValue: CGFloat(0), trigger: shakeTrigger) { content, x in
                content.offset(x: reduceMotion ? 0 : x)
            } keyframes: { _ in
                KeyframeTrack {
                    LinearKeyframe(7, duration: 0.035)
                    LinearKeyframe(-6, duration: 0.05)
                    LinearKeyframe(4, duration: 0.05)
                    LinearKeyframe(-2, duration: 0.05)
                    LinearKeyframe(0, duration: 0.05)
                }
            }
            .fadingBottomEdge()
            // Darken the top so the HUD text sits on calm ground.
            .overlay(alignment: .top) {
                LinearGradient(colors: [.black.opacity(0.75), .clear],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: 220)
                    .allowsHitTesting(false)
            }
            .ignoresSafeArea(edges: [.top, .horizontal])
    }
}

private extension View {
    /// Melts the bottom edge into the page background. The dungeon and the
    /// glows on top of it all use this one fade. If a glow skipped it, its
    /// colour would stop in a hard line below the floor that already faded.
    func fadingBottomEdge() -> some View {
        mask(
            LinearGradient(stops: [.init(color: .black, location: 0),
                                   .init(color: .black, location: 0.90),
                                   .init(color: .clear, location: 1)],
                           startPoint: .top, endPoint: .bottom)
        )
    }
}

// MARK: - Greed Heat Overlay

/// The deeper (greedier) you go, the hotter the screen gets: an ember-red
/// vignette creeps in from the edges and embers start rising. At ×1.0 it's
/// invisible; near the cap the whole dungeon is glowing. You *feel* the risk
/// without reading a number.
struct GreedHeatOverlay: View {
    let fraction: Double

    var body: some View {
        GeometryReader { geo in
            ZStack {
                RadialGradient(colors: [.clear, Theme.greedColor(fraction).opacity(0.55)],
                               center: .center,
                               startRadius: geo.size.width * 0.35,
                               // The width only wins on an open, sideways Duo, where
                               // the arena is wider than it is tall.
                               endRadius: max(geo.size.height * 0.75, geo.size.width * 0.6))
                    .opacity(fraction)
                // Reuse the title screen's embers; they fade in with greed.
                EmberFieldView(size: geo.size)
                    .opacity(min(1, fraction * 1.5))
            }
            .animation(.easeInOut(duration: 0.6), value: fraction)
        }
        .fadingBottomEdge()
        .ignoresSafeArea(edges: [.top, .horizontal])
        .allowsHitTesting(false)
    }
}

// MARK: - Hurt Flash Overlay

/// A brief red pulse around the screen edges when the hero is hit.
struct HurtFlashOverlay: View {
    let trigger: Int

    var body: some View {
        GeometryReader { geo in
            RadialGradient(colors: [.clear, Theme.Palette.blood.opacity(0.5)],
                           center: .center,
                           startRadius: geo.size.width * 0.45,
                           endRadius: max(geo.size.height * 0.70, geo.size.width * 0.6))
        }
        .fadingBottomEdge()
        .keyframeAnimator(initialValue: 0.0, trigger: trigger) { content, opacity in
            content.opacity(opacity)
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(1.0, duration: 0.05)
                LinearKeyframe(0.0, duration: 0.35)
            }
        }
        .ignoresSafeArea(edges: [.top, .horizontal])
        .allowsHitTesting(false)
    }
}

// MARK: - Battle Header

/// Floor + zone on the left (with your personal-best marker), currencies and
/// quick controls on the right. Floats over the dungeon art.
struct BattleHeaderView: View {
    let game: DungeonGame
    @Binding var autoBattle: Bool
    /// AUTO just opened: the switch bounces while the bubble talks about it.
    var celebratesAuto = false
    /// Someone tapped AUTO before earning it.
    var onLockedAuto: () -> Void = {}
    let onSettings: () -> Void
    let onStore: () -> Void

    @Environment(\.isCompactHUD) private var compact

    var body: some View {
        if compact { compactLayout } else { fullLayout }
    }

    /// Two thin rows for the iPhone Duo's short poses: where you are and
    /// the controls, then your record and the next boss.
    private var compactLayout: some View {
        VStack(spacing: 4) {
            HStack(spacing: 6) {
                floorNumber
                zoneName
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                // Never squeezed: a long zone name shrinks first.
                Group {
                    currencies
                    controls
                }
                .fixedSize()
            }
            HStack(spacing: 8) {
                bestMarker
                    .lineLimit(1)
                Spacer(minLength: 0)
                NextBossPreview(game: game)
            }
        }
    }

    private var fullLayout: some View {
        HStack(alignment: .top) {
            // Floor block.
            VStack(alignment: .leading, spacing: 2) {
                floorNumber
                zoneName
                bestMarker
                // What's waiting at the bottom of this zone.
                NextBossPreview(game: game)
                    .padding(.top, 4)
            }

            Spacer()

            // Controls + currencies.
            VStack(alignment: .trailing, spacing: 8) {
                controls
                currencies
            }
        }
    }

    // MARK: Pieces (shared by both layouts)

    private var floorNumber: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            // THE LAST FLOOR has no number, so its name is all there is.
            if !game.isOnLastFloor {
                Text("FLOOR")
                    .font(Theme.Fonts.label(compact ? 10 : 11))
                    .tracking(compact ? 1 : 2)
                    .foregroundStyle(Theme.Palette.dust)
            }
            Text(game.floorLabel)
                .font(Theme.Fonts.number(game.isOnLastFloor ? (compact ? 18 : 26) : (compact ? 24 : 34)))
                .foregroundStyle(Theme.Palette.parchment)
                .gameShadow(compact ? 2 : 3)
                .contentTransition(.numericText())
                .animation(.spring(response: 0.4), value: game.currentFloor)
        }
        .fixedSize()
        .accessibilityElement(children: .combine)   // "Floor 34", not two stops
    }

    private var zoneName: some View {
        Text("\(Image(systemName: game.currentZone.icon)) \(game.currentZone.shortName)")
            // Otherwise VoiceOver reads the symbol's name too ("Tornado Abyss").
            .accessibilityLabel(game.currentZone.name)
            .font(Theme.Fonts.label(compact ? 11 : 12))
            .foregroundStyle(Theme.Palette.dust)
            .gameShadow(1)
    }

    private var controls: some View {
        HStack(spacing: compact ? 6 : 8) {
            autoSwitch
            iconButton("gearshape.fill", label: "Settings", tint: Theme.Palette.dust, action: onSettings)
            iconButton("cart.fill", label: "Store", tint: Theme.Palette.gold, action: onStore)
        }
    }

    /// Hands-free fighting. It's the only way in and out of AUTO, so it stays put
    /// in every layout. Until the first boss falls it wears a lock. It still takes
    /// taps then, because a tap is how you find out what opens it.
    private var autoSwitch: some View {
        let locked = !game.isAutoUnlocked
        let lit = autoBattle || celebratesAuto
        return Button {
            if locked { onLockedAuto() } else { autoBattle.toggle() }
            Haptics.impact(.light)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: locked ? "lock.fill" : autoBattle ? "play.fill" : "hand.tap.fill")
                    .font(.system(size: 11, weight: .bold))
                    .symbolEffect(.bounce, options: .repeat(.periodic(delay: 0.8)), isActive: celebratesAuto)
                Text("AUTO").font(Theme.Fonts.label(11))
            }
            .foregroundStyle(lit ? Theme.Palette.life : Theme.Palette.dust)
            .opacity(locked ? 0.6 : 1)
            .padding(.horizontal, compact ? 8 : 10)
            .frame(height: buttonSize)
            .gamePanel(tint: lit ? Theme.Palette.life : Theme.Palette.stoneEdge,
                       cornerRadius: 10, translucent: true)
        }
        .buttonStyle(.plain)
        // The states differ only by color and icon, so say which it is.
        .accessibilityLabel("Auto battle")
        .accessibilityValue(locked ? "Locked" : autoBattle ? "On" : "Off")
        .accessibilityHint(locked ? "Beat the first boss, on floor \(DungeonGame.autoUnlockBossFloor), to unlock" : "")
    }

    private var currencies: some View {
        HStack(spacing: compact ? 6 : 8) {
            currencyPill(icon: "circle.fill", name: "gold", value: game.gold, color: Theme.Palette.gold)
            currencyPill(icon: "diamond.fill", name: "soul shards", value: game.soulShards, color: Theme.Palette.shard)
        }
    }

    private var buttonSize: CGFloat { compact ? 30 : 32 }

    /// "Goal gradient" nudge: how close you are to your deepest floor ever.
    /// Being 2 floors from a record is the most "one more floor" moment there is.
    /// Hidden until the record means something (floor 5+), so a brand-new
    /// player isn't shown "NEW BEST" on every single floor.
    @ViewBuilder private var bestMarker: some View {
        let best = game.deepestFloorEver
        if game.isOnLastFloor {
            EmptyView()   // nothing left to count down to
        } else if game.runMode == .journey && best > Journey.numberedFloors {
            // A record from Endless can't be beaten on a journey, so this one
            // counts down to the end instead.
            Label("\(Journey.lastFloor - game.currentFloor) to \(Journey.lastFloorName)", systemImage: "flag.checkered")
                .font(Theme.Fonts.label(11))
                .foregroundStyle(Theme.Palette.dust.opacity(0.85))
                .gameShadow(1)
        } else if best >= 5 {
            if game.currentFloor >= best {
                Label("NEW BEST", systemImage: "crown.fill")
                    .font(Theme.Fonts.label(11))
                    .foregroundStyle(Theme.Palette.gold)
                    .gameShadow(1)
            } else {
                Label("BEST \(best) · \(best - game.currentFloor) to go", systemImage: "flag.fill")
                    .font(Theme.Fonts.label(11))
                    .foregroundStyle(Theme.Palette.dust.opacity(0.85))
                    .gameShadow(1)
            }
        }
    }

    /// A button that's only a picture, so `label` is the name VoiceOver reads.
    private func iconButton(_ name: String, label: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: name)
                .font(.system(size: compact ? 13 : 15, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: buttonSize, height: buttonSize)
                .gamePanel(cornerRadius: 10, translucent: true)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func currencyPill(icon: String, name: String, value: Int, color: Color) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(color)
            Text("\(value)")
                .font(Theme.Fonts.number(compact ? 12 : 14))
                .foregroundStyle(color)
                .contentTransition(.numericText())
                .animation(.spring(response: 0.3), value: value)
        }
        .padding(.horizontal, compact ? 7 : 10)
        .frame(height: compact ? 24 : 26)
        .gamePanel(cornerRadius: 13, translucent: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(value) \(name)")
    }
}

// MARK: - Greed Gauge

/// The push-your-luck dashboard, promoted from a thin bar to the star of the
/// HUD. Flame + multiplier (color heats up with greed), the at-risk pot (bounces
/// when it grows), and REST — the cash-out — up here, away from the thumb.
struct GreedGaugeView: View {
    let game: DungeonGame
    var onRest: () -> Void

    @Environment(\.isCompactHUD) private var compact

    var body: some View {
        let f = greedFraction(game)
        let heat = Theme.greedColor(f)

        HStack(spacing: 12) {
            // Flame grows and starts pulsing as greed climbs.
            Image(systemName: "flame.fill")
                .font(.system(size: compact ? 18 : 26, weight: .bold))
                .foregroundStyle(LinearGradient(colors: [Theme.Palette.ember, heat],
                                                startPoint: .top, endPoint: .bottom))
                .scaleEffect(0.85 + 0.35 * f)
                .symbolEffect(.pulse, isActive: f >= 0.5)
                .frame(width: compact ? 22 : 32)
                .gameShadow()
                .accessibilityHidden(true)   // the word GREED is right beside it

            // Multiplier + heat bar.
            VStack(alignment: .leading, spacing: compact ? 2 : 5) {
                HStack(alignment: .firstTextBaseline) {
                    Text("GREED")
                        .font(Theme.Fonts.label(11))
                        .tracking(1.5)
                        .foregroundStyle(Theme.Palette.dust)
                    Spacer(minLength: 4)
                    Text("×" + String(format: "%.1f", game.greedMultiplier))
                        .font(Theme.Fonts.number(compact ? 17 : 24))
                        .foregroundStyle(heat)
                        .gameShadow()
                        .contentTransition(.numericText())
                        .animation(.spring(response: 0.35), value: game.greedMultiplier)
                }
                GameBar(fraction: f, color: heat, height: compact ? 7 : 9, showsGhost: false)
                    .animation(.easeOut(duration: 0.3), value: f)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Greed, times \(String(format: "%.1f", game.greedMultiplier))")

            // The pot: what you stand to lose.
            VStack(spacing: 1) {
                HStack(spacing: 4) {
                    Image(systemName: "bag.fill")
                        .font(.system(size: compact ? 11 : 13, weight: .bold))
                    Text("\(game.atRiskGold)")
                        .font(Theme.Fonts.number(compact ? 15 : 18))
                        .contentTransition(.numericText())
                }
                .foregroundStyle(Theme.Palette.gold)
                .gameShadow()
                Text("AT RISK")
                    .font(Theme.Fonts.label(9))
                    .tracking(1)
                    .foregroundStyle(Theme.Palette.flame.opacity(0.9))
            }
            .frame(minWidth: 58)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(game.atRiskGold) gold at risk")
            // Bounce each time the pot grows — coins landing in the sack.
            .keyframeAnimator(initialValue: 1.0, trigger: game.atRiskGold) { content, s in
                content.scaleEffect(s)
            } keyframes: { _ in
                KeyframeTrack {
                    SpringKeyframe(1.25, duration: 0.10)
                    SpringKeyframe(1.0, duration: 0.25)
                }
            }

            // REST — bank the pot, heal, reset greed. Not in front of the Keeper.
            if game.canRest {
                Button(action: onRest) {
                    // Icon over text normally, side by side in the slim version.
                    let layout = compact ? AnyLayout(HStackLayout(spacing: 4)) : AnyLayout(VStackLayout(spacing: 1))
                    layout {
                        Image(systemName: "tent.fill").font(.system(size: compact ? 12 : 15, weight: .bold))
                        Text("REST").font(Theme.Fonts.label(10))
                    }
                    .foregroundStyle(restEnabled ? .white : Theme.Palette.ash)
                }
                .buttonStyle(ChunkyButtonStyle(face: restEnabled ? Theme.Palette.life.mix(with: .black, by: 0.25) : Theme.Palette.stoneHi,
                                               lip: restEnabled ? Theme.Palette.lifeDeep.mix(with: .black, by: 0.4) : .black,
                                               cornerRadius: 11, depth: 3))
                .frame(width: compact ? 66 : 56, height: compact ? 34 : 50)
                .disabled(!restEnabled)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, compact ? 5 : 10)
        .gamePanel(tint: heat.opacity(0.35 + 0.65 * f), translucent: true)
        // Swallow stray taps on the panel so they don't fall through as strikes.
        .contentShape(Rectangle())
        .onTapGesture { }
    }

    // Nothing to gain from resting at full HP with an empty pot, so dim it then.
    private var restEnabled: Bool {
        !game.isGameOver && (game.atRiskGold > 0 || game.heroHp < game.heroMaxHp)
    }
}

// MARK: - Versus Bars

/// Fighting-game health bars: hero on the left, enemy on the right, both
/// draining toward the middle. Names sit above the bars with a hard shadow.
struct VersusBarsView: View {
    let game: DungeonGame

    @Environment(\.isCompactHUD) private var compact

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            fighterPlate(name: game.character.name.uppercased(),
                         hp: game.heroHp, maxHp: game.heroMaxHp,
                         color: heroColor, nameColor: Theme.Palette.parchment,
                         badge: nil, mirrored: false)

            Text("VS")
                .font(Theme.Fonts.display(13))
                .foregroundStyle(Theme.Palette.dust)
                .gameShadow()
                .padding(.top, compact ? 10 : 14)
                .accessibilityHidden(true)

            // Between spawns there's no enemy yet (max HP 0) — the plate shows
            // "…" and an empty bar instead of a confusing "— 0 / 0".
            fighterPlate(name: game.displayMonsterMaxHp > 0 ? game.displayMonsterName.uppercased() : "…",
                         hp: game.displayMonsterHp, maxHp: game.displayMonsterMaxHp,
                         color: Theme.Palette.blood,
                         nameColor: game.displayIsBoss ? Theme.Palette.flame : Theme.Palette.parchment,
                         badge: game.displayIsBoss ? (game.bossStatusText ?? "BOSS") : nil,
                         mirrored: true)
        }
    }

    private func fighterPlate(name: String, hp: Int, maxHp: Int, color: Color, nameColor: Color,
                              badge: String?, mirrored: Bool) -> some View {
        let pct = maxHp > 0 ? Double(max(0, hp)) / Double(maxHp) : 0
        let hpText = Text(maxHp > 0 ? "\(max(0, hp)) / \(maxHp)" : " ")
            .font(Theme.Fonts.number(11))
            .foregroundStyle(Theme.Palette.parchment.opacity(0.75))
        return VStack(alignment: mirrored ? .trailing : .leading, spacing: 4) {
            HStack(spacing: 6) {
                // Compact saves a line by putting the numbers beside the name,
                // on the side nearest the VS.
                if mirrored, compact {
                    hpText.fixedSize().gameShadow(1)
                    Spacer(minLength: 0)
                }
                if mirrored, let badge { badgeView(badge) }
                Text(name)
                    .font(Theme.Fonts.display(compact ? 12 : 14))
                    .foregroundStyle(nameColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .gameShadow()
                if !mirrored, let badge { badgeView(badge) }
                if !mirrored, compact {
                    Spacer(minLength: 0)
                    hpText.fixedSize().gameShadow(1)
                }
            }
            // Mirroring the enemy bar makes it drain right-to-left, toward the hero.
            GameBar(fraction: pct, color: color, height: compact ? 10 : 13)
                .scaleEffect(x: mirrored ? -1 : 1)
            if !compact {
                hpText.gameShadow(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: mirrored ? .trailing : .leading)
        // One stop per fighter: "Werebear, BOSS, 238 of 880 health".
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(maxHp > 0 ? [name.capitalized, badge].compactMap { $0 }.joined(separator: ", ")
                                      : "Next enemy on its way")
        .accessibilityValue(maxHp > 0 ? "\(max(0, hp)) of \(maxHp) health" : "")
    }

    private func badgeView(_ text: String) -> some View {
        Text(text)
            .font(Theme.Fonts.label(9))
            .foregroundStyle(text == "SHIELDED" ? Theme.Palette.frost : .white)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(text == "SHIELDED" ? Theme.Palette.frost.opacity(0.2)
                                                          : Theme.Palette.inferno.opacity(0.85)))
    }

    private var heroColor: Color {
        let pct = game.heroMaxHp > 0 ? Double(game.heroHp) / Double(game.heroMaxHp) : 0
        if pct > 0.5  { return Theme.Palette.life }
        if pct > 0.25 { return Theme.Palette.warning }
        return Theme.Palette.blood
    }
}

// MARK: - Heavy Warning

/// A loud, pulsing call-out when the enemy winds up a heavy attack, so the
/// Dodge / Strike-through choice below never sneaks up on the player.
struct HeavyWarningView: View {
    var body: some View {
        Label("HEAVY ATTACK INCOMING", systemImage: "exclamationmark.triangle.fill")
            .font(Theme.Fonts.display(15))
            .foregroundStyle(Theme.Palette.warning)
            .gameShadow()
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Capsule().fill(Color.black.opacity(0.6)))
            .overlay(Capsule().strokeBorder(Theme.Palette.blood, lineWidth: 1.5))
            .phaseAnimator([1.0, 1.08]) { content, s in
                content.scaleEffect(s)
            } animation: { _ in .easeInOut(duration: 0.35) }
    }
}

// MARK: - Action Row (thumb zone)

/// The two things your thumb should ever press in a fight: your class ability
/// and STRIKE. During a heavy telegraph, STRIKE splits into the Dodge /
/// Strike-through choice. On AUTO, STRIKE is gone.
///
/// An iPhone Duo is wide, open or closed, and a small button at the far left is
/// a long way from the right thumb. There the ability sits on the right instead,
/// about twice as wide. Everywhere else it stays small and on the left.
struct ActionRowView: View {
    let game: DungeonGame
    let combatScene: CombatScene
    let autoBattle: Bool

    @Environment(\.isCompactHUD) private var compact
    @Environment(\.fightMargin) private var fightMargin

    /// The open, sideways Duo gets a taller row. Its arena reaches down behind
    /// the buttons, so that takes nothing from the fight. The other compact
    /// poses stay low, because there every point would push the fight up.
    private var rowHeight: CGFloat { fightMargin > 0 ? 76 : compact ? 58 : 84 }

    var body: some View {
        HStack(spacing: 12) {
            if !DuoDevice.isCurrent {
                AbilityButtonView(game: game)
                    .frame(width: compact ? 76 : 84)
            }

            if autoBattle {
                // Only the open Duo gets here on AUTO; everything else has the
                // AutoDockView. Its arena already reaches down behind this row,
                // so with STRIKE gone the dungeon simply shows through, and
                // nothing has to move.
                Spacer(minLength: 0)
            } else if game.incomingHeavy {
                Button {
                    game.playerDodge()
                    Haptics.impact(.medium)
                } label: {
                    actionLabel(icon: "figure.run", title: "DODGE", subtitle: "safe, no attack")
                }
                .buttonStyle(ChunkyButtonStyle(face: Theme.Palette.frost.mix(with: .black, by: 0.35),
                                               lip: Theme.Palette.frost.mix(with: .black, by: 0.75)))

                Button {
                    game.playerStrike()
                    combatScene.tapFeedback()
                    Haptics.impact(.heavy)
                } label: {
                    actionLabel(icon: "bolt.fill", title: "STRIKE", subtitle: "take the hit")
                }
                .buttonStyle(ChunkyButtonStyle(face: Theme.Palette.blood, lip: Theme.Palette.blood.mix(with: .black, by: 0.6)))
            } else {
                Button {
                    performStrike(game: game, combatScene: combatScene)
                } label: {
                    actionLabel(icon: "bolt.fill", title: "STRIKE", subtitle: "or tap the dungeon")
                }
                .buttonStyle(ChunkyButtonStyle(face: game.canTap ? Theme.Palette.blood : Theme.Palette.stoneHi,
                                               lip: game.canTap ? Theme.Palette.blood.mix(with: .black, by: 0.6) : .black))
                .disabled(!game.canTap)
            }

            if DuoDevice.isCurrent {
                AbilityButtonView(game: game, isLarge: true)
                    .frame(width: 150)
            }
        }
        .frame(height: rowHeight)
        .animation(.spring(response: 0.25), value: game.incomingHeavy)
    }

    private func actionLabel(icon: String, title: String, subtitle: String) -> some View {
        VStack(spacing: compact ? 0 : 2) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: compact ? 15 : 18, weight: .black))
                Text(title).font(Theme.Fonts.display(compact ? 18 : 22))
            }
            .foregroundStyle(.white)
            .gameShadow()
            Text(subtitle)
                .font(Theme.Fonts.label(10))
                .foregroundStyle(.white.opacity(0.7))
        }
    }
}

// MARK: - The row on AUTO

/// All there is to press while the hero fights alone: the ability (AUTO never
/// uses it for you), the effects list and the Holy Vials, in one short row. With
/// nothing collected yet, the ability has the row to itself.
///
/// It's always this tall, whatever is in it, so picking up a blessing or
/// drinking a vial never moves the fight.
struct AutoDockView: View {
    let game: DungeonGame
    let onEffects: () -> Void

    @Environment(\.isCompactHUD) private var compact

    var body: some View {
        HStack(spacing: 10) {
            // On a Duo the ability goes on the right, the same side as when
            // you fight by hand (see ActionRowView).
            if DuoDevice.isCurrent {
                VialStackButton(game: game)
                    .fixedSize(horizontal: true, vertical: false)
                effects
                AbilityButtonView(game: game, isWide: true)
            } else {
                AbilityButtonView(game: game, isWide: true)
                effects
                VialStackButton(game: game)
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
        .frame(height: compact ? 44 : 52)
    }

    /// Takes the width it needs, like the vials. The ability gets the rest.
    private var effects: some View {
        ActiveEffectsBarView(game: game, onOpen: onEffects, isSmall: true)
            .fixedSize(horizontal: true, vertical: false)
    }
}

/// Every Holy Vial in one button. They all do the same thing, so a count says
/// as much as three buttons in a row.
private struct VialStackButton: View {
    let game: DungeonGame

    var body: some View {
        let vials = game.usableItems.filter { $0.kind == .fullHeal }
        if let next = vials.first {
            Button { game.useItem(next) } label: {
                HStack(spacing: 5) {
                    Text(next.icon).font(.system(size: 14))
                    if vials.count > 1 {
                        Text("×\(vials.count)")
                            .font(Theme.Fonts.label(12))
                            .foregroundStyle(.white)
                    }
                    Text("USE")
                        .font(Theme.Fonts.label(12))
                        .foregroundStyle(Color(red: 0.4, green: 0.95, blue: 0.55))
                }
                .lineLimit(1)
                .padding(.horizontal, 12)
                .frame(maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(red: 0.05, green: 0.18, blue: 0.08))
                        .overlay(RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(Color(red: 0.25, green: 0.65, blue: 0.3), lineWidth: 1))
                )
            }
            .buttonStyle(.plain)
            .opacity(game.isGameOver ? 0.35 : 1.0)
            .disabled(game.isGameOver)
            .accessibilityLabel("Use \(next.name)")
            .accessibilityValue("\(vials.count) left")
        }
    }
}

// MARK: - Ability Button

/// The class's signature ability as a square chunky button. While cooling
/// down, a dark shade drains away from the top (like a refilling vial) with
/// a countdown on top; when ready, it lights up in flame orange.
///
/// `isWide` is the version for AUTO: icon and name side by side, in a low row.
/// `isLarge` is the Duo's: a wider button, with a name you can read at a glance.
/// Its icon is a touch smaller, so both fit in the closed Duo's low row.
struct AbilityButtonView: View {
    let game: DungeonGame
    var isWide = false
    var isLarge = false

    @Environment(\.isCompactHUD) private var compact

    var body: some View {
        let ability = game.ability
        let ready   = game.canUseAbility
        let cd      = game.abilityCooldownRemaining
        let frac    = ability.cooldown > 0 ? 1 - min(1, cd / ability.cooldown) : 1

        Button {
            game.activateAbility()
            Haptics.impact(.medium)
        } label: {
            ZStack {
                let layout = isWide ? AnyLayout(HStackLayout(spacing: 8)) : AnyLayout(VStackLayout(spacing: isLarge ? 1 : 3))
                layout {
                    Image(systemName: ability.icon)
                        .font(.system(size: isLarge ? 22 : isWide || compact ? 18 : 26, weight: .bold))
                        .symbolEffect(.bounce, value: ready)
                        // In the low row the countdown takes the icon's place,
                        // so it never sits on top of the name.
                        .opacity(isWide && cd > 0 ? 0 : 1)
                        .overlay { if isWide && cd > 0 { countdown(cd, size: 18) } }
                    Text(ability.name.uppercased())
                        .font(isWide ? Theme.Fonts.display(15) : Theme.Fonts.label(isLarge ? 13 : 9))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(.horizontal, isWide ? 0 : 4)
                }
                .padding(.horizontal, isWide ? 10 : 0)
                .foregroundStyle(ready ? .white : Theme.Palette.ash)
                .gameShadow()

                if !ready {
                    // Cooldown shade shrinks toward the top as the ability recharges.
                    GeometryReader { geo in
                        Rectangle()
                            .fill(Color.black.opacity(0.55))
                            .frame(height: geo.size.height * (1 - frac))
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .animation(.linear(duration: 0.2), value: frac)

                    // "Not ready" isn't always a cooldown: the ability is also off
                    // at camp and after a fall. There's nothing to count down then,
                    // so skip the number instead of showing a stray 0.
                    if cd > 0 && !isWide { countdown(cd, size: compact && !isLarge ? 20 : 26) }
                }
            }
        }
        .buttonStyle(ChunkyButtonStyle(face: ready ? Theme.Palette.flame : Theme.Palette.stoneHi,
                                       lip: ready ? Theme.Palette.flame.mix(with: .black, by: 0.6) : .black))
        .disabled(!ready)
        // Without this, the countdown is a bare number after the name.
        .accessibilityLabel(ability.name)
        .accessibilityValue(ready ? "Ready" : cd > 0 ? "Ready in \(Int(ceil(cd))) seconds" : "")
    }

    private func countdown(_ seconds: TimeInterval, size: CGFloat) -> some View {
        Text("\(Int(ceil(seconds)))")
            .font(Theme.Fonts.number(size))
            .foregroundStyle(.white)
            .gameShadow()
            .fixedSize()
    }
}

// MARK: - Active Effects Bar

/// One row of icons, and nothing more. The full list used to unfold right here,
/// but this row sits under the arena, so every row it grew by was a row the
/// dungeon lost. With nine blessings the hero's hat ended up behind the greed
/// gauge, and it stayed that way until somebody closed the list again.
/// Now the list slides up over the buttons, and the fight never moves.
struct ActiveEffectsBarView: View {
    let game: DungeonGame
    let onOpen: () -> Void
    /// Beside the ability on AUTO: one icon, and only as wide as that needs.
    var isSmall = false

    var body: some View {
        if !game.activeEffects.isEmpty {
            Button(action: onOpen) {
                if isSmall {
                    label(icons: 1)
                        .frame(maxHeight: .infinity)
                        .contentShape(Rectangle())
                } else {
                    // Always one line, since a second one would push the fight up.
                    // Beside three vials on a sideways Duo there's less room, so
                    // fewer icons show there.
                    ViewThatFits(in: .horizontal) {
                        label(icons: 5)
                        label(icons: 3)
                        label(icons: 1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
            }
            .buttonStyle(.plain)
            // The effects' real names, instead of whatever their emoji are called.
            .accessibilityLabel("Active effects: " + game.activeEffects.map(\.name).joined(separator: ", "))
            .accessibilityHint("Opens the list")
        }
    }

    /// A peek at the first few icons, so the player knows what's in there
    /// without opening the list, and how many there are in all.
    private func label(icons: Int) -> some View {
        HStack(spacing: 6) {
            HStack(spacing: 2) {
                ForEach(game.activeEffects.prefix(icons)) { effect in
                    Text(effect.icon).font(.system(size: 13))
                }
                if game.activeEffects.count > icons {
                    Text("+\(game.activeEffects.count - icons)")
                        .font(Theme.Fonts.label(10))
                        .foregroundStyle(Color.white.opacity(0.40))
                }
            }
            Text("\(game.activeEffects.count) EFFECT\(game.activeEffects.count == 1 ? "" : "S")")
                .font(Theme.Fonts.label(10))
                .foregroundStyle(Color.white.opacity(0.40))
            Image(systemName: "chevron.up")   // up, because that's where the list comes from
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.30))
        }
        .lineLimit(1)
    }
}

/// How far the list comes up: just far enough to leave the fighters in plain
/// view, feet and all, on a closed Duo. Held sideways that's not very far.
struct EffectsListDetent: CustomPresentationDetent {
    static func height(in context: Context) -> CGFloat? {
        context.maxDetentValue < 500 ? 150 : 230
    }
}

/// Every blessing and curse of the run. Tap one to read what it does.
struct ActiveEffectsListView: View {
    let effects: [ActiveEffect]
    @State private var selectedEffect: ActiveEffect?

    var body: some View {
        // Rows of 3 so wide pill names don't get clipped.
        let rows = stride(from: 0, to: effects.count, by: 3).map {
            Array(effects[$0..<min($0 + 3, effects.count)])
        }
        // A deep run can collect more than fits, so the list scrolls.
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("\(effects.count) EFFECT\(effects.count == 1 ? "" : "S")")
                    .font(Theme.Fonts.label(12))
                    .foregroundStyle(Color.white.opacity(0.55))
                    .accessibilityAddTraits(.isHeader)
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: 8) {
                        ForEach(row) { effect in
                            effectPill(effect)
                                .onTapGesture { selectedEffect = effect }
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(effect.name)
                                .accessibilityAddTraits(.isButton)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.top, 26)   // clears the grab handle
            .padding(.bottom, 12)
        }
        .sheet(item: $selectedEffect) { effect in
            EffectDetailView(effect: effect)
                .presentationDetents([.height(260)])
                .presentationDragIndicator(.visible)
                .presentationBackground(Theme.Palette.abyss)
        }
    }

    private func effectPill(_ effect: ActiveEffect) -> some View {
        HStack(spacing: 5) {
            Text(effect.icon)
                .font(.system(size: 13))
            Text(effect.name)
                .font(Theme.Fonts.label(11))
                .foregroundStyle(effect.isBlessing ? Color(red: 0.4, green: 0.95, blue: 0.55)
                                                   : Color(red: 1.0, green: 0.5, blue: 0.5))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(effect.isBlessing ? Color(red: 0.05, green: 0.18, blue: 0.08)
                                        : Color(red: 0.20, green: 0.05, blue: 0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(effect.isBlessing ? Color(red: 0.25, green: 0.65, blue: 0.3)
                                                        : Color(red: 0.65, green: 0.25, blue: 0.25),
                                      lineWidth: 1)
                )
        )
    }
}

// MARK: - Consumables Bar

/// Holy Vials, always in view and one tap away. Always a single row, too: a
/// second line of text would push the fight up.
struct ConsumablesBarView: View {
    let game: DungeonGame

    var body: some View {
        let vials = game.usableItems.filter { $0.kind == .fullHeal }
        if !vials.isEmpty {
            // Three vials are a little too wide for the narrowest iPhones, so
            // there they stand closer together.
            ViewThatFits(in: .horizontal) {
                row(vials, inset: 12)
                row(vials, inset: 6)
            }
            .padding(.vertical, 6)
        }
    }

    private func row(_ vials: [UsableItem], inset: CGFloat) -> some View {
        HStack(spacing: inset < 12 ? 6 : 8) {
            ForEach(vials) { vial in
                Button { game.useItem(vial) } label: {
                    HStack(spacing: 5) {
                        Text(vial.icon)
                            .font(.system(size: 13))
                        Text(vial.name)
                            .font(Theme.Fonts.label(11))
                            .foregroundStyle(.white)
                        Text("USE")
                            .font(Theme.Fonts.label(11))
                            .foregroundStyle(Color(red: 0.4, green: 0.95, blue: 0.55))
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.horizontal, inset)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(red: 0.05, green: 0.18, blue: 0.08))
                            .overlay(RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(Color(red: 0.25, green: 0.65, blue: 0.3), lineWidth: 1))
                    )
                }
                .buttonStyle(.plain)
                .opacity(game.isGameOver ? 0.35 : 1.0)
                .disabled(game.isGameOver)
            }
        }
        .padding(.horizontal, inset < 12 ? 10 : 16)
    }
}

struct EffectDetailView: View {
    let effect: ActiveEffect

    private var accentColor: Color {
        effect.isBlessing ? Color(red: 0.3, green: 0.85, blue: 0.45) : Color(red: 0.95, green: 0.35, blue: 0.35)
    }

    var body: some View {
        VStack(spacing: 20) {
            VStack(spacing: 6) {
                Text(effect.icon)
                    .font(.system(size: 44))
                Text(effect.name)
                    .font(Theme.Fonts.label(18))
                    .foregroundStyle(accentColor)
                Text(effect.isBlessing ? "BLESSING" : "CURSE")
                    .font(Theme.Fonts.label(10))
                    .foregroundStyle(accentColor.opacity(0.7))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(accentColor.opacity(0.12))
                    .clipShape(Capsule())
            }

            VStack(spacing: 10) {
                // Flat stat modifiers
                if effect.atkMod != 0 {
                    effectRow(label: "Attack", value: effect.atkMod)
                }
                if effect.defMod != 0 {
                    effectRow(label: "Defense", value: effect.defMod)
                }
                if effect.maxHpMod != 0 {
                    effectRow(label: "Max HP", value: effect.maxHpMod)
                }
                if effect.regenMod != 0 {
                    effectRow(label: "HP Regen", value: effect.regenMod)
                }
                // Triggered effects — shown as descriptive strings since they
                // aren't simple +/- numbers.
                if effect.onKillHealPercent > 0 {
                    effectRowText(label: "On Kill", value: "Heal \(Int(effect.onKillHealPercent * 100))% max HP")
                }
                if effect.thornsDamagePercent > 0 {
                    effectRowText(label: "On Hit Taken", value: "Reflect \(Int(effect.thornsDamagePercent * 100))% back")
                }
                if effect.splashDamagePercent > 0 {
                    effectRowText(label: "On Strike", value: "Splash \(Int(effect.splashDamagePercent * 100))% to nearby")
                }
            }
            .padding(.horizontal, 32)
        }
        .padding(.top, 24)
        .frame(maxWidth: .infinity)
    }

    private func effectRow(label: String, value: Int) -> some View {
        HStack {
            Text(label)
                .font(Theme.Fonts.label(13))
                .foregroundStyle(Color(white: 0.6))
            Spacer()
            Text(value > 0 ? "+\(value)" : "\(value)")
                .font(Theme.Fonts.label(13))
                .foregroundStyle(value > 0 ? Color(red: 0.3, green: 0.85, blue: 0.45)
                                           : Color(red: 0.95, green: 0.35, blue: 0.35))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Theme.Palette.stone)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private func effectRowText(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(Theme.Fonts.label(13))
                .foregroundStyle(Color(white: 0.6))
            Spacer()
            Text(value)
                .font(Theme.Fonts.label(13))
                .foregroundStyle(Color(red: 0.3, green: 0.85, blue: 0.45))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Theme.Palette.stone)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

// MARK: - Floor Event Card

struct FloorEventCardView: View {
    let game: DungeonGame
    let event: FloorEvent
    private let adManager = AdManager.shared

    var body: some View {
        let t = event.template
        let accent = categoryColor(t.category)
        let cost = game.goldCost(of: t)   // 0 for anything free
        let canAfford = game.gold >= cost

        VStack(spacing: 14) {
            // Header: glowing icon, category tag, and the event's name.
            VStack(spacing: 6) {
                Text(t.icon)
                    .font(.system(size: 46))
                    .shadow(color: accent.opacity(0.7), radius: 16)
                Text(categoryLabel(t.category))
                    .font(Theme.Fonts.label(11))
                    .tracking(2)
                    .foregroundStyle(accent)
                Text(t.title)
                    .font(Theme.Fonts.display(26))
                    .foregroundStyle(Theme.Palette.parchment)
                    .multilineTextAlignment(.center)
                    .gameShadow(3)
            }

            Text(t.flavorText)
                .font(Theme.Fonts.body(14).italic())
                .foregroundStyle(Theme.Palette.parchment.opacity(0.7))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            // Shrines cost gold: show the price against what you have.
            if cost > 0 {
                HStack(spacing: 6) {
                    Image(systemName: "circle.fill").font(.system(size: 9, weight: .bold))
                        .accessibilityHidden(true)
                    Text("Costs \(cost.formatted()) · you have \(game.gold.formatted())")
                        .font(Theme.Fonts.label(13))
                }
                .foregroundStyle(canAfford ? Theme.Palette.gold : Theme.Palette.blood)
                .padding(.horizontal, 12)
                .frame(height: 30)
                .background(Capsule().fill(Color.black.opacity(0.3)))
            }

            // The choice. Primary takes the event's color; the way out is stone.
            HStack(spacing: 10) {
                if t.opensWithAd && !StoreManager.shared.hasPurchasedRemoveAds {
                    adPrimaryButton(t, accent: accent)
                } else {
                    Button {
                        Haptics.impact(.medium)
                        game.resolveFloorEvent(primary: true)
                    } label: {
                        choiceLabel(title: cost > 0 ? "\(t.primaryLabel)  \(cost.formatted())g" : t.primaryLabel,
                                    subtitle: canAfford ? game.effectSummary(of: t) : "Need \(cost.formatted()) gold",
                                    active: canAfford)
                    }
                    .buttonStyle(ChunkyButtonStyle(face: canAfford ? accent.mix(with: .black, by: 0.3) : Theme.Palette.stoneHi,
                                                   lip: canAfford ? accent.mix(with: .black, by: 0.7) : .black,
                                                   cornerRadius: 14, depth: 5))
                    .disabled(!canAfford)
                }

                Button {
                    Haptics.impact(.light)
                    game.resolveFloorEvent(primary: false)
                } label: {
                    choiceLabel(title: t.secondaryLabel, subtitle: t.secondaryEffectSummary, active: true)
                }
                .buttonStyle(ChunkyButtonStyle(face: Theme.Palette.stoneHi, lip: .black, cornerRadius: 14, depth: 5))
            }
            .frame(height: 76)
        }
        .padding(18)
        .gamePanel(tint: accent.opacity(0.75), cornerRadius: 20)
        .overlayCardWidth()
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    /// The primary choice for an event that opens with a rewarded ad (the
    /// Sealed Chest). The event only resolves once AdMob says the reward was
    /// earned; closing the ad early leaves the chest there to try again or
    /// leave. While the ad loads, the button waits and LEAVE IT still works.
    private func adPrimaryButton(_ t: FloorEventTemplate, accent: Color) -> some View {
        let ready = adManager.isReady(.chest)
        return Button {
            Haptics.impact(.medium)
            adManager.show(.chest) {
                game.resolveFloorEvent(primary: true)
            }
        } label: {
            choiceLabel(title: ready ? t.primaryLabel : "LOADING AD…",
                        subtitle: ready ? "Watch an ad · \(t.primaryEffectSummary)" : "Hang on a moment",
                        active: ready)
        }
        .buttonStyle(ChunkyButtonStyle(face: ready ? accent.mix(with: .black, by: 0.3) : Theme.Palette.stoneHi,
                                       lip: ready ? accent.mix(with: .black, by: 0.7) : .black,
                                       cornerRadius: 14, depth: 5))
        .disabled(!ready)
        // Counted once per showing, ready or not (see AdManager.logOffer).
        .onAppear { adManager.logOffer(.chest) }
    }

    private func choiceLabel(title: String, subtitle: String, active: Bool) -> some View {
        VStack(spacing: 3) {
            // Uppercase for punch, but keep gold amounts reading "40g", not "40G".
            Text(title.uppercased().replacingOccurrences(of: #"(\d)G\b"#, with: "$1g",
                                                         options: .regularExpression))
                .font(Theme.Fonts.display(17))
                .foregroundStyle(active ? .white : Theme.Palette.ash)
                .gameShadow()
                // Deep shrines ask for six figures: shrink rather than wrap.
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 6)
            Text(subtitle)
                .font(Theme.Fonts.label(10))
                .foregroundStyle(.white.opacity(active ? 0.8 : 0.4))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 6)
        }
    }

    /// The tag over the title. Curse-category events are optional 50/50 gambles
    /// you can walk away from, so they're labelled GAMBLE — "CURSE" read as if
    /// something bad had already happened.
    private func categoryLabel(_ cat: FloorEventTemplate.Category) -> String {
        switch cat {
        case .blessing: return "BLESSING"
        case .shrine:   return "SHRINE"
        case .curse:    return "GAMBLE"
        case .mystery:  return "MYSTERY"
        case .treasure: return "TREASURE"
        }
    }

    private func categoryColor(_ cat: FloorEventTemplate.Category) -> Color {
        switch cat {
        case .blessing: return Theme.Palette.life
        case .shrine:   return Theme.Palette.gold
        case .curse:    return Theme.Palette.blood
        case .mystery:  return Color(red: 0.65, green: 0.35, blue: 0.95)
        case .treasure: return Theme.Palette.gold
        }
    }
}
