// CodexViews.swift
// The codex on screen: a bestiary (every monster and every zone boss —
// silhouettes until slain) and a gear codex (every piece of gear, with a pip
// per rarity you've found). Opened from the CODEX button on the Items tab.

import SwiftUI

// MARK: - Codex Screen

struct CodexView: View {
    let codex: Codex

    private enum Page: String, SwitcherPage {
        case bestiary = "BESTIARY", gear = "GEAR"

        var title: String { rawValue }
        var icon: String {
            switch self {
            case .bestiary: return "pawprint.fill"
            case .gear:     return "shield.lefthalf.filled"
            }
        }
    }
    @State private var page: Page = .bestiary

    var body: some View {
        VStack(spacing: 14) {
            // Title + overall progress for the page you're on.
            VStack(spacing: 4) {
                Text("CODEX")
                    .font(Theme.Fonts.display(26))
                    .foregroundStyle(Theme.Palette.parchment)
                    .gameShadow(3)
                let progress = page == .bestiary ? codex.bestiaryProgress : codex.gearProgress
                Text("\(progress.found) / \(progress.total) discovered")
                    .font(Theme.Fonts.label(12))
                    .foregroundStyle(Theme.Palette.dust)
                    .contentTransition(.numericText())
            }
            .padding(.top, 20)

            // The game's own switcher (Theme/PageSwitcher.swift), not the
            // stock segmented control.
            PageSwitcher(page: $page)
                .padding(.horizontal, 16)

            ScrollView {
                switch page {
                case .bestiary: BestiaryPage(codex: codex)
                case .gear:     GearCodexPage(codex: codex)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Palette.abyss)
        // The game is always dark; this keeps any system-drawn bits of the sheet
        // (scroll indicators, the grabber) styled for a dark background.
        .environment(\.colorScheme, .dark)
    }
}

// MARK: - Bestiary

private struct BestiaryPage: View {
    let codex: Codex

    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Zone bosses first: the biggest trophies, one per zone, in order.
            sectionTitle("BOSSES")
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(DungeonGame.zones, id: \.id) { zone in
                    if let boss = DungeonGame.zoneBossEnemies[zone.id] {
                        let kills = codex.bossKillCount(zone: zone.id)
                        MonsterCard(enemy: boss, kills: kills, isBoss: true,
                                    title: kills > 0 ? boss.name : "???",
                                    // Undiscovered bosses say *where* to look, not who.
                                    subtitle: kills > 0
                                        ? "Boss of \(zone.shortName) · \(DungeonGame.bossGimmick(forZone: zone.id).teaser)"
                                        : "Waits on floor \(zone.maxFloor ?? zone.minFloor + 9)")
                    }
                }
            }

            // Under the bosses: the other trophies you earn once per level.
            sectionTitle("HORDES")
            VStack(spacing: 8) {
                ForEach(DungeonGame.zones, id: \.id) { zone in
                    HordeRecordRow(zone: zone, best: codex.bestHorde(zone: zone.id))
                }
            }

            sectionTitle("MONSTERS")
            LazyVGrid(columns: columns, spacing: 10) {
                // In level order. The level's name is a hint for hunting the
                // ones you haven't met yet.
                ForEach(DungeonGame.zones, id: \.id) { zone in
                    ForEach(DungeonGame.zoneEnemyPools[zone.id] ?? []) { enemy in
                        let kills = codex.killCount(enemy.id)
                        MonsterCard(enemy: enemy, kills: kills, isBoss: false,
                                    title: kills > 0 ? enemy.name : "???",
                                    subtitle: zone.shortName)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 24)
    }
}

/// One bestiary entry: the monster in full color once slain, a black
/// silhouette (like the next-boss preview) until then.
private struct MonsterCard: View {
    let enemy: EnemyType
    let kills: Int
    let isBoss: Bool
    let title: String
    let subtitle: String

    private var discovered: Bool { kills > 0 }

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                if let frame = SpriteFrames.firstFrame(of: enemy.idle) {
                    if discovered {
                        Image(uiImage: frame)
                            .interpolation(.none)
                            .resizable()
                            .scaledToFit()
                    } else {
                        Image(uiImage: frame)
                            .renderingMode(.template)
                            .interpolation(.none)
                            .resizable()
                            .scaledToFit()
                            .foregroundStyle(.black)
                            .shadow(color: Theme.Palette.ash.opacity(0.8), radius: 1.5)
                    }
                }
            }
            .frame(height: 64)
            .padding(.top, 6)

            Text(title)
                .font(Theme.Fonts.label(14))
                .foregroundStyle(discovered ? (isBoss ? Theme.Palette.flame : Theme.Palette.parchment)
                                            : Theme.Palette.ash)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(subtitle)
                .font(Theme.Fonts.body(11))
                .foregroundStyle(Theme.Palette.dust)
                .multilineTextAlignment(.center)
                .lineLimit(2, reservesSpace: true)
            Text(discovered ? "\(kills) slain" : "Not yet slain")
                .font(Theme.Fonts.number(11))
                .foregroundStyle(discovered ? Theme.Palette.blood : Theme.Palette.ash)
        }
        .frame(maxWidth: .infinity)
        .padding(10)
        .gamePanel(tint: discovered && isBoss ? Theme.Palette.flame.opacity(0.7) : Theme.Palette.stoneEdge,
                   cornerRadius: 14)
    }
}

// MARK: - Horde Records

/// A level's best horde: the trophy it earned, and what the next one takes.
private struct HordeRecordRow: View {
    let zone: Zone
    let best: Int

    private var trophy: HordeRewards.Trophy? { HordeRewards.trophy(wavesHeld: best) }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: trophy == nil ? "trophy" : "trophy.fill")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(trophy?.color ?? Theme.Palette.ash)
                .frame(width: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(zone.name)
                    .font(Theme.Fonts.label(14))
                    .foregroundStyle(best > 0 ? Theme.Palette.parchment : Theme.Palette.ash)
                Text(HordeRewards.nextTrophy(after: best).map { "\($0.name) at \($0.rawValue) waves" }
                     ?? "Every trophy earned")
                    .font(Theme.Fonts.body(11))
                    .foregroundStyle(Theme.Palette.dust)
            }
            Spacer()
            Text(best > 0 ? "\(best)" : "–")
                .font(Theme.Fonts.number(22))
                .foregroundStyle(trophy?.color ?? Theme.Palette.dust)
        }
        .padding(10)
        .gamePanel(cornerRadius: 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Hordes in \(zone.name)")
        .accessibilityValue(best > 0 ? "Best \(best) waves\(trophy.map { ", \($0.name) trophy" } ?? "")" : "None held yet")
    }
}

// MARK: - Gear Codex

private struct GearCodexPage: View {
    let codex: Codex

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(EquipmentSlot.allCases, id: \.self) { slot in
                sectionTitle(slot.label.uppercased() + "S")
                ForEach(EquipmentDrop.codexEntries.filter { $0.slot == slot }, id: \.baseName) { entry in
                    GearCodexRow(codex: codex, baseName: entry.baseName, iconName: entry.iconName)
                }
            }
            Text("Each pip is a rarity: Common, Uncommon, Rare, Epic, Legendary.")
                .font(Theme.Fonts.body(11))
                .foregroundStyle(Theme.Palette.ash)
                .padding(.top, 4)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 24)
    }
}

/// One gear piece: its icon (ghosted until found), its name, and five
/// rarity pips — filled in that rarity's color once you've found it.
private struct GearCodexRow: View {
    let codex: Codex
    let baseName: String
    let iconName: String

    private var foundAny: Bool { ItemRarity.allCases.contains { codex.hasFound(baseName, rarity: $0) } }
    /// The rarest version found, which colors the icon frame.
    private var best: ItemRarity? { ItemRarity.allCases.last { codex.hasFound(baseName, rarity: $0) } }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 6)
                    .fill((best?.uiColor ?? Theme.Palette.ash).opacity(0.15))
                RoundedRectangle(cornerRadius: 6)
                    .stroke(best?.uiColor ?? Theme.Palette.ash.opacity(0.5), lineWidth: 1.5)
                Image(iconName)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .padding(5)
                    .opacity(foundAny ? 1 : 0.15)
                    .saturation(foundAny ? 1 : 0)
            }
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 6) {
                Text(foundAny ? baseName : "???")
                    .font(Theme.Fonts.label(14))
                    .foregroundStyle(foundAny ? Theme.Palette.parchment : Theme.Palette.ash)
                HStack(spacing: 6) {
                    ForEach(ItemRarity.allCases, id: \.self) { rarity in
                        let found = codex.hasFound(baseName, rarity: rarity)
                        Circle()
                            .fill(found ? rarity.uiColor : .clear)
                            .overlay(Circle().stroke(found ? rarity.uiColor : Theme.Palette.ash.opacity(0.6),
                                                     lineWidth: 1.5))
                            .frame(width: 12, height: 12)
                            .shadow(color: found ? rarity.uiColor.opacity(0.6) : .clear, radius: 3)
                    }
                }
            }
            Spacer()
        }
        .padding(10)
        .gamePanel(cornerRadius: 12)
    }
}

// MARK: - Shared

private func sectionTitle(_ text: String) -> some View {
    Text(text)
        .font(Theme.Fonts.label(12))
        .tracking(2)
        .foregroundStyle(Theme.Palette.dust)
        .padding(.top, 6)
}
