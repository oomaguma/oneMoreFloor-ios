// TitleScreenView.swift
// The title screen: a Knight on a cliff with the world racing past, the
// floating logo, and the Continue / New Hero buttons.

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

    @State private var bob = false
    /// Settings > Accessibility > Motion > Reduce Motion: the scenery holds still.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Pixel-art backdrop (crisp, no smoothing) filling the screen.
                TitleBackdrop(size: geo.size, still: reduceMotion)
                    .clipped()

                // Darken the bottom so the buttons stay legible.
                LinearGradient(colors: [.clear, .black.opacity(0.45)],
                               startPoint: .center, endPoint: .bottom)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    Image("title_logo")
                        .resizable()
                        .interpolation(.none)
                        .scaledToFit()
                        // Sized from the screen's height, like the scenery, so one
                        // logo pixel is exactly one scenery pixel on every device.
                        // The width cap is for a very narrow window on iPad.
                        .frame(maxWidth: min(geo.size.width * 0.92,
                                             geo.size.height * TitleBackdrop.logoWidth))
                        // Before the float below, so the fire moves with the logo.
                        .background { LogoFire(still: reduceMotion) }
                        .offset(y: bob ? -6 : 6)   // gentle float
                        .padding(.top, max(48, geo.size.height * 0.075))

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
                withAnimation(.easeInOut(duration: 3.4).repeatForever(autoreverses: true)) {
                    bob = true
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
// A Knight stands on a cliff while twelve layers of scenery race past.
//
// The trick is the same one the levels use: each layer is a see-through picture,
// and near ones slide faster than far ones. The stars crawl at 3 art pixels a
// second and the wind in front of the Knight tears by at 520, and that difference
// is what your eye reads as depth.
//
// Every picture is 360 art pixels tall and always fills the screen's height, so
// a phone sees the middle and an iPad or an unfolded iPhone Duo sees more to
// each side. The scenery repeats every 600 pixels and the widest screen shows
// about 512, so nobody ever sees the same tower twice at once.
//
// The art is painted by Tools/backdrops/title.py.

struct TitleBackdrop: View {
    let size: CGSize
    /// Reduce Motion: the scenery stops and the cape hangs in one frame.
    let still: Bool

    /// The logo's width as a share of the screen's height: 149 of 360 art pixels.
    static let logoWidth: CGFloat = 149.0 / 360
    /// One full picture, in art pixels.
    private static let artSize = CGSize(width: 600, height: 360)

    /// Back to front: a picture and its speed in art pixels per second.
    /// Speed 0 means it never moves (the sky and the moon).
    private static let behindKnight: [(name: String, speed: Double)] = [
        ("sky", 0), ("stars", 3), ("moon", 0), ("streaks", 9),
        ("far_peaks", 14), ("peaks", 24), ("far_clouds", 38), ("towers", 56),
        ("mid_clouds", 80), ("hills", 112), ("pines", 150), ("low_clouds", 205),
        ("near_pines", 290), ("cliff", 0),
    ]

    var body: some View {
        // Points per art pixel.
        let scale = size.height / Self.artSize.height

        ZStack {
            ForEach(Self.behindKnight, id: \.name) { layer in
                picture(layer.name, speed: layer.speed, scale: scale)
            }
            knight(scale: scale)
            // Wind and leaves, the only thing that passes in front of the Knight.
            picture("wind", speed: 520, scale: scale)
        }
        .frame(width: size.width, height: size.height)
        // Folding or unfolding an iPhone Duo changes the scale. The scrolling
        // animations were set up for the old one, so start them over.
        .id(size.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)   // pure decoration
    }

    @ViewBuilder
    private func picture(_ name: String, speed: Double, scale: CGFloat) -> some View {
        if speed > 0 {
            ScrollingLayer(image: "title_\(name)", loopWidth: Self.artSize.width * scale,
                           height: size.height, seconds: Self.artSize.width / speed, still: still)
        } else {
            Image("title_\(name)")
                .resizable()
                .interpolation(.none)
                .frame(width: Self.artSize.width * scale, height: size.height)
        }
    }

    // MARK: The Knight

    /// One frame, in art pixels. Each sprite pixel covers 4×4 of them, which keeps
    /// the Knight as chunky as the heroes in battle.
    private static let knightSize   = CGSize(width: 42 * 4, height: 27 * 4)
    /// Where the middle of the Knight's picture sits, in art pixels from the
    /// middle of the scene. This plants the boots on the cliff's edge.
    private static let knightOffset = CGSize(width: -10, height: -23)

    /// The loop is 48 frames: four breaths while the cape flaps and light runs
    /// up the sword.
    private func knight(scale: CGFloat) -> some View {
        SpriteSheet(image: "title_knight", columns: 8, rows: 6,
                    frameSize: CGSize(width: Self.knightSize.width * scale,
                                      height: Self.knightSize.height * scale),
                    secondsPerFrame: 0.09, still: still)
            .offset(x: Self.knightOffset.width * scale, y: Self.knightOffset.height * scale)
    }
}

/// The fire that burns behind the logo.
///
/// The flames are drawn to fit the lettering, so the picture has to line up with
/// it exactly. Each frame is 184×116 art pixels, and the 149-pixel-wide logo sits
/// 17 in from the left and 36 down, which leaves room for flames above and beside.
private struct LogoFire: View {
    let still: Bool

    var body: some View {
        GeometryReader { logo in
            // Points per art pixel, worked out from the logo's size on screen.
            let scale = logo.size.width / 149
            SpriteSheet(image: "title_fire", columns: 8, rows: 4,
                        frameSize: CGSize(width: 184 * scale, height: 116 * scale),
                        secondsPerFrame: 0.07, still: still)
                .offset(x: -17 * scale, y: -36 * scale)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)   // pure decoration
    }
}

/// Plays a looping animation from one picture that holds every frame in a grid,
/// read left to right, then top to bottom. It works by sliding the whole sheet
/// behind a window one frame in size.
private struct SpriteSheet: View {
    let image: String
    let columns: Int
    let rows: Int
    /// One frame's size on screen, in points.
    let frameSize: CGSize
    let secondsPerFrame: Double
    /// Reduce Motion: hold the first frame.
    let still: Bool

    var body: some View {
        TimelineView(.periodic(from: .now, by: secondsPerFrame)) { time in
            let tick  = Int(time.date.timeIntervalSinceReferenceDate / secondsPerFrame)
            let frame = still ? 0 : tick % (columns * rows)

            Image(image)
                .resizable()
                .interpolation(.none)
                .frame(width: frameSize.width * CGFloat(columns),
                       height: frameSize.height * CGFloat(rows))
                .offset(x: -frameSize.width * CGFloat(frame % columns),
                        y: -frameSize.height * CGFloat(frame / columns))
                .frame(width: frameSize.width, height: frameSize.height, alignment: .topLeading)
                .clipped()
                // Frames must swap at once, never slide or blend.
                .transaction { $0.animation = nil }
        }
    }
}

/// One layer of scenery sliding left forever.
///
/// The picture holds the same scenery twice, side by side. It slides left by
/// exactly one copy and jumps back to the start. The two copies are identical,
/// so the jump can't be seen. (One double-width picture, rather than two images
/// next to each other, means there's no join that could show as a thin line.)
///
/// It's a plain repeating animation, so iOS moves the picture on its own and
/// none of our code runs for each frame.
private struct ScrollingLayer: View {
    let image: String
    /// Width of one copy, in points.
    let loopWidth: CGFloat
    let height: CGFloat
    /// How long one copy takes to go past.
    let seconds: Double
    let still: Bool

    @State private var slid = false

    var body: some View {
        Image(image)
            .resizable()
            .interpolation(.none)
            .frame(width: loopWidth * 2, height: height)
            // Centered, the double picture's join is mid-screen. Half a copy to
            // the right puts the first copy there, the same spot the still layers use.
            .offset(x: loopWidth / 2 - (slid ? loopWidth : 0))
            .onAppear {
                guard !still else { return }
                withAnimation(.linear(duration: seconds).repeatForever(autoreverses: false)) {
                    slid = true
                }
            }
    }
}

// MARK: - Embers

/// Ambient embers drifting up behind a battle overlay. Purely decorative: it
/// never intercepts touches, so buttons underneath stay tappable.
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
