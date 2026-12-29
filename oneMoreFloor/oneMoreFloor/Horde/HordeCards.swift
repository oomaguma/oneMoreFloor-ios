// HordeCards.swift
// Everything about a horde that isn't the fight: the drums in the battle HUD,
// the stand or hide card, and the result card.

import SwiftUI

extension Theme.Palette {
    /// The horde's own color, so a glance tells it apart from camps and bosses.
    static let horde = Color(red: 0.75, green: 0.35, blue: 1.00)
}

extension HordeRewards.Trophy {
    var color: Color {
        switch self {
        case .bronze: return Color(red: 0.80, green: 0.50, blue: 0.25)
        case .silver: return Color(red: 0.78, green: 0.82, blue: 0.88)
        case .gold:   return Theme.Palette.gold
        }
    }
}

// MARK: - Drums

/// Two floors of warning, right under the greed gauge: greed is what called them.
struct HordeDrumsView: View {
    let floorsLeft: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Label(floorsLeft == 1 ? "DRUMS · NEXT FLOOR" : "DRUMS · \(floorsLeft) FLOORS AWAY",
              systemImage: "speaker.wave.3.fill")
            .font(Theme.Fonts.display(16))
            .foregroundStyle(.white)
            .gameShadow()
            .padding(.horizontal, 14)
            .frame(height: 32)
            .gamePanel(tint: Theme.Palette.horde, cornerRadius: 16, translucent: true)
            // Beats like a drum: two knocks, then a rest.
            .phaseAnimator(reduceMotion ? [1.0] : [1.0, 1.08, 1.0, 1.08, 1.0]) { view, scale in
                view.scaleEffect(scale)
            } animation: { _ in .easeOut(duration: 0.22) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Drums. A horde is \(floorsLeft) floor\(floorsLeft == 1 ? "" : "s") away")
    }
}

// MARK: - Stand or hide

struct HordeCardView: View {
    let game: DungeonGame
    let isAuto: Bool

    @State private var secondsLeft = HordeDrums.autoHideSeconds

    var body: some View {
        let best = game.codex.bestHorde(zone: game.currentZone.id)
        VStack(spacing: 14) {
            VStack(spacing: 4) {
                Image(systemName: "person.3.fill")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(Theme.Palette.horde)
                    .accessibilityHidden(true)
                Text("THE HORDE IS HERE")
                    .font(Theme.Fonts.display(28))
                    .foregroundStyle(Theme.Palette.parchment)
                    .gameShadow(3)
            }

            Text("The waves never stop, and each one is stronger. Hold as many as you can, and leave whenever you like.")
                .font(Theme.Fonts.body(14))
                .foregroundStyle(Theme.Palette.parchment.opacity(0.85))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            // What it pays, and what it can and can't cost.
            VStack(alignment: .leading, spacing: 8) {
                fact("diamond.fill", "+\(game.hordePrize) soul shards for 5 waves, more for each one after", Theme.Palette.shard)
                fact("trophy.fill", best > 0 ? "Your best here: \(best) waves" : "No waves held here yet", Theme.Palette.gold)
                fact("heart.fill", "Overrun, you drop to a third of your health", Theme.Palette.blood)
                fact("bag.fill", "Your gold at risk is never touched", Theme.Palette.life)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 10).fill(.black.opacity(0.3)))

            HStack(spacing: 10) {
                choice("HIDE", icon: "eye.slash.fill",
                       detail: isAuto ? "by itself in \(secondsLeft)" : "Costs nothing",
                       face: Theme.Palette.stoneHi) {
                    SoundManager.shared.play("ui_back")
                    game.hideFromHorde()
                }
                choice("STAND", icon: "shield.fill", detail: "Health \(game.heroHp) / \(game.heroMaxHp)",
                       face: Theme.Palette.horde.mix(with: .black, by: 0.3)) {
                    SoundManager.shared.play("ui_confirm")
                    game.standAgainstHorde()
                }
            }
            .frame(height: 76)
        }
        .padding(18)
        .gamePanel(tint: Theme.Palette.horde.opacity(0.7), cornerRadius: 20)
        .overlayCardWidth()
        .padding(.horizontal, 16)
        // On AUTO nobody may be watching, so the horde passes by itself.
        .task(id: isAuto) {
            guard isAuto else { return }
            secondsLeft = HordeDrums.autoHideSeconds
            while secondsLeft > 0 {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                secondsLeft -= 1
            }
            game.hideFromHorde(onItsOwn: true)
        }
    }

    private func fact(_ icon: String, _ text: String, _ color: Color) -> some View {
        Label {
            Text(text)
                .font(Theme.Fonts.body(13))
                .foregroundStyle(Theme.Palette.parchment)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: icon).foregroundStyle(color)
        }
    }

    private func choice(_ title: String, icon: String, detail: String, face: Color,
                        action: @escaping () -> Void) -> some View {
        Button {
            Haptics.impact(.medium)
            action()
        } label: {
            VStack(spacing: 3) {
                Label(title, systemImage: icon)
                    .font(Theme.Fonts.display(18))
                    .foregroundStyle(.white)
                    .gameShadow()
                Text(detail)
                    .font(Theme.Fonts.label(11))
                    .foregroundStyle(.white.opacity(0.8))
                    .monospacedDigit()
            }
        }
        .buttonStyle(ChunkyButtonStyle(face: face, lip: face.mix(with: .black, by: 0.6), cornerRadius: 14, depth: 5))
    }
}

// MARK: - How it went

/// Shown over the dungeon. Everything on it has been paid already.
struct HordeResultView: View {
    let outcome: HordeOutcome
    let zoneName: String
    let onContinue: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Text(outcome.isOverrun ? "OVERRUN" : "YOU GOT OUT")
                .font(Theme.Fonts.display(32))
                .foregroundStyle(outcome.isOverrun ? Theme.Palette.blood : Theme.Palette.frost)
                .gameShadow(4)

            VStack(spacing: 0) {
                Text("\(outcome.wavesHeld)")
                    .font(Theme.Fonts.number(64))
                    .foregroundStyle(Theme.Palette.parchment)
                    .gameShadow(4)
                Text(outcome.wavesHeld == 1 ? "WAVE HELD" : "WAVES HELD")
                    .font(Theme.Fonts.label(12))
                    .tracking(2)
                    .foregroundStyle(Theme.Palette.dust)
            }
            .accessibilityElement(children: .combine)

            if let trophy = outcome.newTrophy {
                Label("\(trophy.name.uppercased()) TROPHY", systemImage: "trophy.fill")
                    .font(Theme.Fonts.display(22))
                    .foregroundStyle(trophy.color)
                    .gameShadow(2)
                    .symbolEffect(.bounce, options: .nonRepeating)
            }
            Text(outcome.isNewBest ? "Your best in \(zoneName)!" : "Best in \(zoneName): \(outcome.best)")
                .font(Theme.Fonts.label(13))
                .foregroundStyle(outcome.isNewBest ? Theme.Palette.gold : Theme.Palette.dust)

            HStack(spacing: 26) {
                figure("+\(outcome.shards) ◈", "shards", Theme.Palette.shard)
                    .accessibilityLabel("\(outcome.shards) soul shards earned")
                figure("\(outcome.kills)", "slain", Theme.Palette.blood)
            }

            ForEach(outcome.loot) { item in
                HStack(spacing: 10) {
                    ItemIconView(item: item, size: 34)
                    Text(item.name)
                        .font(Theme.Fonts.label(14))
                        .foregroundStyle(item.rarity.uiColor)
                    Spacer(minLength: 0)
                }
            }

            Text(outcome.isOverrun ? "You crawl away with a third of your health. Your gold is safe where it was."
                                   : "You slip away with the health you had left.")
                .font(Theme.Fonts.body(13))
                .foregroundStyle(Theme.Palette.parchment.opacity(0.8))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                SoundManager.shared.play("ui_confirm")
                onContinue()
            } label: {
                Text("CONTINUE")
                    .font(Theme.Fonts.display(18))
                    .foregroundStyle(Theme.Palette.parchment)
                    .gameShadow()
            }
            .buttonStyle(ChunkyButtonStyle(face: Theme.Palette.stoneHi, lip: .black, cornerRadius: 14, depth: 5))
            .frame(height: 56)
        }
        .padding(22)
        .gamePanel(tint: (outcome.newTrophy?.color ?? Theme.Palette.horde).opacity(0.75), cornerRadius: 22)
        .overlayCardWidth()
        .padding(.horizontal, 24)
        .onAppear { if outcome.newTrophy != nil { SoundManager.shared.play("8_bit_positive_long") } }
    }

    private func figure(_ value: String, _ label: String, _ color: Color) -> some View {
        VStack(spacing: 0) {
            Text(value).font(Theme.Fonts.number(30)).foregroundStyle(color).gameShadow(2)
            Text(label).font(Theme.Fonts.label(11)).foregroundStyle(Theme.Palette.dust)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(value) \(label)")
    }
}
