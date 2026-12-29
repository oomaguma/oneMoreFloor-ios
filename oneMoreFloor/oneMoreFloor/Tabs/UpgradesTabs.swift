// UpgradesTabs.swift
// The Upgrades and Prestige tabs, plus their row views.

import SwiftUI

// MARK: - Upgrades Tab

struct UpgradesTabView: View {
    let game: DungeonGame

    /// When a hold last clinked and tapped, so it never does so too often.
    @State private var lastHoldFeedback = Date.distantPast

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                // Spendable (banked) gold — the sheet covers the top status bar,
                // so surface it here so the player can manage purchases.
                // (No page title: the Hero tab's UPGRADES / GEAR picker names it.)
                HStack(spacing: 8) {
                    Spacer()
                    HStack(spacing: 5) {
                        Image(systemName: "circle.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text("\(game.gold)")
                            .font(Theme.Fonts.number(20))
                            .contentTransition(.numericText())
                            .animation(.spring(response: 0.3), value: game.gold)
                    }
                    .foregroundStyle(Theme.Palette.gold)
                    .gameShadow()
                    .padding(.horizontal, 12)
                    .frame(height: 34)
                    .gamePanel(tint: Theme.Palette.gold.opacity(0.5), cornerRadius: 17)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(game.gold) gold to spend")
                }
                .padding(.bottom, 4)

                ForEach(game.upgrades) { upgrade in
                    let isLocked = upgrade.unlockFloor > 0 && game.deepestFloorEver < upgrade.unlockFloor
                    let unlockZone = DungeonGame.zones.first(where: { $0.minFloor == upgrade.unlockFloor })?.name
                    let cost = game.effectiveCost(for: upgrade)
                    UpgradeRowView(
                        upgrade: upgrade,
                        displayCost: cost,
                        canAfford: game.gold >= cost,
                        isLocked: isLocked,
                        unlockZoneName: unlockZone,
                        nextTen: game.affordableLevels(id: upgrade.id, limit: 10),
                        everything: game.affordableLevels(id: upgrade.id),
                        onTap: {
                            game.buyUpgrade(id: upgrade.id)
                            SoundManager.shared.play("weapon_upgrade")
                        },
                        onHoldStep: { holdStep(upgrade.id) },
                        onHoldEnd: { levels in
                            // The hold's one big finish: the same clang as a
                            // tap, and the only analytics event and log line.
                            game.reportUpgrade(id: upgrade.id, levels: levels)
                            SoundManager.shared.play("weapon_upgrade")
                            Haptics.impact(.medium)
                        },
                        onBuySeveral: { buySeveral(upgrade.id, upTo: $0) }
                    )
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 32)
        }
        .background(Theme.Palette.abyss)
    }

    // MARK: Buying several

    /// One purchase in the middle of a hold. Quiet coin clinks and light taps
    /// while it runs, on their own slower clock (see HoldPace.feedbackGap).
    private func holdStep(_ id: String) -> Bool {
        guard game.buyUpgradeLevel(id: id) else { return false }
        if Date().timeIntervalSince(lastHoldFeedback) >= HoldPace.feedbackGap {
            lastHoldFeedback = Date()
            SoundManager.shared.play("gold_tick")
            Haptics.impact(.light)
        }
        return true
    }

    /// VoiceOver's version of a hold. It buys all at once, so it says out loud
    /// where the upgrade ended up.
    private func buySeveral(_ id: String, upTo limit: Int) {
        guard game.buyUpgrades(id: id, upTo: limit) > 0,
              let upgrade = game.upgrades.first(where: { $0.id == id }) else { return }
        SoundManager.shared.play("weapon_upgrade")
        AccessibilityNotification.Announcement("\(upgrade.name) is now level \(upgrade.level)").post()
    }
}

// MARK: - Prestige Tab
//
// Soul shard upgrades stay tap-only on purpose. They stop at level 5 at most,
// so a hold would save a few taps, while a slip costs shards that take whole
// runs to earn back.

struct PrestigeTabView: View {
    let game: DungeonGame
    let combatScene: CombatScene
    let onChangeCharacter: () -> Void
    var onRetired: () -> Void = {}
    @State private var showStore = false
    @State private var showDynastySelect = false

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                PrestigeRowView(game: game, onRetireHero: { showDynastySelect = true })

                // Appears with the first ending.
                if game.isEndlessUnlocked { RunModeCard(game: game) }

                Text("PERMANENT UPGRADES")
                    .font(Theme.Fonts.label(10))
                    .foregroundStyle(Color.white.opacity(0.75))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)
                    .padding(.top, 8)

                // Shards can be spent any time, but on a journey they do nothing.
                // Say so before someone spends them expecting help right now.
                if !game.usesCarriedPower {
                    Label("These count in Endless. On a journey, every hero starts with nothing.",
                          systemImage: "lock.fill")
                        .font(Theme.Fonts.body(13))
                        .foregroundStyle(Theme.Palette.parchment.opacity(0.85))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 4)
                }

                ForEach(game.prestigeUpgrades) { upgrade in
                    PrestigeUpgradeRowView(
                        upgrade: upgrade,
                        canAfford: game.soulShards >= upgrade.shardCost
                    ) {
                        game.buyPrestigeUpgrade(id: upgrade.id)
                        SoundManager.shared.play("8_bit_chime_positive")
                    }
                }

                if !game.retiredCharacterIDs.isEmpty {
                    LegacyBonusSectionView(retiredIDs: game.retiredCharacterIDs)
                }

                // Every run that ended in death, remembered (and shareable).
                HallOfTheFallenSection(fallen: game.fallenHeroes)
                    .padding(.top, 8)

                // The cellar (CellarSection) used to sit here. It's hidden since
                // 2.1.0, because the bottles are gone from the game. Kills still
                // fill them quietly in the save, so nothing about saves changed.

                Button(action: onChangeCharacter) {
                    HStack {
                        Image(systemName: "person.2.fill")
                            .font(.system(size: 14))
                        Text("CHANGE HERO")
                            .font(Theme.Fonts.label(13))
                    }
                    .foregroundStyle(Color.white.opacity(0.70))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .gamePanel(tint: Theme.Palette.stoneEdge.opacity(0.75), cornerRadius: 10)
                }
                .buttonStyle(.plain)
                .padding(.top, 8)

                Button { showStore = true } label: {
                    HStack {
                        Image(systemName: "cart.fill")
                            .font(.system(size: 14))
                        Text("SUPPORT THE GAME")
                            .font(Theme.Fonts.label(13))
                    }
                    .foregroundStyle(Color(red: 1.00, green: 0.75, blue: 0.25).opacity(0.85))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .gamePanel(tint: Color(red: 1.00, green: 0.75, blue: 0.25).opacity(0.75), cornerRadius: 10)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 32)
        }
        .background(Theme.Palette.abyss)
        .sheet(isPresented: $showStore) {
            StoreSheetView()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .presentationSizing(.form)
        }
        .sheet(isPresented: $showDynastySelect) {
            CharacterSelectView(
                onCancel: { showDynastySelect = false },
                onSelect: { newChar in
                    game.prestige(switchingTo: newChar)
                    combatScene.updateHero(newChar.wearing(game.heroLook))
                    combatScene.playHeroIdle()
                    showDynastySelect = false
                    onRetired()
                },
                dynastyContext: DynastySelectContext(
                    retiringCharacterID: game.characterID,
                    retiredCharacterIDs: game.retiredCharacterIDs
                )
            )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .presentationSizing(.form)
        }
    }
}

// MARK: - Legacy Bonus Section

struct LegacyBonusSectionView: View {
    let retiredIDs: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("LEGACY BONUSES")
                .font(Theme.Fonts.label(10))
                .foregroundStyle(Color.white.opacity(0.75))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 4)
                .padding(.top, 8)

            VStack(spacing: 0) {
                ForEach(Array(retiredIDs.enumerated()), id: \.element) { i, id in
                    if let char = CharacterClass.all.first(where: { $0.id == id }) {
                        VStack(spacing: 0) {
                            if i > 0 {
                                Divider()
                                    .background(Color.white.opacity(0.08))
                                    .padding(.horizontal, 16)
                            }
                            HStack {
                                HStack(spacing: 6) {
                                    Image(systemName: "crown.fill")
                                        .font(.system(size: 10))
                                        .foregroundStyle(Color(red: 1.00, green: 0.75, blue: 0.15))
                                    Text(char.name)
                                        .font(Theme.Fonts.body(13))
                                        .foregroundStyle(.white)
                                }
                                Spacer()
                                Text(char.legacyBonus.description)
                                    .font(Theme.Fonts.body(12))
                                    .foregroundStyle(Color(red: 1.00, green: 0.75, blue: 0.15))
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                        }
                    }
                }
            }
            .gamePanel(tint: Color(red: 1.00, green: 0.75, blue: 0.15).opacity(0.75), cornerRadius: 10)
        }
    }
}

// MARK: - Upgrade Row

struct UpgradeRowView: View {
    let upgrade: Upgrade
    let displayCost: Int
    let canAfford: Bool
    let isLocked: Bool
    let unlockZoneName: String?
    /// What the gold covers, for the VoiceOver actions: up to ten levels, and
    /// as many as possible.
    let nextTen: (levels: Int, cost: Int)
    let everything: (levels: Int, cost: Int)
    let onTap: () -> Void
    let onHoldStep: () -> Bool
    let onHoldEnd: (Int) -> Void
    let onBuySeveral: (Int) -> Void

    var body: some View {
        HStack(spacing: 12) {
            // Icon tile — each stat gets its own color + symbol so the list can
            // be scanned at a glance instead of read line by line.
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(isLocked ? Theme.Palette.abyss : style.color.opacity(0.18))
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(isLocked ? Theme.Palette.stoneEdge.opacity(0.4) : style.color.opacity(0.6), lineWidth: 1.5)
                Image(systemName: isLocked ? "lock.fill" : style.icon)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(isLocked ? Theme.Palette.ash : style.color)
                    .gameShadow(1)
            }
            .frame(width: 48, height: 48)
            .accessibilityHidden(true)

            // Name, level, and what it does.
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(upgrade.name)
                        .font(Theme.Fonts.label(16))
                        .foregroundStyle(isLocked ? Theme.Palette.ash : Theme.Palette.parchment)
                    if !isLocked && upgrade.level > 0 {
                        Text("LV \(upgrade.level)")
                            .font(Theme.Fonts.label(10))
                            .foregroundStyle(style.color)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(style.color.opacity(0.16)))
                    }
                }
                Text(isLocked ? "Reach \(unlockZoneName ?? "next zone") to unlock" : upgrade.currentEffect)
                    .font(Theme.Fonts.body(13))
                    .foregroundStyle(isLocked ? Theme.Palette.ash.opacity(0.8) : Theme.Palette.dust)
            }

            Spacer(minLength: 4)

            // Buy button — a chunky gold coin-button when affordable, a dull
            // stone one when not. It's the only tappable part of the row.
            // Tap for one level, hold for a stream of them (HoldToBuy.swift).
            if !isLocked {
                HoldToBuyButton(
                    style: ChunkyButtonStyle(face: canAfford ? Theme.Palette.gold : Theme.Palette.stoneHi,
                                             lip: canAfford ? Theme.Palette.goldDeep : .black,
                                             cornerRadius: 10, depth: 4),
                    onTap: onTap,
                    onHoldStep: onHoldStep,
                    onHoldEnd: onHoldEnd
                ) {
                    HStack(spacing: 4) {
                        Image(systemName: "circle.fill").font(.system(size: 9, weight: .bold))
                        Text("\(displayCost)").font(Theme.Fonts.number(16))
                    }
                    .foregroundStyle(canAfford ? Color.black.opacity(0.8) : Theme.Palette.ash)
                }
                .frame(width: 78, height: 46)
                .disabled(!canAfford)
                // The button only shows a price; say what it buys.
                .accessibilityLabel("Upgrade \(upgrade.name) for \(displayCost) gold")
                // Holding is awkward with VoiceOver on, so its Actions menu
                // offers the same thing with the full price up front.
                .accessibilityActions {
                    if nextTen.levels > 1 {
                        Button("Buy \(nextTen.levels) levels for \(nextTen.cost) gold") {
                            onBuySeveral(nextTen.levels)
                        }
                    }
                    if everything.levels > nextTen.levels {
                        Button("Buy all \(everything.levels) levels you can afford for \(everything.cost) gold") {
                            onBuySeveral(everything.levels)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .gamePanel(tint: canAfford && !isLocked ? Theme.Palette.gold.opacity(0.6) : Theme.Palette.stoneEdge,
                   cornerRadius: 12)
        .opacity(isLocked ? 0.7 : 1)
    }

    /// Icon + color per upgrade id. Unknown ids fall back to a neutral star.
    private var style: (icon: String, color: Color) {
        switch upgrade.id {
        case "atk":      return ("bolt.fill", Theme.Palette.flame)
        case "def":      return ("shield.fill", Theme.Palette.frost)
        case "maxhp":    return ("heart.fill", Theme.Palette.blood)
        case "regen":    return ("leaf.fill", Theme.Palette.life)
        case "goldmult": return ("dollarsign.circle.fill", Theme.Palette.gold)
        case "speed":    return ("hare.fill", Theme.Palette.ember)
        default:         return ("star.fill", Theme.Palette.parchment)
        }
    }
}

// MARK: - Prestige Upgrade Row

struct PrestigeUpgradeRowView: View {
    let upgrade: PrestigeUpgrade
    let canAfford: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(upgrade.name)
                            .font(Theme.Fonts.body(16))
                            .foregroundStyle(Color.white.opacity(upgrade.isMaxed ? 0.4 : 1.0))
                        Text("Lv \(upgrade.level)/\(upgrade.maxLevel)")
                            .font(Theme.Fonts.body(11))
                            .foregroundStyle(Color.white.opacity(0.75))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.white.opacity(0.08))
                            .clipShape(Capsule())
                    }
                    Text(upgrade.level == 0 ? upgrade.detail : upgrade.currentEffect)
                        .font(Theme.Fonts.body(13))
                        .foregroundStyle(Color.white.opacity(0.75))
                }
                Spacer()
                if upgrade.isMaxed {
                    Text("MAX")
                        .font(Theme.Fonts.label(13))
                        .foregroundStyle(Color(red: 0.70, green: 0.50, blue: 1.00))
                } else {
                    Text("\(upgrade.shardCost) ◈")
                        .accessibilityLabel("Costs \(upgrade.shardCost) soul shards")
                        .font(Theme.Fonts.label(18))
                        .foregroundStyle(canAfford ? Color(red: 0.70, green: 0.50, blue: 1.00) : Color.white.opacity(0.35))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(Theme.Palette.stone)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(
                                upgrade.isMaxed
                                    ? Color(red: 0.50, green: 0.30, blue: 0.80).opacity(0.45)
                                    : canAfford
                                        ? Color(red: 0.50, green: 0.30, blue: 0.80).opacity(0.38)
                                        : Color.white.opacity(0.07),
                                lineWidth: 1
                            )
                    )
            )
        }
        .buttonStyle(.plain)
        .disabled(upgrade.isMaxed)
    }
}

// MARK: - Prestige Row

struct PrestigeRowView: View {
    let game: DungeonGame
    let onRetireHero: () -> Void

    @State private var showRetireConfirm = false
    // Prestige wipes the current run, so it gets the same "are you sure?"
    // step as Retire. One tap on a big purple button shouldn't end a run.
    @State private var showPrestigeConfirm = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Text(game.runMode == .journey ? "RETIRE" : "PRESTIGE")
                        .font(Theme.Fonts.display(22))
                        .foregroundStyle(game.canPrestige() ? Color(red: 0.72, green: 0.52, blue: 1.00) : Theme.Palette.parchment)
                        .gameShadow()
                    Text(subtitle)
                        .font(Theme.Fonts.body(13))
                        .foregroundStyle(Color.white.opacity(0.75))
                }
                Spacer()
            }

            if game.canPrestige() {
                HStack(spacing: 10) {
                    // Prestige: reset the run, cash the climb in for soul shards.
                    // Endless only. On a journey it would take all your gear and
                    // give back shards you can't use yet: a trap, not a choice.
                    if game.runMode == .endless {
                    Button {
                        showPrestigeConfirm = true
                    } label: {
                        Text("PRESTIGE  +\(game.prestigeShardValue()) ◈")
                            .font(Theme.Fonts.display(15))
                            .foregroundStyle(.white)
                            .gameShadow()
                    }
                    .buttonStyle(ChunkyButtonStyle(face: Color(red: 0.50, green: 0.30, blue: 0.85),
                                                   lip: Color(red: 0.22, green: 0.12, blue: 0.40),
                                                   cornerRadius: 12, depth: 4))
                    .accessibilityLabel("Prestige for \(game.prestigeShardValue()) soul shards")
                    }

                    Button {
                        showRetireConfirm = true
                    } label: {
                        Label("RETIRE", systemImage: "crown.fill")
                            .font(Theme.Fonts.label(13))
                            .foregroundStyle(Theme.Palette.gold)
                    }
                    .buttonStyle(ChunkyButtonStyle(face: Theme.Palette.stoneHi, lip: .black,
                                                   cornerRadius: 12, depth: 4))
                    .frame(maxWidth: game.runMode == .endless ? 112 : .infinity)
                }
                .frame(height: 50)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .gamePanel(tint: game.canPrestige() ? Color(red: 0.55, green: 0.35, blue: 0.90) : Theme.Palette.stoneEdge,
                   cornerRadius: 16)
        .alert("Prestige for \(game.prestigeShardValue()) soul shards?", isPresented: $showPrestigeConfirm) {
            Button("Prestige", role: .destructive) { game.prestige() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Your run restarts at floor 1. Soul shards, prestige upgrades, gear, and your best floor are kept.")
        }
        .alert("Retire \(game.character.name)?", isPresented: $showRetireConfirm) {
            Button("Retire", role: .destructive) { onRetireHero() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text(game.runMode == .journey && !game.journeyRecord.hasFinished(game.characterID)
                 ? "They turn back before the end: \(game.prestigeShardValue()) soul shards for Endless, but no ending and no legacy bonus. The next hero starts with nothing."
                 : "Take your \(game.prestigeShardValue()) soul shards and choose a new hero. They start with nothing. Everything you have waits for you in Endless.")
        }
    }

    private var subtitle: String {
        if game.canPrestige() {
            // A journey's floor 71 is THE LAST FLOOR, which has no number.
            let best = game.runMode == .journey && game.deepestFloor == Journey.lastFloor
                ? "Reached \(Journey.lastFloorName)" : "Best floor \(game.deepestFloor)"
            return "\(best) — reset for \(game.prestigeShardValue()) shards"
        }
        let threshold = game.prestigeThreshold
        return game.deepestFloor > 0
            ? "Best: floor \(game.deepestFloor) — need floor \(threshold)"
            : "Reach floor \(threshold) to unlock"
    }
}
