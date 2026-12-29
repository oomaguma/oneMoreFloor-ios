// CharacterSelectView.swift
// Character select: the heroes' camp, where you pick a class (or a dynasty heir)
// for a new run. Tap a hero to meet them, then press the gold button to choose.
// The camp itself is drawn by HeroCampScene.swift.

import SwiftUI
import SpriteKit

// MARK: - Character Select

struct DynastySelectContext {
    let retiringCharacterID: String
    let retiredCharacterIDs: [String]

    var retiringCharacterName: String {
        CharacterClass.all.first { $0.id == retiringCharacterID }?.name ?? "Hero"
    }
    // nil when the legacy for this character has already been claimed
    var pendingLegacyBonus: LegacyBonus? {
        guard !retiredCharacterIDs.contains(retiringCharacterID) else { return nil }
        return CharacterClass.all.first { $0.id == retiringCharacterID }?.legacyBonus
    }
}

struct CharacterSelectView: View {
    let onCancel: (() -> Void)?
    let onSelect: (CharacterClass) -> Void
    var dynastyContext: DynastySelectContext? = nil
    // True only for the title screen's "New Hero" flow, which really does wipe
    // the save. Mid-run hero swaps (Change Hero) keep every soul shard,
    // prestige upgrade, and deepest-floor record, so they get a reassuring
    // message instead of the data-loss warning.
    var isDestructiveReset: Bool = true
    var currentHeroID: String? = nil

    /// The hero being looked at. Nothing is chosen until the gold button.
    @State private var hero: CharacterClass
    @State private var scene = HeroCampScene()
    /// The open space between the heading and the panel, measured on screen.
    @State private var campArea: CGRect = .zero

    /// `currentHeroID` is who the player has now, so the camp opens on them.
    init(onCancel: (() -> Void)? = nil,
         onSelect: @escaping (CharacterClass) -> Void,
         dynastyContext: DynastySelectContext? = nil,
         isDestructiveReset: Bool = true,
         currentHeroID: String? = nil) {
        self.onCancel = onCancel
        self.onSelect = onSelect
        self.dynastyContext = dynastyContext
        self.isDestructiveReset = isDestructiveReset
        self.currentHeroID = currentHeroID
        let startID = currentHeroID ?? dynastyContext?.retiringCharacterID
        _hero = State(initialValue: CharacterClass.all.first { $0.id == startID } ?? .soldier)
    }

    private static let space = "camp screen"

    var body: some View {
        GeometryReader { geo in
            // Tall screens put the panel under the camp. Wide ones (an iPhone
            // Duo or iPad on its side) put it on the right, which leaves the
            // camp about as square as it is on a phone.
            let isWide = geo.size.width > geo.size.height
            ZStack {
                campPicture
                if isWide {
                    HStack(spacing: 0) {
                        VStack(spacing: 0) { heading(isShort: geo.size.height < 500); camp }
                        panel(isShort: geo.size.height < 700)
                            .frame(width: geo.size.width >= 800 ? 320 : 256)
                            .padding(.trailing, 16)
                    }
                    .padding(.vertical, 8)
                } else {
                    VStack(spacing: 0) {
                        heading(isShort: false)
                        camp
                        panel(isShort: geo.size.height < 700)
                            .frame(maxWidth: 520)
                            .padding(.horizontal, 12)
                            .padding(.bottom, 8)
                    }
                }
            }
            .overlay(alignment: .topLeading) { backButton }
        }
        .coordinateSpace(.named(Self.space))
        // At prestige this is a sheet, and its grab handle needs room up top.
        .safeAreaPadding(.top, dynastyContext != nil ? 12 : 0)
        .preferredColorScheme(.dark)
        .onAppear { scene.select(hero, showOff: false) }
    }

    // MARK: The camp

    /// The painting runs to every edge of the screen, behind everything else.
    private var campPicture: some View {
        GeometryReader { full in
            // The camp area was measured inside the safe area. The picture
            // starts at the screen's real corner, so shift one onto the other.
            let corner = full.frame(in: .named(Self.space)).origin
            SpriteView(scene: scene)
                .onChange(of: campArea.offsetBy(dx: -corner.x, dy: -corner.y), initial: true) { _, area in
                    scene.update(layout: CampLayout(area: area))
                }
        }
        .overlay(alignment: .top) {
            // Settles the bright mountains down behind the heading.
            LinearGradient(colors: [Theme.Palette.abyss.opacity(0.6), .clear],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: 190)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)   // the hero buttons speak for it
    }

    /// The names and tap areas, laid over the heroes in the picture.
    private var camp: some View {
        Color.clear
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.space)) } action: { campArea = $0 }
            .overlay {
                GeometryReader { geo in
                    let layout = CampLayout(area: CGRect(origin: .zero, size: geo.size))
                    ForEach(CharacterClass.all) { hero in
                        if let spot = CampLayout.spots[hero.id] {
                            heroButton(hero, spot: spot, layout: layout)
                        }
                    }
                }
            }
    }

    @ViewBuilder
    private func heroButton(_ hero: CharacterClass, spot: CampLayout.Spot, layout: CampLayout) -> some View {
        let isSelected = hero.id == self.hero.id
        let area = layout.tapArea(for: spot)
        // Names grow with the heroes on an iPad, but not as fast.
        let nameSize = (isSelected ? 15.5 : 12) * max(1, min(1.7, layout.scale / 1.6))
        // The chosen hero's name drops a little, to clear the ring at their feet.
        let namePoint = layout.point(spot.feet.x, spot.feet.y + (isSelected ? 9 : 5))

        Button { look(at: hero) } label: { Color.clear.contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .frame(width: area.width, height: area.height)
            .position(x: area.midX, y: area.midY)
            .accessibilityLabel("\(hero.name), \(hero.role)")
            .accessibilityAddTraits(isSelected ? .isSelected : [])

        Text(hero.name)
            .font(Theme.Fonts.display(nameSize))
            .foregroundStyle(isSelected ? Theme.Palette.gold : Theme.Palette.parchment)
            .gameShadow()
            .fixedSize()
            .position(x: namePoint.x, y: namePoint.y + nameSize * 0.6)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func look(at newHero: CharacterClass) {
        Haptics.impact(.light)
        hero = newHero
        scene.select(newHero, showOff: true)
    }

    // MARK: Heading

    private func heading(isShort: Bool) -> some View {
        VStack(spacing: 5) {
            Text(dynastyContext != nil ? "CHOOSE NEW CHAMPION" : "CHOOSE YOUR HERO")
                .font(Theme.Fonts.display(isShort ? 21 : 26))
                .foregroundStyle(Theme.Palette.parchment)
                .gameShadow(3)
            if let note {
                Text(note.text)
                    .font(Theme.Fonts.label(12))
                    .foregroundStyle(note.color)
                    .shadow(color: .black, radius: 2, y: 1)
            }
        }
        .multilineTextAlignment(.center)
        .lineLimit(2)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, 48)      // clear of the back button
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }

    /// What choosing a hero will cost, or give. A first-time player has nothing
    /// to lose, so they see no note at all.
    private var note: (text: String, color: Color)? {
        if let ctx = dynastyContext {
            if let bonus = ctx.pendingLegacyBonus {
                return ("Retiring \(ctx.retiringCharacterName): \(bonus.description)", Theme.Palette.gold)
            }
            return ("\(ctx.retiringCharacterName)'s legacy already claimed.", Color.white.opacity(0.7))
        }
        guard onCancel != nil else { return nil }
        return isDestructiveReset
            ? ("Warning: starting a new hero resets all progress.", Color(red: 1.00, green: 0.54, blue: 0.36))
            : ("You'll restart at floor 1. Shards and prestige upgrades stay.", Color.white.opacity(0.85))
    }

    @ViewBuilder private var backButton: some View {
        if let onCancel {
            Button(action: onCancel) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.Palette.parchment)
                    .gameShadow()
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Back")
            .padding(.leading, 6)
        }
    }

    // MARK: Panel

    /// The chosen hero's panel. Every hero's panel is laid out, invisibly, in the
    /// same place, so it's always as tall as the tallest one. Otherwise the camp
    /// would shift up and down as descriptions wrap to different lengths.
    private func panel(isShort: Bool) -> some View {
        ZStack(alignment: .top) {
            ForEach(CharacterClass.all) { HeroPanel(hero: $0, legacy: legacy(of: $0), isShort: isShort) }
                .hidden()
            HeroPanel(hero: hero, legacy: legacy(of: hero), isShort: isShort)
        }
        .padding(.bottom, 8)
        .overlay(alignment: .bottom) { chooseButton(isShort: isShort) }
        .padding(14)
        .gamePanel(tint: hero.roleColor, cornerRadius: 16)
    }

    private func legacy(of hero: CharacterClass) -> String? {
        dynastyContext != nil ? hero.legacyBonus.description : nil
    }

    /// Change Hero, but looking at the hero the player already has. Switching
    /// restarts the run at floor 1, which would be a nasty surprise for someone
    /// who changed nothing, so the gold button simply goes back to the game.
    private var isStaying: Bool {
        onCancel != nil && !isDestructiveReset && hero.id == currentHeroID
    }

    private var chooseLabel: String {
        let verb = dynastyContext != nil ? "PRESTIGE AS"
            : isStaying ? "STAY AS"
            : (onCancel != nil && !isDestructiveReset) ? "SWITCH TO" : "START AS"
        return "\(verb) \(hero.name.uppercased())"
    }

    private func chooseButton(isShort: Bool) -> some View {
        Button {
            Haptics.impact(.medium)
            if isStaying { onCancel?() } else { onSelect(hero) }
        } label: {
            Text(chooseLabel)
                .font(Theme.Fonts.display(20))
                .tracking(1)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.horizontal, 12)
                .foregroundStyle(Color.black.opacity(0.8))
        }
        .buttonStyle(ChunkyButtonStyle(face: Theme.Palette.gold, lip: Theme.Palette.goldDeep,
                                       cornerRadius: 14, depth: 5))
        .frame(height: HeroPanel.buttonHeight(isShort: isShort))
    }
}

// MARK: - Hero Panel

/// Who a hero is and what they do. It leaves an empty strip at the bottom for
/// the gold button, which stays put while the words above it change.
private struct HeroPanel: View {
    let hero: CharacterClass
    let legacy: String?
    let isShort: Bool

    static func buttonHeight(isShort: Bool) -> CGFloat { isShort ? 48 : 58 }

    var body: some View {
        VStack(alignment: .leading, spacing: isShort ? 6 : 9) {
            HStack {
                Text(hero.name)
                    .font(Theme.Fonts.display(22))
                    .foregroundStyle(Theme.Palette.parchment)
                    .gameShadow()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Spacer(minLength: 8)
                Text(hero.role)
                    .font(Theme.Fonts.label(12))
                    .foregroundStyle(hero.roleColor)
                    .fixedSize()
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(hero.roleColor.opacity(0.18), in: Capsule())
            }

            Text(hero.description)
                .font(Theme.Fonts.body(13))
                .foregroundStyle(Color.white.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)

            Text("\(Text(hero.signatureAbility.name + ":").foregroundStyle(Theme.Palette.parchment).bold()) \(hero.signatureAbility.blurb)")
                .font(Theme.Fonts.body(13))
                .foregroundStyle(Color.white.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 6) {
                stat("HP", hero.baseHP, Theme.Palette.life)
                stat("ATK", hero.baseATK, Theme.Palette.flame)
                stat("DEF", hero.baseDEF, Theme.Palette.frost)
                if hero.baseRegen > 0 { stat("RGN", hero.baseRegen, Theme.Palette.gold) }
            }

            if let legacy {
                Label("Legacy when retired: \(legacy)", systemImage: "crown.fill")
                    .font(Theme.Fonts.label(12))
                    .foregroundStyle(Theme.Palette.gold)
            }

            Spacer(minLength: 0)
                .frame(height: Self.buttonHeight(isShort: isShort))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func stat(_ label: String, _ value: Int, _ color: Color) -> some View {
        VStack(spacing: 0) {
            Text(label)
                .font(Theme.Fonts.label(10))
                .foregroundStyle(Color.white.opacity(0.6))
            Text("\(value)")
                .font(Theme.Fonts.number(17))
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 3)
        .background(Color.black.opacity(0.4), in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Role colors

extension CharacterClass {
    /// Tints the ring at the hero's feet and their panel.
    var roleColor: Color {
        switch role {
        case "Tank", "Paladin": return Color(red: 0.35, green: 0.60, blue: 1.00)
        case "Warrior", "Duelist", "Skirmisher": return Color(red: 1.00, green: 0.45, blue: 0.25)
        case "Ranger": return Color(red: 0.30, green: 0.85, blue: 0.45)
        case "Mage": return Color(red: 0.80, green: 0.40, blue: 1.00)
        case "Healer": return Color(red: 0.95, green: 0.82, blue: 0.30)
        default: return .white
        }
    }
}
