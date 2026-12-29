// RestCampView.swift
// The camp after a boss (and the tutorial's scripted first camp): the hero by a
// fire, and the choice the whole game is built on. REST banks the pot and heals.
// DESCEND pushes on with greed climbing. RAID opens a briefing first.
//
// The picture behind it all is RestCampScene.swift.

import SpriteKit
import SwiftUI

struct RestCampView: View {
    let game: DungeonGame
    let adManager: AdManager

    @State private var scene: RestCampScene
    @State private var hasArrived = false
    @State private var didDouble  = false
    /// The gold being banked, once REST is pressed. nil while still choosing.
    @State private var banking: Int?
    /// RAID opens a briefing first, so the gamble is an informed one.
    @State private var showRaidBriefing = false
    /// The tutorial's scripted first camp keeps the choice to Rest vs. Descend.
    @AppStorage(TutorialStep.storageKey) private var tutorialStepRaw = 0
    private var isFirstCamp: Bool { tutorialStepRaw == TutorialStep.firstCamp.rawValue }
    /// On an open, sideways Duo the fight's half of the screen is a margin.
    /// The camp wants that half back, for the fire.
    @Environment(\.fightMargin) private var fightMargin

    // The three paths, each with its own color so the choice reads instantly:
    // green = safe, flame = greedy, violet = the raid side-gamble.
    private let accentRest    = Theme.Palette.life
    private let accentDescend = Theme.Palette.flame
    private let accentRaid    = Color(red: 0.75, green: 0.35, blue: 1.00)

    /// How long the resting hero stays on screen. A tap moves on sooner.
    static let restSeconds = 2.0

    init(game: DungeonGame, adManager: AdManager) {
        self.game = game
        self.adManager = adManager
        _scene = State(initialValue: RestCampScene(hero: game.character.wearing(game.heroLook),
                                                   room: RestCampScene.room(forCampOn: game.currentFloor)))
    }

    var body: some View {
        GeometryReader { geo in
            // Tall screens put the buttons under the fire, wide ones beside it.
            let isWide  = geo.size.width > geo.size.height
            let isShort = geo.size.height < 500
            ZStack {
                picture
                if isWide {
                    HStack(spacing: 0) {
                        VStack(spacing: 0) { heading(isShort: isShort); fireside }
                        panel
                            .frame(maxWidth: 400)
                            .padding(.horizontal, 14)
                            // On an open Duo, exactly the other half.
                            .frame(width: fightMargin > 0 ? fightMargin : geo.size.width >= 800 ? 340 : 304)
                    }
                    .padding(.vertical, 8)
                } else {
                    VStack(spacing: 0) {
                        heading(isShort: false)
                        fireside
                        panel
                            .frame(maxWidth: 520)
                            .padding(.horizontal, 12)
                            .padding(.bottom, 8)
                    }
                }
            }
        }
        .padding(.leading, -fightMargin)
        .overlay { if banking != nil { goOnLayer } }
        .overlay { if showRaidBriefing { raidBriefing } }
        .opacity(hasArrived ? 1 : 0)
        .onAppear { withAnimation(.easeOut(duration: 0.35)) { hasArrived = true } }
        .task(id: banking != nil) {
            guard banking != nil else { return }
            try? await Task.sleep(for: .seconds(Self.restSeconds))
            if !Task.isCancelled { finishRest() }
        }
    }

    // MARK: - The picture

    /// The open space the fire goes in.
    private var fireside: some View {
        SceneSpotMarker(spot: scene.spot).accessibilityHidden(true)
    }

    private var picture: some View {
        SpriteView(scene: scene)
        .overlay(alignment: .top) {
            // Settles bright windows down behind the heading.
            LinearGradient(colors: [Theme.Palette.abyss.opacity(0.8), .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: 180)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    // MARK: - Words

    private func heading(isShort: Bool) -> some View {
        VStack(spacing: 5) {
            Text(banking == nil ? "CAMP" : "RESTED")
                .font(Theme.Fonts.display(isShort ? 21 : 27))
                .foregroundStyle(Theme.Palette.parchment)
                .gameShadow(3)
            Text(banking.map { "+\($0.formatted()) gold banked, health full" }
                 ?? CampLine.text(floor: game.currentFloor, hero: game.character.name,
                                  health: game.heroHp, maxHealth: game.heroMaxHp))
                .font(Theme.Fonts.label(13))
                .foregroundStyle(Theme.Palette.parchment.opacity(0.9))
                .shadow(color: .black, radius: 2, y: 1)
                .frame(maxWidth: 340)
                // Two lines' worth of room either way, so the fire doesn't jump.
                .frame(minHeight: 34, alignment: .top)
        }
        .multilineTextAlignment(.center)
        .lineLimit(2)
        .minimumScaleFactor(0.8)
        .padding(.horizontal, 20)
        .padding(.top, 6)
        .frame(maxWidth: .infinity)
    }

    // MARK: - The choice

    private var panel: some View {
        VStack(spacing: 12) {
            // Tutorial: spell out the one decision this whole game is about.
            if isFirstCamp {
                Text("Your first camp. REST banks the gold and heals you, but greed resets. DESCEND keeps greed climbing, with the gold still at risk.")
                    .font(Theme.Fonts.body(13))
                    .foregroundStyle(Theme.Palette.parchment.opacity(0.9))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            numbers
            HStack(spacing: 10) {
                choiceButton(label: "DESCEND", icon: "arrow.down.to.line", summary: "Greed climbs",
                             accent: accentDescend) {
                    SoundManager.shared.play("ui_confirm")
                    trackChoice("descend")
                    withAnimation(.easeIn(duration: 0.25)) { game.descendPastRestSite() }
                }
                choiceButton(label: "REST", icon: "tent.fill", summary: "Bank \(game.atRiskGold.formatted()) · heal",
                             accent: accentRest, action: rest)
            }
            .frame(height: 72)
            if !isFirstCamp {
                if game.atRiskGold > 0 { doubleButton }
                raidButton
            }
        }
        .padding(14)
        .gamePanel(tint: Theme.Palette.frost.opacity(0.7), cornerRadius: 20)
        // It leaves once you rest, but keeps its space so the fire stays put.
        .opacity(banking == nil ? 1 : 0)
        .animation(.easeOut(duration: 0.25), value: banking)
        .allowsHitTesting(banking == nil)
        .accessibilityHidden(banking != nil || showRaidBriefing)
    }

    /// The pot is the star: it's what you'd lose by pushing on and dying. Beside
    /// it, what's already safe and the greed you'd give up by resting.
    private var numbers: some View {
        HStack(alignment: .bottom, spacing: 4) {
            number("BANKED", game.gold.formatted(), size: 18, color: accentRest)
            number("GOLD AT RISK", game.atRiskGold.formatted(), size: 34, color: Theme.Palette.gold)
                .contentTransition(.numericText())
            number("GREED", "×\(String(format: "%.1f", game.greedMultiplier))", size: 18,
                   color: Theme.greedColor(greedFraction(game)))
        }
    }

    private func number(_ label: String, _ value: String, size: CGFloat, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(Theme.Fonts.number(size))
                .foregroundStyle(color)
                .gameShadow(2)
            Text(label)
                .font(Theme.Fonts.label(10))
                .foregroundStyle(Theme.Palette.dust)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label.capitalized): \(value)")
    }

    private func choiceButton(label: String, icon: String, summary: String, accent: Color,
                              action: @escaping () -> Void) -> some View {
        Button {
            Haptics.impact(.medium)
            action()
        } label: {
            VStack(spacing: 3) {
                Label(label, systemImage: icon)
                    .font(Theme.Fonts.display(17))
                    .foregroundStyle(.white)
                    .gameShadow()
                Text(summary)
                    .font(Theme.Fonts.label(11))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 6)
        }
        .buttonStyle(ChunkyButtonStyle(face: accent.mix(with: .black, by: 0.3),
                                       lip: accent.mix(with: .black, by: 0.7),
                                       cornerRadius: 14, depth: 5))
    }

    // MARK: - Extras

    /// Optional bonus: double the pot before deciding. Everyone else watches an
    /// opt-in ad for it; Remove Ads buyers get a plain button instead, the same
    /// deal as their crate and Sealed Chest.
    @ViewBuilder private var doubleButton: some View {
        if didDouble {
            Label("2× POT APPLIED", systemImage: "checkmark.seal.fill")
                .font(Theme.Fonts.label(13))
                .foregroundStyle(Theme.Palette.gold)
                .frame(maxWidth: .infinity, minHeight: 44)
        } else if StoreManager.shared.hasPurchasedRemoveAds {
            quietButton("DOUBLE THE POT", icon: "sparkles", color: Theme.Palette.gold) {
                Haptics.notify(.success)
                doublePot()
            }
        } else {
            let isReady = adManager.isReady(.bonus)
            quietButton(isReady ? "WATCH AD · DOUBLE THE POT" : "LOADING AD…",
                        icon: isReady ? "play.circle.fill" : "hourglass",
                        color: isReady ? Theme.Palette.gold : Theme.Palette.ash) {
                adManager.show(.bonus) { doublePot() }
            }
            .disabled(!isReady)
            // Counted once per showing, ready or not (see AdManager.logOffer).
            .onAppear { adManager.logOffer(.bonus) }
        }
    }

    private func doublePot() {
        game.atRiskGold *= 2
        didDouble = true
    }

    /// A lateral gamble: carry in your blessings and fight for soul shards.
    /// Losing strips the blessings and forfeits the pot, so there's real risk.
    private var raidButton: some View {
        quietButton("RAID · WIN +\(game.raidShardReward) ◈", icon: "flag.2.crossed.fill", color: accentRaid) {
            SoundManager.shared.play("ui_confirm")
            Analytics.raidBriefingOpened(floor: game.currentFloor, danger: game.raidDanger.rawValue)
            withAnimation(.spring(response: 0.35)) { showRaidBriefing = true }
        }
        .accessibilityLabel("Raid. Win \(game.raidShardReward) soul shards. Opens the briefing")
    }

    private func quietButton(_ title: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(Theme.Fonts.label(13))
                .foregroundStyle(color)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(RoundedRectangle(cornerRadius: 10).strokeBorder(color.opacity(0.5), lineWidth: 1.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var raidBriefing: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            RaidBriefingView(game: game,
                             onBegin: {
                                 trackChoice("raid")
                                 Analytics.raidStarted(floor: game.currentFloor,
                                                       danger: game.raidDanger.rawValue,
                                                       blessings: game.activeEffects.filter { $0.isBlessing }.count)
                                 game.launchRaid()
                             },
                             onBack: {
                                 SoundManager.shared.play("ui_back")
                                 Analytics.raidBriefingBackedOut(floor: game.currentFloor,
                                                                 danger: game.raidDanger.rawValue)
                                 withAnimation(.spring(response: 0.35)) { showRaidBriefing = false }
                             })
        }
        .transition(.opacity)
    }

    // MARK: - Resting

    /// REST: the hero sits down by the fire for a moment.
    ///
    /// The game itself doesn't change until the moment is over. While the camp is
    /// still pending the fight stays paused, and if the app is closed halfway the
    /// camp is simply there again next time, with nothing lost or counted twice.
    private func rest() {
        SoundManager.shared.play("ui_confirm")
        trackChoice("rest")
        banking = game.atRiskGold
        scene.rest()
    }

    private func finishRest() {
        // The camp may already be settled, by offline progress for one.
        guard banking != nil, game.pendingRestSite else { return }
        withAnimation(.easeIn(duration: 0.25)) { game.rest() }
    }

    /// While the hero rests, a tap anywhere moves on.
    private var goOnLayer: some View {
        Button(action: finishRest) { Color.clear.contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .ignoresSafeArea()
            .accessibilityLabel("Go on")
    }

    /// Log the camp decision before the model acts on it: rest() resets greed
    /// and banks the pot, so reading them afterwards would report zeros.
    private func trackChoice(_ choice: String) {
        Analytics.restSiteChoice(choice, floor: game.currentFloor,
                                 greed: game.greedMultiplier, pot: game.atRiskGold)
    }
}

// MARK: - A line about the place

/// The sentence under CAMP. One for each level, and one for a close call.
enum CampLine {
    static func text(floor: Int, hero: String, health: Int, maxHealth: Int) -> String {
        guard DungeonGame.isBoss(floor: floor - 1) else { return "Somebody left a fire burning. Rude not to use it." }
        if health * 8 < maxHealth {
            return "\(health) health left when the boss dropped. The \(hero) has decided not to mention it."
        }
        return byLevel[DungeonGame.zone(forFloor: floor - 1).id] ?? ""
    }

    static let byLevel = [
        "entrance": "The gate is broken, so at least there's a view.",
        "crypts":   "It's very quiet in here. Best not to wonder why.",
        "orc":      "The orcs left in a hurry. They also left dinner.",
        "sunken":   "Dry firewood, at the bottom of the sea. Don't ask.",
        "abyss":    "Don't drop anything. You won't hear it land.",
        "citadel":  "Something in the wall is still ticking. It's probably fine.",
        "hellgate": "The eye hasn't blinked yet. Sleep well.",
    ]
}
