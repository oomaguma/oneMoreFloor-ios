// TitleScreenView.swift
// The title screen: a Knight on a cliff with the clouds racing past, the
// floating logo, and one button (Continue, or New Hero when there's no save).
// How it opens, in time with the music, is in TitlePrologue.swift.

import SwiftUI

// MARK: - Title Screen

extension Notification.Name {
    /// The player pressed CONTINUE or NEW HERO.
    static let titleDone = Notification.Name("com.oneMoreFloor.titleDone")
}

struct TitleScreenView: View {
    let hasSave: Bool
    let onContinue: () -> Void
    let onNewHero: () -> Void

    @State private var bob = false
    /// Runs the prologue and keeps the pictures with the music.
    @State private var show = TitleShow()
    /// True while a finger is on the screen, even if the system takes the touch away.
    @GestureState private var isTouched = false
    /// Settings > Accessibility > Motion > Reduce Motion: the scenery holds still.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // The prologue starts with nothing but the dark.
                Color.black
                // Pixel-art backdrop (crisp, no smoothing) filling the screen.
                TitleBackdrop(size: geo.size, still: reduceMotion, show: show)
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
                        .background {
                            LogoFire(still: reduceMotion)
                                .opacity(show.hasSlammed ? 1 : 0)
                                .animation(.easeOut(duration: 0.25), value: show.hasSlammed)
                        }
                        // Falls toward the screen and lands on the first beat.
                        .scaleEffect(logoIsUp || reduceMotion ? 1 : 2.6)
                        .opacity(logoIsUp ? 1 : 0)
                        .animation(reduceMotion ? .easeOut(duration: 0.8)
                                                : .easeIn(duration: Prologue.slam - Prologue.logoFalls),
                                   value: logoIsUp)
                        .offset(y: bob ? -6 : 6)   // gentle float
                        .padding(.top, max(48, geo.size.height * 0.075))

                    Spacer()

                    // One button, never two. With a saved run it's CONTINUE. NEW HERO
                    // shows only when there's no save, because it starts everything
                    // over, and nobody should be able to do that with a stray tap.
                    Group {
                        if hasSave {
                            titleButton("CONTINUE", action: onContinue)
                        } else {
                            titleButton("NEW HERO", action: onNewHero)
                        }
                    }
                    // Phone-width buttons even in the wider iPad column, so
                    // the 22pt label doesn't look lost in a long gold bar.
                    .frame(maxWidth: 420)
                    .padding(.horizontal, 32)
                    // Low enough to leave the scenery in view, but clear of the
                    // swipe bar at the very bottom of the screen.
                    .padding(.bottom, max(44, geo.size.height * 0.06))
                    // Not quite 0, so the button is already drawn when its cue
                    // comes. From 0 it showed up over half a second late.
                    .opacity(show.showsButton ? 1 : 0.001)
                    .animation(.easeOut(duration: 0.35), value: show.showsButton)
                    .allowsHitTesting(show.showsButton)
                    .accessibilityHidden(!show.showsButton)
                }

                PrologueText(show: show, size: geo.size)
                if !reduceMotion { TitleFlash(show: show) }
            }
            // The landing shakes the whole screen, once.
            .keyframeAnimator(initialValue: 0.0, trigger: show.hasSlammed) { view, shake in
                view.offset(y: shake)
            } keyframes: { _ in
                let jolt = reduceMotion ? 0 : geo.size.height * 0.012
                KeyframeTrack {
                    MoveKeyframe(-jolt)
                    LinearKeyframe(jolt * 0.8, duration: 0.035)
                    LinearKeyframe(-jolt * 0.6, duration: 0.035)
                    LinearKeyframe(jolt * 0.4, duration: 0.035)
                    LinearKeyframe(-jolt * 0.2, duration: 0.035)
                    LinearKeyframe(0, duration: 0.05)
                }
            }
            .id(show.showing)          // a fresh scene each time the prologue plays
            .background(Color.black)   // what the shake uncovers at the edges
            // Lights out before the prologue plays again. It opens in the dark too,
            // so this can simply vanish once the scene behind it has changed.
            .overlay {
                Color.black
                    .opacity(show.isDimming ? 1 : 0)
                    .animation(show.isDimming ? .easeIn(duration: Prologue.dimming) : nil, value: show.isDimming)
                    .allowsHitTesting(false)
            }
            // Alongside the button, not instead of it: this only notices touches.
            .simultaneousGesture(DragGesture(minimumDistance: 0).updating($isTouched) { _, touched, _ in
                touched = true
            })
            .onChange(of: isTouched) { _, down in show.touch(isDown: down) }
            .onAppear { show.begin() }
            // The float starts once the logo has landed. Up takes four bars of
            // the music, and so does down.
            .onChange(of: show.hasSlammed, initial: true) { _, slammed in
                guard !reduceMotion else { return }
                guard slammed else { bob = false; return }   // the prologue plays again
                withAnimation(.easeInOut(duration: 4).repeatForever(autoreverses: true)) {
                    bob = true
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
                show.leaveApp()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
                show.returnToApp()
            }
        }
        .preferredColorScheme(.dark)
    .ignoresSafeArea()
    }

    private var logoIsUp: Bool { show.clock >= Prologue.logoFalls }

    /// The chunky, gold 3D "go" button.
    private func titleButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.impact(.medium)
            show.finish()   // the music fades as the screen does
            action()
            // The ad consent and tracking prompts wait for this (GameViewController).
            NotificationCenter.default.post(name: .titleDone, object: nil)
        } label: {
            Text(label)
                .font(Theme.Fonts.display(22))
                .tracking(1.5)
                .foregroundStyle(Color.black.opacity(0.8))
                .shadow(color: .white.opacity(0.35), radius: 0, y: 1)
        }
        .buttonStyle(ChunkyButtonStyle(face: Theme.Palette.gold, lip: Theme.Palette.goldDeep,
                                       cornerRadius: 16, depth: 6))
        .frame(height: 64)
        // Paint the whole button into one flat picture before it reaches the
        // screen. On a real iPhone Duo, the straight part of an old stone button's black
        // bottom edge showed up as a solid white bar. Screenshots drew it
        // black, as it should be, so our colors were right and the likely
        // culprit is how iOS puts the button's separate layers on the display.
        // One picture leaves it no separate edge to get wrong.
        // This has to come before the glow, which spills outside the button
        // and would be cut off at the picture's edges.
        .drawingGroup()
        .shadow(color: Theme.Palette.flame.opacity(0.45), radius: 18)
    }
}

// MARK: - Title Backdrop
//
// A Knight stands on a cliff. The land around him never moves; the sky does.
//
// It borrows a trick from the first Sonic games: the clouds are sliced into bands,
// twelve of them, stacked from the top of the screen down to the horizon. The top
// band is overhead, so its clouds are big and race by at 120 art pixels a second.
// Each band below is farther away, so its clouds are smaller and slower, down to 8.
// Your eye reads that difference as a huge sky.
//
// Every picture is 360 art pixels tall and always fills the screen's height, so
// a phone sees the middle and an iPad or an unfolded iPhone Duo sees more to
// each side. The clouds repeat every 600 pixels and the widest screen shows
// about 512, so nobody ever sees the same cloud twice at once.
//
// The art is painted by Tools/backdrops/title_scene.py.

struct TitleBackdrop: View {
    let size: CGSize
    /// Reduce Motion: the scenery stops and the cape hangs in one frame.
    let still: Bool
    /// Says how much of the scene has come out of the dark yet.
    let show: TitleShow

    /// The logo's width as a share of the screen's height: 149 of 360 art pixels.
    static let logoWidth: CGFloat = 149.0 / 360
    /// One full picture, in art pixels.
    private static let artSize = CGSize(width: 600, height: 360)

    /// Back to front: a picture and its speed in art pixels per second.
    /// Speed 0 means it never moves: the moon and all of the land. The mist in the
    /// valley drifts slowly between the towers and the trees.
    private static let behindKnight: [(name: String, speed: Double)] =
        [("sky", 0), ("stars", 1), ("moon", 0)]
        + cloudBands
        + [("far_peaks", 0), ("peaks", 0), ("far_clouds", 3), ("towers", 0),
           ("mid_clouds", 5), ("hills", 0), ("pines", 0), ("low_clouds", 8),
           ("near_pines", 0), ("cliff", 0)]

    /// The twelve bands of cloud, top to bottom. Each is about three quarters the
    /// speed of the one above it: 120, 94, 73, 57, and so on down to 8.
    private static let cloudBands: [(name: String, speed: Double)] = (0..<12).map { band in
        (String(format: "band%02d", band), 120 * pow(8.0 / 120, Double(band) / 11))
    }

    var body: some View {
        // Points per art pixel.
        let scale = size.height / Self.artSize.height

        ZStack {
            ForEach(Self.behindKnight, id: \.name) { layer in
                picture(layer.name, speed: layer.speed, scale: scale)
                    .modifier(Arrival(name: layer.name, show: show))
            }
            TitleNight(show: show, still: still, height: size.height)
            knight(scale: scale)
                .modifier(Arrival(name: "knight", show: show))
            // A few leaves on the breeze, the only thing that passes in front of the Knight.
            picture("wind", speed: 46, scale: scale)
                .modifier(Arrival(name: "wind", show: show))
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
    private static let knightSize   = CGSize(width: 42 * 4, height: 34 * 4)
    /// Where the middle of the Knight's picture sits, in art pixels from the
    /// middle of the scene. This plants the boots on the cliff's edge.
    private static let knightOffset = CGSize(width: -10, height: -29)

    /// The loop is 48 frames: four breaths while the cape flaps and light runs
    /// up the sword.
    private func knight(scale: CGFloat) -> some View {
        SpriteSheet(image: "title_knight", columns: 8, rows: 6,
                    frameSize: CGSize(width: Self.knightSize.width * scale,
                                      height: Self.knightSize.height * scale),
                    secondsPerFrame: 0.09, still: still || !show.hasSlammed)
            // Until the logo lands he's only a dark shape against the moon. This
            // tints whatever picture is used, so new Knight art needs no second copy.
            .colorMultiply(show.hasSlammed ? .white : Color(white: 0.07))
            .offset(x: Self.knightOffset.width * scale, y: Self.knightOffset.height * scale)
    }
}

/// Fades one piece of the scenery in on its cue in the prologue. The clouds have
/// no cue of their own: they arrive all at once with the logo.
private struct Arrival: ViewModifier {
    let name: String
    let show: TitleShow

    func body(content: Content) -> some View {
        let cue = Prologue.arrivals[name]
        let isHere = show.clock >= (cue ?? Prologue.slam)
        // The sky and moon rise slowly. The land steps in, one piece to a bar.
        let fade = (cue ?? 0) < 5 ? 1.5 : 0.4
        content
            .opacity(isHere ? 1 : 0)
            .animation(cue == nil || show.isShort ? nil : .easeInOut(duration: fade), value: isHere)
    }
}

/// The fire that burns behind the logo.
///
/// The flames are drawn to fit the lettering, so the picture has to line up with
/// it exactly. Each frame is 184×132 art pixels, and the 149-pixel-wide logo sits
/// 17 in from the left and 36 down, which leaves room for flames above, beside
/// and curling underneath.
private struct LogoFire: View {
    let still: Bool

    var body: some View {
        GeometryReader { logo in
            // Points per art pixel, worked out from the logo's size on screen.
            let scale = logo.size.width / 149
            SpriteSheet(image: "title_fire", columns: 8, rows: 4,
                        frameSize: CGSize(width: 184 * scale, height: 132 * scale),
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
