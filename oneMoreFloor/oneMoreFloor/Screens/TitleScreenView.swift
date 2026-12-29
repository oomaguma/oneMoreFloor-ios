// TitleScreenView.swift
// The title screen: pixel-art backdrop, floating logo, rising embers,
// and the Continue / New Hero buttons.

import SwiftUI

// MARK: - Title Screen

struct TitleScreenView: View {
    let hasSave: Bool
    /// A brand-new player: no save, never started the tutorial. They get one
    /// big PLAY button (straight into a fight as the Soldier) instead of a
    /// trip through an 8-hero picker before they've struck a single enemy.
    /// Choosing a hero is still one tap away, just not in the way.
    var isFirstLaunch = false
    var onPlay: () -> Void = {}
    let onContinue: () -> Void
    let onNewHero: () -> Void

    @State private var pulse  = false
    @State private var bob    = false
    @State private var bgZoom = false

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Pixel-art backdrop (crisp, no smoothing) filling the screen.
                TitleBackdrop(size: geo.size)
                    .scaleEffect(bgZoom ? 1.06 : 1.0)   // slow Ken Burns drift
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()

                // Darken the bottom so the buttons stay legible.
                LinearGradient(colors: [.clear, .black.opacity(0.6)],
                               startPoint: .center, endPoint: .bottom)
                    .ignoresSafeArea()

                // Ambient embers rising over the backdrop (purely decorative).
                EmberFieldView(size: geo.size)

                VStack(spacing: 0) {
                    Image("title_logo")
                        .resizable()
                        .interpolation(.none)
                        .scaledToFit()
                        // Sized to the painting, not the screen: on iPad the
                        // screen is much wider than the art, and a logo sized
                        // to the screen grew tall enough to cover the hero.
                        .frame(maxWidth: min(geo.size.width, geo.size.height * TitleBackdrop.artAspect) * 0.82)
                        .offset(y: bob ? -6 : 6)   // gentle float
                        .shadow(color: .black.opacity(0.55), radius: 0, x: 0, y: 3)
                        .padding(.top, max(48, geo.size.height * 0.09))
                        .background(
                            // Warm glow that gently breathes behind the logo/hero.
                            Circle()
                                .fill(Color(red: 1.0, green: 0.55, blue: 0.2))
                                .frame(width: 220, height: 220)
                                .blur(radius: 80)
                                .opacity(pulse ? 0.28 : 0.15)
                                .offset(y: geo.size.height * 0.10)
                        )

                    Spacer()

                    VStack(spacing: 14) {
                        if isFirstLaunch {
                            titleButton("PLAY", primary: true, action: onPlay)
                            // Quiet text link, not a second big button: the
                            // choice exists without competing with PLAY.
                            Button {
                                Haptics.impact(.light)
                                onNewHero()
                            } label: {
                                Text("or choose your hero")
                                    .font(Theme.Fonts.label(15))
                                    .foregroundStyle(Theme.Palette.parchment.opacity(0.8))
                                    .underline()
                                    .gameShadow()
                                    .frame(height: 36)
                            }
                        } else {
                            if hasSave {
                                titleButton("CONTINUE", primary: true, action: onContinue)
                            }
                            // With no save, New Hero is the only path in, so it gets the gold treatment.
                            titleButton("NEW HERO", primary: !hasSave, action: onNewHero)
                        }
                    }
                    // Phone-width buttons even in the wider iPad column, so
                    // the 22pt label doesn't look lost in a long gold bar.
                    .frame(maxWidth: 420)
                    .padding(.horizontal, 32)
                    .padding(.bottom, max(80, geo.size.height * 0.18))
                }
            }
            .onAppear {
                withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                    pulse = true
                }
                withAnimation(.easeInOut(duration: 3.4).repeatForever(autoreverses: true)) {
                    bob = true
                }
                withAnimation(.easeInOut(duration: 14).repeatForever(autoreverses: true)) {
                    bgZoom = true
                }
            }
        }
        .preferredColorScheme(.dark)
    .ignoresSafeArea()
    }

    /// A chunky 3D button. `primary` is the gold "go" button; the other is stone.
    private func titleButton(_ label: String, primary: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.impact(.medium)
            action()
        } label: {
            Text(label)
                .font(Theme.Fonts.display(22))
                .tracking(1.5)
                .foregroundStyle(primary ? Color.black.opacity(0.8) : Theme.Palette.parchment)
                .shadow(color: primary ? .white.opacity(0.35) : .black.opacity(0.85), radius: 0, y: primary ? 1 : 2)
        }
        .buttonStyle(ChunkyButtonStyle(face: primary ? Theme.Palette.gold : Theme.Palette.stoneHi,
                                       lip: primary ? Theme.Palette.goldDeep : .black,
                                       cornerRadius: 16, depth: 6))
        .frame(height: 64)
        // Paint the whole button into one flat picture before it reaches the
        // screen. On a real iPhone Duo, the straight part of NEW HERO's black
        // bottom edge showed up as a solid white bar. Screenshots drew it
        // black, as it should be, so our colors were right and the likely
        // culprit is how iOS puts the button's separate layers on the display.
        // One picture leaves it no separate edge to get wrong.
        // This has to come before the glow, which spills outside the button
        // and would be cut off at the picture's edges.
        .drawingGroup()
        .shadow(color: primary ? Theme.Palette.flame.opacity(0.45) : .clear, radius: 18)
    }
}

// MARK: - Title Backdrop
//
// The title painting (title_bg) is 360×720, a tall 1:2 portrait made for a
// phone. On a phone, "fill the screen" barely crops it.
//
// An iPad is much wider (3:4). Filling it zoomed the painting about 2.9×,
// cropped off the arch and the glowing doorway, and pushed the hero up under
// the logo. So on wide screens it's built differently:
//
//   [ wall tiles ][      the whole painting, full height      ][ wall tiles ]
//
// The painting is fitted to the screen height, untouched, and its brick
// walls carry on to both edges with strips cut from the painting's own walls
// (title_wall_left / title_wall_right, 72px wide = exactly three bricks, so
// tiles meet each other and the painting's edges with no visible seam).

struct TitleBackdrop: View {
    let size: CGSize

    /// Width ÷ height of the painting (360 / 720).
    static let artAspect: CGFloat = 0.5
    /// The painting's height and a wall tile's width, in art pixels.
    private static let artPixelsHigh: CGFloat = 720
    private static let tilePixelsWide: CGFloat = 72

    var body: some View {
        if size.width / size.height <= Self.artAspect {
            // A phone: fill the screen, cropping a sliver at most.
            Image("title_bg")
                .resizable()
                .interpolation(.none)
                .scaledToFill()
                .frame(width: size.width, height: size.height)
        } else {
            // Wider than the painting (iPad): painting in the middle at full
            // height, walls tiled out to the edges.
            // Widths are rounded to whole points: an edge that lands between
            // pixels gets blended, which showed up as faint vertical lines
            // wherever two tiles (or a tile and the painting) met.
            let artWidth  = (size.height * Self.artAspect).rounded()
            let sideWidth = (size.width - artWidth) / 2
            let tileWidth = (size.height / Self.artPixelsHigh * Self.tilePixelsWide).rounded()
            let tileCount = Int((sideWidth / tileWidth).rounded(.up)) + 1
            // One art pixel, in points. The painting's outermost pixel
            // columns are a shade darker (a frame line), which showed as
            // thin vertical stripes once walls were placed beside it. The
            // walls overlap the painting by this much to cover them; the
            // tiles were cut one pixel in (columns 1–72 and 287–358) so the
            // brick pattern still lines up exactly.
            let artPixel = size.height / Self.artPixelsHigh

            ZStack {
                Image("title_bg")
                    .resizable()
                    .interpolation(.none)
                    .frame(width: artWidth, height: size.height)

                HStack(spacing: 0) {
                    // Each side is a row of tiles, pinned to the painting's
                    // edge (trailing on the left, leading on the right) and
                    // clipped where it runs off the screen.
                    wall("title_wall_left", count: tileCount, tileWidth: tileWidth)
                        .frame(width: sideWidth + artPixel, alignment: .trailing)
                        .clipped()
                    Spacer(minLength: 0)
                    wall("title_wall_right", count: tileCount, tileWidth: tileWidth)
                        .frame(width: sideWidth + artPixel, alignment: .leading)
                        .clipped()
                }
            }
            .frame(width: size.width, height: size.height)
            // Shade the outer walls a little, so the eye stays on the doorway
            // and the repeating bricks don't draw attention.
            .overlay(
                LinearGradient(stops: [
                    .init(color: .black.opacity(0.55), location: 0),
                    .init(color: .clear, location: 0.3),
                    .init(color: .clear, location: 0.7),
                    .init(color: .black.opacity(0.55), location: 1),
                ], startPoint: .leading, endPoint: .trailing)
            )
        }
    }

    /// `count` copies of a wall tile side by side, each scaled to match the
    /// painting's on-screen pixel size.
    private func wall(_ name: String, count: Int, tileWidth: CGFloat) -> some View {
        HStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { _ in
                Image(name)
                    .resizable()
                    .interpolation(.none)
                    .frame(width: tileWidth, height: size.height)
            }
        }
    }
}

// MARK: - Title Embers

/// Ambient embers drifting up the title screen. Purely decorative — it never
/// intercepts touches, so the menu buttons underneath stay tappable.
struct EmberFieldView: View {
    let size: CGSize

    var body: some View {
        ZStack {
            ForEach(0..<16, id: \.self) { i in
                EmberView(fieldSize: size, seed: i)
            }
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
    }
}

struct EmberView: View {
    let fieldSize: CGSize
    let seed: Int
    @State private var rise = false

    // Seed-derived parameters so the embers look organic instead of synced.
    private var startX: CGFloat  { fieldSize.width * CGFloat(seed * 53 % 100) / 100 }
    private var drift: CGFloat   { CGFloat(seed * 37 % 60) - 30 }   // sideways sway
    private var dotSize: CGFloat { CGFloat(2 + seed * 17 % 4) }      // 2…5 px
    private var duration: Double { 6 + Double(seed * 13 % 6) }       // 6…11 s rise
    private var delay: Double    { Double(seed * 29 % 70) / 10.0 }   // staggered start

    var body: some View {
        Circle()
            .fill(Color(red: 1.0, green: 0.64, blue: 0.28))
            .frame(width: dotSize, height: dotSize)
            .blur(radius: 1)
            .opacity(rise ? 0.0 : 0.75)
            .position(x: startX + (rise ? drift : 0),
                      y: rise ? -10 : fieldSize.height + 10)
            .onAppear {
                withAnimation(.easeIn(duration: duration).repeatForever(autoreverses: false).delay(delay)) {
                    rise = true
                }
            }
    }
}
