// DecisionCards.swift
// The Rest / Descend choice. (The horde's stand or hide card is in Horde/HordeCards.swift.)
// (First-run onboarding now lives in Onboarding/Tutorial.swift as in-game coach bubbles.)

import SwiftUI

// MARK: - Rest Site (push-your-luck decision)

/// The camp after a boss (and the tutorial's scripted first camp): bank the
/// pot and heal, or push on with greed climbing.
struct RestSiteCardView: View {
    let game: DungeonGame
    let adManager: AdManager
    @State private var didDouble = false
    /// The tutorial's scripted first camp keeps the choice to Rest vs. Descend.
    @AppStorage(TutorialStep.storageKey) private var tutorialStepRaw = 0
    private var isFirstCamp: Bool { tutorialStepRaw == TutorialStep.firstCamp.rawValue }

    // Each path has its own color so the choice reads instantly:
    // green = safe, flame = greedy.
    private let accentRest    = Theme.Palette.life
    private let accentDescend = Theme.Palette.flame
    private let accentCamp    = Theme.Palette.frost

    var body: some View {
        restSiteCard
            .transition(.opacity.combined(with: .scale(scale: 0.96)))
    }

    private var restSiteCard: some View {
        VStack(spacing: 14) {
            // Header: campfire + the question the whole game is built on.
            VStack(spacing: 4) {
                Text("⛺")
                    .accessibilityHidden(true)
                    .font(.system(size: 40))
                Text("REST SITE")
                    .font(Theme.Fonts.label(11))
                    .tracking(2)
                    .foregroundStyle(accentCamp)
                Text("Push your luck?")
                    .font(Theme.Fonts.display(26))
                    .foregroundStyle(Theme.Palette.parchment)
                    .gameShadow(3)
            }

            // Tutorial: spell out the one decision this whole game is about.
            if isFirstCamp {
                Text("Your first camp. REST banks the gold and heals you, but greed resets. DESCEND keeps greed climbing, with the gold still at risk.")
                    .font(Theme.Fonts.body(13))
                    .foregroundStyle(Theme.Palette.parchment.opacity(0.85))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // The pot is the star: it's what you'd lose by pushing on and dying.
            VStack(spacing: 2) {
                HStack(spacing: 6) {
                    Image(systemName: "bag.fill").font(.system(size: 22, weight: .bold))
                    Text("\(game.atRiskGold)")
                        .font(Theme.Fonts.number(40))
                        .contentTransition(.numericText())
                }
                .foregroundStyle(Theme.Palette.gold)
                .gameShadow(3)
                Text("GOLD AT RISK")
                    .font(Theme.Fonts.label(10))
                    .tracking(1.5)
                    .foregroundStyle(Theme.Palette.flame)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(game.atRiskGold) gold at risk")

            // Supporting numbers: what's safe, and the greed you'd forfeit by resting.
            // Text("\(number)") adds the thousands comma by itself, but these go
            // through a String first, which doesn't. So .formatted() adds it.
            HStack(spacing: 0) {
                rsStat("BANKED", game.gold.formatted(), accentRest)
                rsDivider()
                rsStat("GREED", "×\(String(format: "%.1f", game.greedMultiplier))", Theme.greedColor(greedFraction(game)))
            }
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.3)))

            // Optional bonus: double the at-risk pot before deciding. Everyone
            // else watches an opt-in ad for it; Remove Ads buyers get a plain
            // button instead, the same deal as their crate and Sealed Chest.
            if game.atRiskGold > 0 && !isFirstCamp {
                if didDouble {
                    Label("2× POT APPLIED", systemImage: "checkmark.seal.fill")
                        .font(Theme.Fonts.label(13))
                        .foregroundStyle(Theme.Palette.gold)
                        .frame(maxWidth: .infinity)
                } else if StoreManager.shared.hasPurchasedRemoveAds {
                    Button {
                        Haptics.notify(.success)
                        game.atRiskGold *= 2
                        didDouble = true
                    } label: {
                        Label("DOUBLE THE POT", systemImage: "sparkles")
                            .font(Theme.Fonts.label(13))
                            .foregroundStyle(Theme.Palette.gold)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .strokeBorder(Theme.Palette.gold.opacity(0.6),
                                                  style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                            )
                    }
                    .buttonStyle(.plain)
                } else {
                    Button {
                        adManager.show(.bonus) {
                            game.atRiskGold *= 2
                            didDouble = true
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: adManager.isReady(.bonus) ? "play.circle.fill" : "hourglass")
                            Text(adManager.isReady(.bonus) ? "WATCH AD · DOUBLE THE POT" : "LOADING AD…")
                        }
                        .font(Theme.Fonts.label(13))
                        .foregroundStyle(adManager.isReady(.bonus) ? Theme.Palette.gold : Theme.Palette.ash)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(Theme.Palette.gold.opacity(adManager.isReady(.bonus) ? 0.6 : 0.15),
                                              style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(!adManager.isReady(.bonus))
                    // Counted once per showing, ready or not (see AdManager.logOffer).
                    .onAppear { adManager.logOffer(.bonus) }
                }
            }

            // The decision.
            HStack(spacing: 10) {
                choiceButton(label: "DESCEND",
                             icon: "arrow.down.to.line",
                             summary: "Greed climbs",
                             accent: accentDescend) { SoundManager.shared.play("ui_confirm"); trackChoice("descend"); game.descendPastRestSite() }

                choiceButton(label: "REST",
                             icon: "tent.fill",
                             summary: "Bank \(game.atRiskGold.formatted()) · heal",
                             accent: accentRest) { SoundManager.shared.play("ui_confirm"); trackChoice("rest"); game.rest() }
            }
            .frame(height: 76)

        }
        .padding(18)
        .gamePanel(tint: accentCamp.opacity(0.7), cornerRadius: 20)
        .overlayCardWidth()
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    // MARK: - Analytics

    /// Log the camp decision before the model acts on it — rest() resets
    /// greed and banks the pot, so reading them afterwards would report zeros.
    private func trackChoice(_ choice: String) {
        Analytics.restSiteChoice(choice, floor: game.currentFloor,
                                 greed: game.greedMultiplier, pot: game.atRiskGold)
    }

    private func rsStat(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Text(label)
                .font(Theme.Fonts.label(10))
                .tracking(1)
                .foregroundStyle(Theme.Palette.dust)
            Text(value)
                .font(Theme.Fonts.number(18))
                .foregroundStyle(color)
                .gameShadow(1)
        }
        .frame(maxWidth: .infinity)
    }

    private func rsDivider() -> some View {
        Rectangle().fill(Theme.Palette.stoneEdge.opacity(0.6)).frame(width: 1, height: 28)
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
                    .font(Theme.Fonts.label(10))
                    .foregroundStyle(.white.opacity(0.75))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 6)
            }
        }
        .buttonStyle(ChunkyButtonStyle(face: accent.mix(with: .black, by: 0.3),
                                       lip: accent.mix(with: .black, by: 0.7),
                                       cornerRadius: 14, depth: 5))
    }
}
