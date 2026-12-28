// GameTabBar.swift
// The custom bottom tab bar and the GameTab enum it switches between.

import SwiftUI

// MARK: - Tab Navigation

/// Upgrades and Items used to be separate tabs; they're one Hero tab now
/// (see Tabs/HeroTab.swift).
enum GameTab { case hero, battle, prestige, quests }

struct CustomGameTabBar: View {
    @Binding var selectedTab: GameTab
    let hasClaimableQuest: Bool
    /// Pulse the HERO tab: the SPEND YOUR GOLD hint is pointing at it.
    var highlightHero = false

    private struct TabDef {
        let tab: GameTab
        let label: String
        let icon: String
    }

    private let tabs: [TabDef] = [
        .init(tab: .hero,     label: "HERO",     icon: "figure.fencing"),
        .init(tab: .battle,   label: "BATTLE",   icon: "shield.fill"),
        .init(tab: .prestige, label: "PRESTIGE", icon: "sparkles"),
        .init(tab: .quests,   label: "QUESTS",   icon: "scroll.fill"),
    ]

    /// Also the height of the ledge under the bottle (SlainBottlePanel).
    static let height: CGFloat = 56

    // Theme tokens: warm stone bar, gold for the selected tab.
    private let barColor        = Theme.Palette.stone
    private let selectedColor   = Theme.Palette.gold
    private let unselectedColor = Theme.Palette.ash

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs, id: \.label) { def in
                tabButton(def)
            }
        }
        .frame(height: Self.height)
        .background(
            LinearGradient(colors: [Theme.Palette.stoneHi, barColor],
                           startPoint: .top, endPoint: .bottom)
                // Sideways on an iPhone Duo, the stone runs on across the whole
                // screen: as the ledge the bottle stands on when it's open,
                // and under the camera's margin when it's closed.
                .ignoresSafeArea(edges: [.bottom, .horizontal])
        )
        .overlay(alignment: .top) {
            // Carved top edge: a dark groove over a faint highlight.
            VStack(spacing: 0) {
                Rectangle().fill(Color.black.opacity(0.8)).frame(height: 1)
                Rectangle().fill(Theme.Palette.stoneEdge.opacity(0.6)).frame(height: 1)
            }
            .ignoresSafeArea(edges: .horizontal)
        }
    }

    private func tabButton(_ def: TabDef) -> some View {
        let isSelected = selectedTab == def.tab
        let isBattle   = def.tab == .battle
        let showBadge  = def.tab == .quests && hasClaimableQuest
        let isHinted   = def.tab == .hero && highlightHero && !isSelected

        return Button {
            Haptics.impact(.light)
            SoundManager.shared.play("ui_tab")
            selectedTab = def.tab
        } label: {
            VStack(spacing: 3) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: def.icon)
                        .font(.system(size: isBattle ? 22 : 18, weight: isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected || isHinted ? selectedColor : unselectedColor)
                        .frame(width: 28, height: 24)
                        // Selected icon glows like a lit torch.
                        .shadow(color: isSelected ? selectedColor.opacity(0.7) : .clear, radius: 6)
                        .gameShadow(isSelected ? 2 : 0)
                        // The hinted tab glows gold and bounces until opened.
                        .shadow(color: isHinted ? selectedColor.opacity(0.9) : .clear, radius: 8)
                        .symbolEffect(.bounce, options: .repeat(.periodic(delay: 1.0)), isActive: isHinted)

                    if showBadge {
                        Circle()
                            .fill(Theme.Palette.blood)
                            .frame(width: 7, height: 7)
                            .offset(x: 5, y: -2)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .animation(.spring(response: 0.3, dampingFraction: 0.6), value: showBadge)

                Text(def.label)
                    .font(Theme.Fonts.label(10))
                    .foregroundStyle(isSelected ? selectedColor : unselectedColor)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 8)
            .padding(.bottom, 6)
            .overlay(alignment: .top) {
                if isSelected {
                    Capsule()
                        .fill(selectedColor)
                        .frame(width: 20, height: 2)
                }
            }
        }
        .buttonStyle(.plain)
        // Say which tab is open, and what the quests tab's red dot means.
        .accessibilityLabel(def.label.capitalized)
        .accessibilityValue(showBadge ? "Reward ready" : "")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
