// HordeView.swift
// The horde on screen: the scene edge to edge, the wave and drum up top, and the
// hero's health, ability and DODGE where the thumbs are.
//
// The rules are in HordeFight and the drawing in HordeScene. This view shows
// HordeHUD's numbers and passes taps along.

import SwiftUI
import SpriteKit

struct HordeView: View {
    let game: DungeonGame

    @State private var scene: HordeScene
    @State private var banner: String?

    /// An open, sideways iPhone Duo fights on the left, with everything else on
    /// the right. The arena then runs on behind the hero panel.
    @Environment(\.fightMargin) private var fightMargin
    @Environment(\.isCompactHUD) private var compact
    @State private var panelHeight: CGFloat = 0

    private var hud: HordeHUD { scene.hud }

    init(game: DungeonGame) {
        self.game = game
        _scene = State(initialValue: HordeScene(fight: game.makeHordeFight(),
                                                // Wearing their gear, like everywhere else.
                                                hero: game.character.wearing(game.heroLook),
                                                zoneID: game.currentZone.id))
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            Theme.Palette.abyss.ignoresSafeArea()

            VStack(spacing: 0) {
                ZStack(alignment: .top) {
                    ZStack {
                        ArenaSceneView(scene: scene, opacity: 1, shakeTrigger: hud.shakeTrigger)
                        HurtFlashOverlay(trigger: hud.hurtTrigger)
                        // Same frame as the scene, so a tap lands on the enemy under it.
                        Color.clear
                            .contentShape(Rectangle())
                            .ignoresSafeArea(edges: [.top, .horizontal])
                            .gesture(SpatialTapGesture().onEnded { scene.tap(at: $0.location) })
                    }
                    // A negative margin: this much taller than the space it's given.
                    .padding(.bottom, fightMargin > 0 ? -panelHeight : 0)

                    VStack(spacing: compact ? 6 : 10) {
                        header
                        drumRow.allowsHitTesting(false)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14)

                    if let banner {
                        Text(banner)
                            .font(Theme.Fonts.display(38))
                            .foregroundStyle(hud.bannerIsBoss ? Theme.Palette.blood : Theme.Palette.parchment)
                            .gameShadow(4)
                            // Above the crowd, so it never hides who's attacking.
                            .padding(.top, compact ? 96 : 150)
                            .allowsHitTesting(false)
                            .transition(.scale(scale: 1.6).combined(with: .opacity))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                heroPanel
                    .padding(.horizontal, 14)
                    .padding(.top, 8)
                    .padding(.bottom, compact ? 8 : 14)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { panelHeight = $0 }
            }
        }
        .onAppear(perform: connect)
        .task(id: hud.bannerTrigger) { await showBanner() }
    }

    private func connect() {
        scene.onKill = { game.recordHordeKill($0, isBoss: $1) }
        scene.onProgress = { game.recordHorde(scene.fight, saving: true) }
        scene.onFinished = { _ in
            game.recordHorde(scene.fight, saving: false)
            game.endHorde()
        }
    }

    private func showBanner() async {
        guard hud.bannerTrigger > 0 else { return }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
            banner = hud.bannerIsBoss ? "BOSS WAVE" : "WAVE \(hud.wave)"
        }
        try? await Task.sleep(for: .seconds(1.2))
        withAnimation(.easeIn(duration: 0.25)) { banner = nil }
    }

    // MARK: - Up top

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 0) {
                Text(hud.wave == 0 ? "THEY'RE COMING" : "WAVE \(hud.wave)")
                    .font(Theme.Fonts.display(24))
                    .foregroundStyle(Theme.Palette.horde)
                    .gameShadow(2)
                Text("\(hud.wavesHeld) held · best \(game.codex.bestHorde(zone: game.currentZone.id))")
                    .font(Theme.Fonts.label(12))
                    .foregroundStyle(Theme.Palette.parchment)
                    .gameShadow(1)
            }
            .accessibilityElement(children: .combine)
            Spacer()
            // Says what you'd walk away with, so leaving is never a guess.
            let shards = HordeRewards.shards(prize: game.horde?.prize ?? 0, wavesHeld: hud.wavesHeld)
            Button {
                Haptics.impact(.medium)
                scene.fight.leave()
            } label: {
                Label("LEAVE  +\(shards) ◈", systemImage: "figure.walk.departure")
                    .font(Theme.Fonts.display(16))
                    .foregroundStyle(.white)
                    .gameShadow()
                    .padding(.horizontal, 12)
            }
            .buttonStyle(ChunkyButtonStyle(face: Theme.Palette.lifeDeep, lip: Theme.Palette.lifeDeep.mix(with: .black, by: 0.6),
                                           cornerRadius: 12, depth: 4))
            .fixedSize(horizontal: true, vertical: false)
            .frame(height: 44)
            .accessibilityLabel("Leave with \(shards) soul shards")
        }
    }

    /// How long until the next wave, and how many are waiting outside.
    private var drumRow: some View {
        HStack(spacing: 10) {
            Image(systemName: "speaker.wave.3.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Theme.Palette.horde)
            GameBar(fraction: hud.drum, color: Theme.Palette.horde, height: 8, showsGhost: false)
            if hud.atTheDoor > 0 {
                Text("\(hud.atTheDoor) at the door")
                    .font(Theme.Fonts.label(12))
                    .foregroundStyle(Theme.Palette.flame)
                    .fixedSize()
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 28)
        .gamePanel(cornerRadius: 14, translucent: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Next wave in \(Int((hud.drum * HordeKnobs.drum).rounded())) seconds, \(hud.atTheDoor) waiting at the door")
    }

    // MARK: - Down below

    private var heroPanel: some View {
        let share = Double(hud.heroHp) / Double(max(1, game.heroMaxHp))
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(game.character.name.uppercased())
                    .font(Theme.Fonts.display(15))
                Spacer()
                Text("\(hud.heroHp) / \(game.heroMaxHp)")
                    .font(Theme.Fonts.number(13))
            }
            .foregroundStyle(Theme.Palette.parchment)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(game.character.name)
            .accessibilityValue("\(hud.heroHp) of \(game.heroMaxHp) health")
            GameBar(fraction: share,
                    color: share > 0.5 ? Theme.Palette.life : share > 0.25 ? Theme.Palette.warning : Theme.Palette.blood,
                    height: 14)
            if !compact {
                Label("Tap to strike · tap an enemy to hit it first", systemImage: "hand.tap.fill")
                    .font(Theme.Fonts.label(11))
                    .foregroundStyle(Theme.Palette.dust)
            }
            HStack(spacing: 10) {
                abilityButton
                dodgeButton
            }
            .frame(height: 52)
            .padding(.top, 4)
        }
        .padding(compact ? 10 : 14)
        .gamePanel(cornerRadius: 16)
    }

    private var abilityButton: some View {
        let ability = game.character.signatureAbility
        let ready = hud.abilityCooldown == 0
        return Button {
            if scene.fight.useAbility() { Haptics.impact(.heavy) }
        } label: {
            Label(ability.name.uppercased(), systemImage: ability.icon)
                .font(Theme.Fonts.display(15))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(ready ? Color.black.opacity(0.8) : Theme.Palette.ash)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(ChunkyButtonStyle(face: ready ? Theme.Palette.flame : Theme.Palette.stoneHi,
                                       lip: ready ? Theme.Palette.flame.mix(with: .black, by: 0.5) : .black,
                                       cornerRadius: 12, depth: 4))
        // The shade drains away as it cools down.
        .overlay {
            GeometryReader { button in
                Color.black.opacity(0.35).frame(width: button.size.width * hud.abilityCooldown)
            }
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .allowsHitTesting(false)
        }
        .disabled(!ready)
    }

    private var dodgeButton: some View {
        let now = hud.heavyIncoming
        return Button { scene.dodge() } label: {
            Label("DODGE", systemImage: "figure.run")
                .font(Theme.Fonts.display(16))
                .foregroundStyle(now ? .white : Theme.Palette.parchment)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(ChunkyButtonStyle(face: now ? Theme.Palette.blood : Theme.Palette.stoneHi,
                                       lip: now ? Theme.Palette.blood.mix(with: .black, by: 0.5) : .black,
                                       cornerRadius: 12, depth: 4))
        .scaleEffect(now ? 1.06 : 1)
        .animation(.spring(response: 0.25), value: now)
    }
}
