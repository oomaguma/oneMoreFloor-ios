// LiveBottleView.swift
// One of the cellar's bottles up close, with real physics: tip it, tap it.
// It used to stand beside the fight on an unfolded iPhone Duo too, until the
// next enemy took that spot (Battle/WaitingEnemy.swift).

import SwiftUI
import SpriteKit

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
