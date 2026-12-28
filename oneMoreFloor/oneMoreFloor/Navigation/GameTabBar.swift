// GameTabBar.swift
// The custom bottom tab bar and the GameTab enum it switches between.
// On a closed, sideways iPhone Duo it stands on end instead, as a rail.

import SwiftUI

// MARK: - Tab Navigation

/// Upgrades and Items used to be separate tabs; they're one Hero tab now
/// (see Tabs/HeroTab.swift).
enum GameTab { case hero, battle, prestige, quests }

/// Where the tabs stand on a closed, sideways iPhone Duo: in the strip iOS
/// keeps clear beside the camera. It used to sit empty while the bar along the
/// bottom took height from the fight, and that pose has none to spare.
struct TabRail: Equatable {
    /// The camera's side. It swaps when the phone is turned the other way up.
    let side: HorizontalEdge
    let width: CGFloat

    /// Clears the camera, which sits in the strip's top corner on the left and,
    /// with the phone turned the other way up, its bottom corner on the right.
    static let cameraClearance: CGFloat = 66
}

struct CustomGameTabBar: View {
    @Binding var selectedTab: GameTab
    let hasClaimableQuest: Bool
    /// Pulse the HERO tab: the SPEND YOUR GOLD hint is pointing at it.
    var highlightHero = false
    /// Nil for the usual bar along the bottom.
    var rail: TabRail? = nil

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
        if let rail { standing(rail) } else { bottomBar }
    }

    private func standing(_ rail: TabRail) -> some View {
        let onLeft = rail.side == .leading
        return VStack(spacing: 0) {
            ForEach(tabs, id: \.label) { def in
                tabButton(def)
                    .frame(maxHeight: .infinity)
            }
        }
        .padding(onLeft ? .top : .bottom, TabRail.cameraClearance)
        .frame(width: rail.width)
        .background(
            LinearGradient(colors: [Theme.Palette.stoneHi, barColor],
                           startPoint: onLeft ? .trailing : .leading,
                           endPoint: onLeft ? .leading : .trailing)
                .ignoresSafeArea()
        )
        .overlay(alignment: onLeft ? .trailing : .leading) {
            // The same carved edge as the bottom bar, on the dungeon's side.
            Rectangle().fill(Theme.Palette.stoneEdge.opacity(0.6)).frame(width: 1)
                .ignoresSafeArea()
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 0) {
            ForEach(tabs, id: \.label) { def in
                tabButton(def)
            }
        }
        .frame(height: Self.height)
        .background(
            LinearGradient(colors: [Theme.Palette.stoneHi, barColor],
                           startPoint: .top, endPoint: .bottom)
                // On an open, sideways iPhone Duo the stone runs on across the
                // whole screen, as the ledge the bottle stands on.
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
