// Theme.swift
// The game's design system, all in one place.
//
// Before the glow-up, every view hand-rolled its own `Color(red:green:blue:)`
// and `.font(.system(... design: .monospaced))`. That's why the game read like
// a terminal: there was no shared visual language, just a lot of one-offs.
//
// This file is that shared language. Views should reach for `Theme.Palette`,
// `Theme.Fonts`, and the reusable pieces below instead of raw values. The
// payoff: changing the game's whole look (e.g. swapping in a pixel font later)
// becomes a one-line edit here instead of a hunt through 3,000 lines of views.

import SwiftUI

enum Theme {

    // MARK: - Palette
    //
    // A warm, torch-lit dungeon palette. Backgrounds are warm near-blacks (not
    // the old cold blue-grey), so the orange of torches and greed feels at home.

    enum Palette {
        // Surfaces, darkest to lightest.
        static let abyss     = Color(red: 0.045, green: 0.035, blue: 0.055)  // page background
        static let stone     = Color(red: 0.11,  green: 0.09,  blue: 0.10)   // panel fill
        static let stoneHi   = Color(red: 0.17,  green: 0.14,  blue: 0.14)   // panel top highlight
        static let stoneEdge = Color(red: 0.30,  green: 0.24,  blue: 0.20)   // panel border

        // Text.
        static let parchment = Color(red: 0.96, green: 0.90, blue: 0.78)     // primary text
        static let dust      = Color(red: 0.70, green: 0.63, blue: 0.55)     // secondary text
        static let ash       = Color(red: 0.45, green: 0.40, blue: 0.37)     // disabled / hints

        // Currencies.
        static let gold      = Color(red: 1.00, green: 0.80, blue: 0.28)
        static let goldDeep  = Color(red: 0.75, green: 0.50, blue: 0.10)
        static let shard     = Color(red: 0.55, green: 0.85, blue: 1.00)

        // Combat.
        static let blood     = Color(red: 0.92, green: 0.22, blue: 0.22)     // enemy HP, damage
        static let life      = Color(red: 0.35, green: 0.90, blue: 0.45)     // hero HP, heals, rest
        static let lifeDeep  = Color(red: 0.12, green: 0.45, blue: 0.20)
        static let frost     = Color(red: 0.45, green: 0.85, blue: 1.00)     // dodge, shields
        static let warning   = Color(red: 1.00, green: 0.78, blue: 0.20)     // low HP

        // Greed heat ramp: ember -> flame -> inferno. `greedColor(_:)` blends these.
        static let ember     = Color(red: 1.00, green: 0.78, blue: 0.30)
        static let flame     = Color(red: 1.00, green: 0.45, blue: 0.15)
        static let inferno   = Color(red: 0.95, green: 0.15, blue: 0.35)
    }

    // MARK: - Greed heat
    //
    // Greed is the game's identity, so its color *escalates*: a calm amber at
    // ×1.0, a hot orange mid-run, and an angry crimson as you near the cap.
    // `fraction` is 0…1 of the way from ×1.0 to the greed cap.

    static func greedColor(_ fraction: Double) -> Color {
        let f = min(1, max(0, fraction))
        if f < 0.5 {
            return Palette.ember.mix(with: Palette.flame, by: f / 0.5)
        }
        return Palette.flame.mix(with: Palette.inferno, by: (f - 0.5) / 0.5)
    }

    // MARK: - Type
    //
    // Two voices instead of one monospaced drone:
    //   • display + number — Jersey 10, a pixel font that matches the
    //     sprite art. Headings, floor numbers, multipliers, button labels.
    //     Paired with `.gameShadow()` it echoes the title logo's hard shadow.
    //   • label + body — friendly rounded system text for everything you
    //     actually *read* (descriptions, stats), where a pixel font gets tiring.
    //
    // Jersey 10 replaced Pixelify Sans, whose C/O, G/B and 2/5/S looked so
    // alike that 48,620 gold read as 48,680. Test any future font on those
    // letters first.
    //
    // The font ships in Theme/Fonts/ (SIL Open Font License, copy alongside)
    // and is registered under UIAppFonts in Info.plist. It has one weight,
    // already bold, so never add `.weight(.bold)`: iOS would smear it to fake
    // a heavier one. If the file ever fails to load, SwiftUI quietly falls
    // back to the system font — nothing breaks.

    static let pixelFontName = "Jersey10-Regular"
    /// Jersey 10 draws small for its point size, so every size is nudged up.
    /// Matching the old font's letter height exactly takes 1.46, but that also
    /// makes each line of text taller and grows every card. 1.35 is the balance.
    /// One knob instead of editing 200 call sites.
    static let pixelFontScale: CGFloat = 1.35

    enum Fonts {
        static func display(_ size: CGFloat) -> Font {
            .custom(Theme.pixelFontName, size: size * Theme.pixelFontScale)
        }
        static func number(_ size: CGFloat) -> Font {
            // Jersey's 1 is half the width of its other digits, so gold would
            // jitter as it counts up. monospacedDigit() switches on the font's
            // own fixed-width digits.
            .custom(Theme.pixelFontName, size: size * Theme.pixelFontScale).monospacedDigit()
        }
        static func label(_ size: CGFloat) -> Font {
            .system(size: size, weight: .bold, design: .rounded)
        }
        static func body(_ size: CGFloat) -> Font {
            .system(size: size, weight: .medium, design: .rounded)
        }
    }
}

// MARK: - Overlay card width
//
// Pop-up cards (rest site, floor events, game over, horde results…) span the
// screen minus a little padding. On a phone that's about 400pt, a nice card.
// On an iPad it's over 1000pt: one long slab with buttons a foot wide.
//
// overlayCardWidth() caps a card at a phone-like width, so on iPad it stays
// a card centered over the full-screen game. Phones are narrower than the
// cap, so nothing changes there. Put it after .gamePanel(...) and before the
// card's outer .padding(.horizontal, …).
//
// It also shrinks cards on a closed iPhone Duo held sideways. That screen is
// only 466 pt tall and the camp card alone needs over 500. Doing it here means
// every card fits, including ones added later.

extension View {
    func overlayCardWidth() -> some View {
        modifier(OverlayCardFit())
    }
}

private struct OverlayCardFit: ViewModifier {
    @Environment(\.isFoldedSideways) private var foldedSideways

    func body(content: Content) -> some View {
        let scale: CGFloat = foldedSideways ? 0.74 : 1
        // scaleEffect only changes how a view is *drawn*. The layout around it
        // still reserves the full-size space, so ScaledLayout does the same
        // sum for the layout. At a scale of 1 neither changes anything.
        ScaledLayout(scale: scale) {
            content
                .frame(maxWidth: 560)
                .scaleEffect(scale)
        }
    }
}

/// Lays its one child out in a bigger space, then reports the shrunken size.
/// Pair it with `.scaleEffect` of the same scale on the child.
private struct ScaledLayout: Layout {
    let scale: CGFloat

    private func enlarged(_ proposal: ProposedViewSize) -> ProposedViewSize {
        ProposedViewSize(width: proposal.width.map { $0 / scale },
                         height: proposal.height.map { $0 / scale })
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let full = child.sizeThatFits(enlarged(proposal))
        return CGSize(width: full.width * scale, height: full.height * scale)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        // Centered, because scaleEffect shrinks toward the child's center.
        subviews.first?.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center,
                              proposal: ProposedViewSize(width: bounds.width / scale,
                                                         height: bounds.height / scale))
    }
}

// MARK: - Hard "pixel" shadow
//
// A crisp, zero-blur drop shadow straight down — the same trick the title logo
// uses. It makes plain text look stamped onto the screen like game UI rather
// than floating like app UI.

extension View {
    func gameShadow(_ y: CGFloat = 2) -> some View {
        shadow(color: .black.opacity(0.85), radius: 0, x: 0, y: y)
    }
}

// MARK: - Game Panel
//
// The standard container: a bevelled stone slab. A lighter top edge and a
// darker bottom edge fake a raised, carved surface — the classic RPG menu look.
// `tint` colors the border so a panel can glow with meaning (greed, rest, etc).

struct GamePanel: ViewModifier {
    var tint: Color = Theme.Palette.stoneEdge
    var cornerRadius: CGFloat = 14
    var translucent = false

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(
                        LinearGradient(colors: [Theme.Palette.stoneHi, Theme.Palette.stone],
                                       startPoint: .top, endPoint: .bottom)
                    )
                    .opacity(translucent ? 0.82 : 1)
            )
            .overlay(
                // Outer border in the tint color.
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(tint.opacity(0.75), lineWidth: 1.5)
            )
            .overlay(
                // Inner top highlight — the "bevel" that sells the carved look.
                RoundedRectangle(cornerRadius: cornerRadius - 2)
                    .strokeBorder(
                        LinearGradient(colors: [.white.opacity(0.10), .clear],
                                       startPoint: .top, endPoint: .center),
                        lineWidth: 1
                    )
                    .padding(2)
            )
    }
}

extension View {
    func gamePanel(tint: Color = Theme.Palette.stoneEdge,
                   cornerRadius: CGFloat = 14,
                   translucent: Bool = false) -> some View {
        modifier(GamePanel(tint: tint, cornerRadius: cornerRadius, translucent: translucent))
    }
}

// MARK: - Chunky Button
//
// A 3D game button: a colored face sitting on a darker "lip". Pressing it
// slides the face down onto the lip, so the button physically sinks under
// your thumb. This one detail does more to make the game feel like a *game*
// than almost anything else — flat app buttons feel like forms.

struct ChunkyButtonStyle: ButtonStyle {
    var face: Color
    var lip: Color
    var cornerRadius: CGFloat = 16
    var depth: CGFloat = 5

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(LinearGradient(colors: [face, face.mix(with: lip, by: 0.35)],
                                         startPoint: .top, endPoint: .bottom))
                    .overlay(
                        // Glossy top highlight on the face.
                        RoundedRectangle(cornerRadius: cornerRadius)
                            .strokeBorder(
                                LinearGradient(colors: [.white.opacity(0.45), .clear],
                                               startPoint: .top, endPoint: .center),
                                lineWidth: 1.5)
                    )
            )
            // Face slides down onto the lip when pressed.
            .offset(y: pressed ? depth : 0)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(lip)
                    .offset(y: depth)
            )
            .padding(.bottom, depth)
            .animation(.spring(response: 0.15, dampingFraction: 0.6), value: pressed)
    }
}

// MARK: - Game Bar
//
// A framed meter for HP, greed, cooldowns. Two layers of juice:
//   1. A glossy stripe across the top third, so it reads as a solid tube.
//   2. A "ghost" trail: when the value drops, a pale chunk lingers for a beat
//      and then drains away. That lag is what makes a hit *feel* heavy — the
//      same trick fighting games use.

struct GameBar: View {
    let fraction: Double
    let color: Color
    var height: CGFloat = 10
    var showsGhost = true

    // The ghost lags behind `fraction`, catching up after a short delay.
    @State private var ghost: Double = 1

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack(alignment: .leading) {
                // Empty track.
                Capsule().fill(Color.black.opacity(0.55))

                // Ghost trail — only visible while it's ahead of the real value.
                if showsGhost {
                    Capsule()
                        .fill(Color.white.opacity(0.75))
                        .frame(width: max(0, w * min(1, ghost)))
                }

                // The real fill.
                Capsule()
                    .fill(LinearGradient(colors: [color.mix(with: .white, by: 0.25), color],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(width: max(0, w * min(1, max(0, fraction))))
                    .overlay(alignment: .top) {
                        // Gloss stripe.
                        Capsule()
                            .fill(Color.white.opacity(0.35))
                            .frame(height: max(1, height * 0.22))
                            .padding(.horizontal, 3)
                            .padding(.top, 1.5)
                    }
                    .animation(.easeOut(duration: 0.12), value: fraction)
            }
            .overlay(Capsule().strokeBorder(Color.black.opacity(0.9), lineWidth: 1.5))
        }
        .frame(height: height)
        // Every bar sits next to the number it draws, and that's what VoiceOver reads.
        .accessibilityHidden(true)
        .onAppear { ghost = fraction }
        .onChange(of: fraction) { old, new in
            if new >= old {
                // Healing or a fresh enemy: no trail, snap straight up.
                ghost = new
            } else {
                // Damage: hold the ghost for a beat, then drain it.
                withAnimation(.easeIn(duration: 0.35).delay(0.25)) { ghost = new }
            }
        }
    }
}
