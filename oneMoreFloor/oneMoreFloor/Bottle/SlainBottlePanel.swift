// SlainBottlePanel.swift
// The left half of an unfolded, sideways iPhone Duo: the bottle of slain
// enemies, standing in the same dungeon as the fight. It has no background of
// its own. The tab bar's stone runs across the screen underneath, so the
// bottle stands on it, with the count and the way to the cellar.

import SwiftUI
import SpriteKit

struct SlainBottlePanel: View {
    let bottle: SlainBottle
    let bottlesFilled: Int
    let onOpenCellar: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Text("THE SLAIN")
                .font(Theme.Fonts.display(24))
                .foregroundStyle(Theme.Palette.parchment)
                .gameShadow()
                .padding(.vertical, 14)
                // Taps here still reach the dungeon behind and strike.
                .allowsHitTesting(false)

            LiveBottleView(enemyIDs: bottle.enemyIDs, bossSlots: bottle.bossSlots)
                // Bottom-aligned, so the glass touches the ledge.
                .frame(maxHeight: .infinity, alignment: .bottom)

            ledge
                .frame(height: CustomGameTabBar.height)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var ledge: some View {
        HStack(spacing: 18) {
            // System digits: the pixel font's 5 looks like an S ("0 / SO").
            Text(bottle.isFull ? "FULL" : "\(bottle.enemyIDs.count) / \(SlainBottle.capacity)")
                .font(Theme.Fonts.label(17))
                .monospacedDigit()
                .foregroundStyle(bottle.isFull ? Theme.Palette.gold : Theme.Palette.parchment)
            Button {
                SoundManager.shared.play("ui_tab")
                onOpenCellar()
            } label: {
                Label(bottlesFilled == 0 ? "CELLAR" : "CELLAR · \(bottlesFilled)", systemImage: "cabinet.fill")
                    .font(Theme.Fonts.label(13))
                    .foregroundStyle(Theme.Palette.gold)
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cellar, \(bottlesFilled) bottles")
        }
    }
}

// MARK: - Live bottle

/// The physics bottle on its own. Beside the fight it fills as you play; in
/// the cellar it's an old one to tip about.
struct LiveBottleView: View {
    let enemyIDs: [String]
    let bossSlots: Set<Int>

    @State private var scene = SlainBottleScene()

    var body: some View {
        SpriteView(scene: scene, options: [.allowsTransparency])
            // Same shape as the scene. In any other shape SpriteKit fills
            // the leftover space with solid black bars.
            .aspectRatio(scene.size, contentMode: .fit)
            // Appearing pours in everything collected so far; after that each
            // kill drops in as it happens.
            .onAppear { scene.show(enemyIDs: enemyIDs, bossSlots: bossSlots) }
            .onChange(of: enemyIDs) { _, updated in scene.show(enemyIDs: updated, bossSlots: bossSlots) }
            .accessibilityElement()
            .accessibilityLabel("Bottle holding \(enemyIDs.count) slain enemies")
    }
}
