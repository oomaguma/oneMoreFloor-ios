// JourneyViews.swift
// The screens journeys add: the ending, the short goodbye for a hero who turns
// back, and the JOURNEY / ENDLESS choice in the Prestige tab.

import SwiftUI

// MARK: - Ending

/// Full screen, once the Keeper has fallen. The hero stands in front of the fire
/// while their story appears line by line, then what it took, what it earned, and
/// their portrait lighting up among the eight.
///
/// It never closes by itself. After hours of climbing, nobody should lose their
/// ending to a stray thumb: a tap only brings up the rest of the page.
struct EndingOverlay: View {
    let hero: CharacterClass
    let finishedIDs: [String]
    /// What each finished hero wore at their own ending.
    var looks: [String: HeroLook] = [:]
    /// How often the hero fell on the way down. Nil when nobody was counting yet,
    /// and then the page doesn't mention it.
    let falls: Int?
    let shards: Int
    let onNextHero: () -> Void
    let onEndless: () -> Void
    /// Skips the slow reveal (previews and tests).
    var startsRevealed = false

    /// How much of the page is showing, counted in steps: the story's lines, then
    /// the falls, the legacy, the portraits and finally the buttons.
    @State private var step = 0
    @State private var mashGuard = MashGuard()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    private var ending: HeroEnding { .ending(for: hero.id) }
    private var fallsStep: Int { ending.lines.count + 1 }
    private var legacyStep: Int { falls == nil ? fallsStep : fallsStep + 1 }
    private var portraitStep: Int { legacyStep + 1 }
    private var lastStep: Int { legacyStep + 2 }
    private var isDone: Bool { startsRevealed || step >= lastStep }

    private func isShowing(_ needed: Int) -> Bool { startsRevealed || step >= needed }

    var body: some View {
        GeometryReader { screen in
            // A folded, sideways iPhone Duo is wide but short. Stacked buttons
            // would leave no room there for the story, so they go side by side.
            content(isShort: screen.size.height < 520, hasRoomForHero: screen.size.height > 700)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            // Whoever is still hammering STRIKE hasn't read a word yet.
            if mashGuard.isDeliberate() { withAnimation { step = lastStep } }
        }
        .task { await reveal() }
        .transition(.opacity)
    }

    /// One step at a time, each line staying up about as long as it takes to read.
    /// With VoiceOver or Reduce Motion the whole page is simply there.
    private func reveal() async {
        guard !startsRevealed, !voiceOver, !reduceMotion else { step = lastStep; return }
        try? await Task.sleep(for: .seconds(1.2))
        while step < lastStep, !Task.isCancelled {
            withAnimation(.easeOut(duration: 0.7)) { step += 1 }
            if step == portraitStep {
                SoundManager.shared.play("8_bit_chime_positive")
                Haptics.notify(.success)
            }
            let justShown = step <= ending.lines.count ? ending.lines[step - 1].count : 20
            try? await Task.sleep(for: .seconds(0.8 + Double(justShown) * 0.035))
        }
    }

    private func content(isShort: Bool, hasRoomForHero: Bool) -> some View {
        ZStack {
            // The dungeon goes up in flames behind the card. The card itself is
            // solid, so the fire can rage without making the story hard to read.
            Color.black.ignoresSafeArea()
            PixelFire().ignoresSafeArea()

            VStack(spacing: 0) {
                if hasRoomForHero {
                    HeroPortrait(hero: hero)
                        .frame(height: 110)
                        .shadow(color: Theme.Palette.ember.opacity(0.8), radius: 14)
                        .padding(.bottom, -4)   // feet on the card's edge
                }
                card(isShort: isShort)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
    }

    // The card is only as tall as its story, to leave the fire room.
    // When the story doesn't fit (large type, a folded Duo) it scrolls,
    // and the buttons stay outside the scroll, always on screen.
    private func card(isShort: Bool) -> some View {
        VStack(spacing: isShort ? 10 : 16) {
            ViewThatFits(in: .vertical) {
                story(isShort: isShort)
                ScrollView { story(isShort: isShort) }
            }

            let choices = isShort ? AnyLayout(HStackLayout(spacing: 10)) : AnyLayout(VStackLayout(spacing: 10))
            choices {
                Button(action: onNextHero) {
                    choiceLabel("NEXT HERO", detail: "+\(shards) ◈ for Endless · starts with nothing")
                }
                .buttonStyle(ChunkyButtonStyle(face: Theme.Palette.gold.mix(with: .black, by: 0.35),
                                               lip: Theme.Palette.goldDeep.mix(with: .black, by: 0.5),
                                               cornerRadius: 14, depth: 5))
                .frame(height: 64)
                .accessibilityLabel("Next hero. They start with nothing. \(shards) soul shards for Endless")

                Button(action: onEndless) {
                    choiceLabel("ONE MORE FLOOR", detail: "Endless, with everything you own")
                }
                .buttonStyle(ChunkyButtonStyle(face: Theme.Palette.stoneHi, lip: .black,
                                               cornerRadius: 14, depth: 5))
                .frame(height: 64)
            }
            // The buttons have a fixed height, so their text stops growing
            // where it stops fitting. The story itself grows and scrolls.
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .opacity(isDone ? 1 : 0)
            .disabled(!isDone)
        }
        .padding(isShort ? 16 : 22)
        .gamePanel(tint: Theme.Palette.gold.opacity(0.7), cornerRadius: 20)
        .overlayCardWidth()
    }

    /// Lines that aren't up yet keep their place, so the page never jumps.
    private func story(isShort: Bool) -> some View {
        VStack(spacing: isShort ? 8 : 14) {
            Text(Journey.lastFloorName)
                .font(Theme.Fonts.label(12))
                .tracking(3)
                .foregroundStyle(Theme.Palette.dust)
            Text(hero.name.uppercased())
                .font(Theme.Fonts.display(34))
                .foregroundStyle(Theme.Palette.gold)
                .gameShadow(3)
            Text(ending.reason)
                .font(Theme.Fonts.body(14).italic())
                .foregroundStyle(Theme.Palette.dust)
            ForEach(Array(ending.lines.enumerated()), id: \.offset) { index, line in
                Text(line)
                    .font(Theme.Fonts.body(16))
                    .foregroundStyle(Theme.Palette.parchment)
                    .opacity(isShowing(index + 1) ? 1 : 0)
            }
            if let falls {
                Text(Self.fallsLine(falls))
                    .font(Theme.Fonts.label(13))
                    .foregroundStyle(Theme.Palette.dust)
                    .padding(.top, 2)
                    .opacity(isShowing(fallsStep) ? 1 : 0)
            }
            Label("Legacy: \(hero.legacyBonus.description) in Endless", systemImage: "crown.fill")
                .font(Theme.Fonts.label(13))
                .foregroundStyle(Theme.Palette.gold)
                .opacity(isShowing(legacyStep) ? 1 : 0)
            portraits
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    static func fallsLine(_ falls: Int) -> String {
        switch falls {
        case 0:  return "Never fell. Not once."
        case 1:  return "Fell once. Got up once."
        default: return "Fell \(falls) times. Got up \(falls) times."
        }
    }

    /// All eight heroes: the finished ones in color, the rest still in the dark.
    /// This one steps out of the dark in front of you.
    private var portraits: some View {
        VStack(spacing: 6) {
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(CharacterClass.all) { other in
                    let isNew = other.id == hero.id
                    let isLit = isNew ? isShowing(portraitStep) : finishedIDs.contains(other.id)
                    HeroPortrait(hero: isNew ? hero : other.wearing(looks[other.id] ?? .plain), isMoving: false, isLit: isLit)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .scaleEffect(isNew && isLit ? 1.2 : 1, anchor: .bottom)
                        .shadow(color: isNew && isLit ? Theme.Palette.gold : .clear, radius: 6)
                }
            }
            Text("\(finishedIDs.count) of \(CharacterClass.all.count) journeys finished")
                .font(Theme.Fonts.label(12))
                .foregroundStyle(Theme.Palette.dust)
                .opacity(isShowing(portraitStep) ? 1 : 0)
        }
        .accessibilityElement(children: .combine)
        .padding(.top, 4)
    }

    private func choiceLabel(_ title: String, detail: String) -> some View {
        VStack(spacing: 2) {
            Text(title)
                .font(Theme.Fonts.display(18))
                .foregroundStyle(.white)
                .gameShadow()
            Text(detail)
                .font(Theme.Fonts.label(11))
                .foregroundStyle(.white.opacity(0.75))
        }
    }
}

// MARK: - Portrait

/// A hero as pixel art in SwiftUI: breathing, standing still, or as a dark shape
/// for someone whose story isn't finished yet.
struct HeroPortrait: View {
    let hero: CharacterClass
    var isMoving = true
    var isLit = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let frames = SpriteFrames.allFrames(of: hero.idle)
        Group {
            if frames.isEmpty {
                EmptyView()
            } else if isMoving && !reduceMotion {
                TimelineView(.periodic(from: .now, by: 0.15)) { clock in
                    picture(frames[Int(clock.date.timeIntervalSinceReferenceDate / 0.15) % frames.count])
                }
            } else {
                picture(frames[0])
            }
        }
        .accessibilityHidden(true)
    }

    private func picture(_ image: UIImage) -> some View {
        Image(uiImage: image)
            .renderingMode(isLit ? .original : .template)
            .interpolation(.none)
            .resizable()
            .scaledToFit()
            .foregroundStyle(Theme.Palette.ash.opacity(0.55))
    }
}

// MARK: - Farewell

/// The short goodbye for a hero who retires before the end. No fire and no
/// story: they didn't get that far. That's the point.
struct FarewellOverlay: View {
    let leaving: FallenHero
    let onDismiss: () -> Void

    private var hero: CharacterClass? {
        CharacterClass.all.first { $0.id == leaving.characterID }?.wearing(leaving.look ?? .plain)
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.85).ignoresSafeArea()
            VStack(spacing: 14) {
                if let hero {
                    HeroPortrait(hero: hero)
                        .frame(height: 90)
                        .scaleEffect(x: -1)   // facing the way they came
                }
                Text("The \(leaving.heroName) \(leaving.placeLine).")
                    .font(Theme.Fonts.display(24))
                    .foregroundStyle(Theme.Palette.parchment)
                    .gameShadow(3)
                Text("Whatever waits at the bottom is still waiting.")
                    .font(Theme.Fonts.body(15).italic())
                    .foregroundStyle(Theme.Palette.dust)
                Button("NEXT HERO", action: onDismiss)
                    .font(Theme.Fonts.display(18))
                    .foregroundStyle(.white)
                    .buttonStyle(ChunkyButtonStyle(face: Theme.Palette.stoneHi, lip: .black,
                                                   cornerRadius: 14, depth: 5))
                    .frame(height: 54)
                    .padding(.top, 6)
            }
            .multilineTextAlignment(.center)
            .padding(24)
            .gamePanel(tint: Theme.Palette.stoneEdge, cornerRadius: 20)
            .overlayCardWidth()
            .padding(.horizontal, 28)
        }
        .transition(.opacity)
    }
}

// MARK: - Run Mode Card

/// JOURNEY or ENDLESS, in the Prestige tab once Endless is open. Switching
/// starts a new run, so it asks first.
struct RunModeCard: View {
    let game: DungeonGame
    @State private var asking: RunMode?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(game.runMode == .journey ? "ON A JOURNEY" : "IN ENDLESS")
                .font(Theme.Fonts.display(22))
                .foregroundStyle(Theme.Palette.parchment)
                .gameShadow()
            Text(game.runMode == .journey
                 ? "Seventy floors, then \(Journey.lastFloorName)."
                 : "No last floor. How deep can you get?")
                .font(Theme.Fonts.body(13))
                .foregroundStyle(Color.white.opacity(0.75))
            HStack(spacing: 10) {
                startButton("NEW JOURNEY", icon: "flag.checkered", mode: .journey)
                startButton("ENDLESS", icon: "infinity", mode: .endless)
            }
            .frame(height: 46)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .gamePanel(tint: Theme.Palette.stoneEdge, cornerRadius: 16)
        .alert(asking == .endless ? "Start an Endless run?" : "Start a new journey?",
               isPresented: Binding(get: { asking != nil }, set: { if !$0 { asking = nil } }),
               presenting: asking) { mode in
            Button("Start", role: .destructive) { game.startRun(mode) }
            Button("Cancel", role: .cancel) { }
        } message: { mode in
            Text(startWarning(mode))
        }
    }

    private func startWarning(_ mode: RunMode) -> String {
        let lost = game.atRiskGold > 0 ? " The \(game.atRiskGold) gold at risk is lost." : ""
        switch mode {
        case .journey:
            return "Back to floor 1 with nothing. Your gold and gear wait for you in Endless." + lost
        case .endless where game.runMode == .endless:
            return "Back to floor 1. Your gold, gear and upgrades stay." + lost
        case .endless:
            return "Back to floor 1 with all your gold, gear, shards and legacy bonuses. Upgrades bought on this journey start over." + lost
        }
    }

    private func startButton(_ title: String, icon: String, mode: RunMode) -> some View {
        Button { asking = mode } label: {
            Label(title, systemImage: icon)
                .font(Theme.Fonts.label(13))
                .foregroundStyle(Theme.Palette.parchment)
        }
        .buttonStyle(ChunkyButtonStyle(face: Theme.Palette.stoneHi, lip: .black, cornerRadius: 12, depth: 4))
    }
}

// MARK: - Previews

#Preview("Ending") {
    EndingOverlay(hero: .knight, finishedIDs: ["soldier", "knight"], falls: 14, shards: 67,
                  onNextHero: {}, onEndless: {})
}

#Preview("Farewell") {
    FarewellOverlay(leaving: FallenHero(heroName: "Knight", characterID: "knight", floor: 43, goldLost: 0,
                                        greed: 1, slainBy: nil, date: .now, turnedBack: true)) {}
}
