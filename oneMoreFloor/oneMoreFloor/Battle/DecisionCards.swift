// DecisionCards.swift
// The raid briefing. (The Rest / Descend choice is in RestCampView.swift.)
// (First-run onboarding now lives in Onboarding/Tutorial.swift as in-game coach bubbles.)

import SwiftUI

// MARK: - Raid Briefing

/// Shown before committing to a raid: the prize, the escape payouts, the wave
/// layout, what's at stake, and a danger read — so it's an informed gamble
/// instead of a blind one. BEGIN RAID launches; BACK returns to the rest site.
struct RaidBriefingView: View {
    let game: DungeonGame
    let onBegin: () -> Void
    let onBack: () -> Void

    private let accentRaid = Color(red: 0.75, green: 0.35, blue: 1.00)

    var body: some View {
        let blessings = game.activeEffects.filter { $0.isBlessing }
        let danger    = game.raidDanger

        VStack(spacing: 14) {
            // Header.
            VStack(spacing: 4) {
                Image(systemName: "flag.2.crossed.fill")
                    .accessibilityHidden(true)
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(accentRaid)
                    .gameShadow(3)
                Text("RAID BRIEFING")
                    .font(Theme.Fonts.label(11))
                    .tracking(2)
                    .foregroundStyle(accentRaid)
                Text("\(Image(systemName: game.currentZone.icon)) \(game.currentZone.name)")
                    .accessibilityLabel(game.currentZone.name)
                    .font(Theme.Fonts.display(22))
                    .foregroundStyle(Theme.Palette.parchment)
                    .gameShadow(3)
            }

            // The waves: 2, 3, then 4 with the boss.
            HStack(spacing: 8) {
                ForEach(1...3, id: \.self) { wave in
                    VStack(spacing: 4) {
                        Text("WAVE \(wave)")
                            .font(Theme.Fonts.label(10))
                            .foregroundStyle(Theme.Palette.dust)
                        HStack(spacing: 1) {
                            ForEach(0..<RaidScene.enemyCount(wave: wave), id: \.self) { i in
                                let isBoss = wave == 3 && i == RaidScene.enemyCount(wave: wave) - 1
                                Image(systemName: isBoss ? "crown.fill" : "person.fill")
                                    .font(.system(size: isBoss ? 13 : 11, weight: .bold))
                                    .foregroundStyle(isBoss ? Theme.Palette.blood : Theme.Palette.parchment.opacity(0.8))
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.3)))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Wave \(wave), \(RaidScene.enemyCount(wave: wave)) enemies"
                                        + (wave == 3 ? ", including the boss" : ""))
                }
            }

            // Prize vs. stakes.
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("PRIZE").font(Theme.Fonts.label(10)).tracking(1).foregroundStyle(Theme.Palette.dust)
                    Text("+\(game.raidShardReward) ◈")
                        .accessibilityLabel("\(game.raidShardReward) soul shards")
                        .font(Theme.Fonts.number(24))
                        .foregroundStyle(Theme.Palette.shard)
                        .gameShadow(2)
                    Text("+ boss-tier loot")
                        .font(Theme.Fonts.label(11))
                        .foregroundStyle(Theme.Palette.gold)
                    Text("Escape early: +\(game.raidEscapeReward(wavesCleared: 1)) / +\(game.raidEscapeReward(wavesCleared: 2)) ◈")
                        .accessibilityLabel("Escape early for \(game.raidEscapeReward(wavesCleared: 1)) or \(game.raidEscapeReward(wavesCleared: 2)) soul shards")
                        .font(Theme.Fonts.label(10))
                        .foregroundStyle(Theme.Palette.dust)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 5) {
                    Text("AT STAKE").font(Theme.Fonts.label(10)).tracking(1).foregroundStyle(Theme.Palette.dust)
                    if blessings.isEmpty && game.atRiskGold == 0 {
                        Text("Nothing but pride")
                            .font(Theme.Fonts.label(13))
                            .foregroundStyle(Theme.Palette.parchment)
                    }
                    if !blessings.isEmpty {
                        HStack(spacing: 2) { ForEach(blessings) { Text($0.icon).font(.system(size: 15)) } }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(blessings.map(\.name).joined(separator: ", "))
                        Text("\(blessings.count) blessing\(blessings.count == 1 ? "" : "s")")
                            .font(Theme.Fonts.label(11))
                            .foregroundStyle(Theme.Palette.parchment.opacity(0.8))
                    }
                    if game.atRiskGold > 0 {
                        Label("\(game.atRiskGold) gold", systemImage: "bag.fill")
                            .font(Theme.Fonts.label(13))
                            .foregroundStyle(Theme.Palette.gold)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.3)))

            // Danger read (on auto-attack — tapping and blessings improve the odds).
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .accessibilityHidden(true)
                    .foregroundStyle(dangerColor(danger))
                Text("DANGER")
                    .font(Theme.Fonts.label(11)).tracking(1)
                    .foregroundStyle(Theme.Palette.dust)
                Text(danger.rawValue)
                    .font(Theme.Fonts.display(16))
                    .foregroundStyle(dangerColor(danger))
                    .gameShadow(1)
                Spacer()
                Text(dangerHint(danger))
                    .font(Theme.Fonts.label(10))
                    .foregroundStyle(Theme.Palette.dust)
            }
            .padding(.horizontal, 12)
            .frame(height: 38)
            .gamePanel(tint: dangerColor(danger).opacity(0.7), cornerRadius: 12)

            // Commit or back out.
            HStack(spacing: 10) {
                Button(action: onBack) {
                    Label("BACK", systemImage: "chevron.left")
                        .font(Theme.Fonts.display(16))
                        .foregroundStyle(Theme.Palette.parchment)
                }
                .buttonStyle(ChunkyButtonStyle(face: Theme.Palette.stoneHi, lip: .black, cornerRadius: 14, depth: 5))
                .frame(width: 110)

                Button {
                    Haptics.impact(.heavy)
                    onBegin()
                } label: {
                    Label("BEGIN RAID", systemImage: "flag.2.crossed.fill")
                        .font(Theme.Fonts.display(18))
                        .foregroundStyle(.white)
                        .gameShadow()
                }
                .buttonStyle(ChunkyButtonStyle(face: accentRaid.mix(with: .black, by: 0.25),
                                               lip: accentRaid.mix(with: .black, by: 0.7),
                                               cornerRadius: 14, depth: 5))
            }
            .frame(height: 64)
        }
        .padding(18)
        .gamePanel(tint: accentRaid.opacity(0.7), cornerRadius: 20)
        .overlayCardWidth()
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    /// The hint beside the rating — must agree with it ("tap fast to beat it"
    /// next to LOW read as a contradiction).
    private func dangerHint(_ danger: DungeonGame.RaidDanger) -> String {
        switch danger {
        case .low:      return "you've got this"
        case .moderate: return "tap to stay safe"
        case .high:     return "tap fast to survive"
        case .deadly:   return "blessings + fast taps"
        }
    }

    private func dangerColor(_ danger: DungeonGame.RaidDanger) -> Color {
        switch danger {
        case .low:      return Theme.Palette.life
        case .moderate: return Theme.Palette.warning
        case .high:     return Theme.Palette.flame
        case .deadly:   return Theme.Palette.blood
        }
    }
}
