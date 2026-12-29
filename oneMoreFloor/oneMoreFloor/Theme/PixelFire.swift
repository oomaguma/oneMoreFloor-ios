// PixelFire.swift
// A wall of blazing pixel fire, for putting behind things.
//
// It's the same fire that burns behind the title logo: same colors, same wind,
// same speed. The logo's is drawn around its lettering and saved as a picture
// (its generator is
// Tools/backdrops/title_fire.py). This one rises from the bottom of whatever
// space it's given, so it's worked out here instead, to fit any screen.
//
// How it works: imagine a slowly rising sheet of blurry blotches. Where a
// blotch is bright, the flames reach high; where it's dark, there's a gap. Every
// little square then asks "how far below the tip am I?" and that's its heat,
// which decides its color. The sheet repeats, so after 32 frames it's back where it began.
// That means the frames are worked out once and simply played over and over,
// which costs next to nothing.
//
// Usage: PixelFire().ignoresSafeArea() behind whatever should be on fire.
// With Reduce Motion on, it's a still picture of the same fire.

import SwiftUI

// MARK: - The knobs

/// Everything worth changing by eye. Keep it in step with the title logo's fire.
nonisolated enum FireLook {
    /// From the tips of the flames inward. Heats in between get a blend.
    static let colors: [UInt32] = [0x3c0c3c, 0x7c1438, 0xc82430, 0xf45020, 0xff8c24, 0xffc848, 0xfff4b0]
    static let frameCount = 32
    static let secondsPerFrame = 0.07
    /// How far the flames lean left, in squares per square of height. It's the
    /// wind that blows the cape on the title screen.
    static let wind = 0.22
    /// How much bigger the tongues are than the logo's. A whole screen of
    /// logo-sized flames looks like grass.
    static let tongueSize = 2.4
}

// MARK: - View

struct PixelFire: View {
    /// How far up the tallest flames get, as a share of the view's height.
    var reach: Double = 1

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var frames: [CGImage] = []
    @State private var start = Date.now

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(minimumInterval: FireLook.secondsPerFrame,
                                    paused: reduceMotion || frames.count < 2)) { timeline in
                if !frames.isEmpty {
                    let tick = Int(timeline.date.timeIntervalSince(start) / FireLook.secondsPerFrame)
                    Image(decorative: frames[max(0, tick) % frames.count], scale: 1)
                        .interpolation(.none)   // keep the pixels square and hard
                        .resizable()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .transition(.opacity)
                }
            }
            // Runs again if the size changes (unfolding a Duo) or Reduce Motion
            // is switched.
            .task(id: Setup(size: geo.size, isStill: reduceMotion)) {
                await light(for: geo.size)
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private struct Setup: Equatable {
        let size: CGSize
        let isStill: Bool
    }

    /// Works out the frames away from the main thread, so the screen it's
    /// behind never stutters, then fades the fire in.
    private func light(for size: CGSize) async {
        guard size.width > 0, size.height > 0 else { return }
        // 2 points a square on a phone, as fine as the title screen's art. An
        // iPad gets bigger squares instead of a lot more of them.
        let square = max(2, size.width / 260)
        let fire = FireField(width: Int((size.width / square).rounded(.up)),
                             height: Int((size.height / square).rounded(.up)),
                             reach: reach)
        // One frame first, so there's fire right away. With Reduce Motion on,
        // that's all there is.
        let first = await Task.detached(priority: .userInitiated) { fire.image(frame: 0) }.value
        guard let first, !Task.isCancelled else { return }
        withAnimation(.easeOut(duration: 0.5)) { frames = [first] }
        guard !reduceMotion else { return }

        // The rest one after another, in a single background task. Spreading them
        // over every core kept all of Swift's background workers busy, and then
        // even a short Task.sleep elsewhere couldn't wake up on time: in a debug
        // build the ending's story stood still for over ten seconds.
        let rest = await Task.detached(priority: .utility) {
            (1..<FireLook.frameCount).compactMap { fire.image(frame: $0) }
        }.value
        guard !Task.isCancelled else { return }
        start = .now   // frame 0 is on screen, so begin the loop there
        frames = [first] + rest
    }
}

// MARK: - The fire itself

/// Plain numbers and no views, so it can run off the main thread and be tested.
nonisolated struct FireField: Sendable {
    let width: Int
    let height: Int
    private let reach: Double
    /// Three sheets of random dots. Blurring between the dots makes the blotches.
    private let sheets: [[Double]]
    private static let sheetSize = 64

    init(width: Int, height: Int, reach: Double, seed: UInt64 = 3) {
        self.width  = max(1, width)
        self.height = max(1, height)
        self.reach  = max(0.05, reach)
        // xorshift: a tiny random number generator that takes a seed (Swift's own
        // doesn't), so the fire is the same fire every time.
        var random = max(1, seed)
        func next() -> Double {
            random ^= random << 13
            random ^= random >> 7
            random ^= random << 17
            return Double(random % 10_000) / 10_000
        }
        sheets = (0..<3).map { _ in (0..<(Self.sheetSize * Self.sheetSize)).map { _ in next() } }
    }

    /// One frame: the heat of every square, from 0 (no fire) to 1 (the white
    /// hot heart), row by row from the top.
    func heat(frame: Int) -> [Double] {
        let time = Double(frame % FireLook.frameCount) / Double(FireLook.frameCount)
        let size = FireLook.tongueSize
        var result = [Double](repeating: 0, count: width * height)

        for row in 0..<height {
            let up = Double(height - 1 - row)          // squares above the bottom
            let y  = Double(row) / size
            for column in 0..<width {
                let leaning = Double(column) + up * FireLook.wind
                let x = leaning / size
                // A slow wobble, so the tongues snake instead of standing straight.
                let wobble = (blotch(x / 18, y / 18 + time * 4, sheet: 2, repeatsEvery: 4) - 0.5) * 10
                // Big blotches for the tongues, small quick ones for flicker.
                let strength = 0.62 * blotch((x + wobble) / 10.4, y / 18 + time * 8, sheet: 0, repeatsEvery: 8)
                             + 0.38 * blotch((x - wobble) / 5.4, y / 10 + time * 16, sheet: 1, repeatsEvery: 16)
                let tall = Double(height) * reach * (0.09 + 1.55 * pow(max(0, strength - 0.16), 1.35))
                let depth = 1 - up / tall              // 1 at the bottom, 0 at the tip
                guard depth > 0 else { continue }
                // A little fast grain on top, so big flames aren't smooth as wax.
                let grain = (blotch(leaning / 4, Double(row) / 5 + time * 24, sheet: 2, repeatsEvery: 24) - 0.5) * 0.16
                result[row * width + column] = min(1, max(0, depth + grain))
            }
        }
        return result
    }

    /// How bright the sheet is at a point: a smooth blend of the four nearest
    /// dots. Going up, it repeats every `period` dots, which closes the loop.
    private func blotch(_ x: Double, _ y: Double, sheet: Int, repeatsEvery period: Int) -> Double {
        let left = x.rounded(.down), top = y.rounded(.down)
        var u = x - left, v = y - top
        u = u * u * (3 - 2 * u)
        v = v * v * (3 - 2 * v)
        func dot(_ i: Int, _ j: Int) -> Double {
            let column = (Int(left) + i) & (Self.sheetSize - 1)
            let row    = ((Int(top) + j) % period + period) % period
            return sheets[sheet][row * Self.sheetSize + column]
        }
        return (dot(0, 0) * (1 - u) + dot(1, 0) * u) * (1 - v)
             + (dot(0, 1) * (1 - u) + dot(1, 1) * u) * v
    }

    /// One image pixel per square; the view scales it up.
    func image(frame: Int) -> CGImage? {
        let heat = heat(frame: frame)
        let colors = FireLook.colors.map { [Double($0 >> 16 & 0xFF), Double($0 >> 8 & 0xFF), Double($0 & 0xFF)] }
        var pixels = [UInt8](repeating: 0, count: heat.count * 4)
        for (i, h) in heat.enumerated() where h > 0 {
            // Find the two colors this heat falls between, and mix them.
            let place = pow(h, 0.85) * Double(colors.count - 1)
            let lower = min(Int(place), colors.count - 2)
            let share = place - Double(lower)
            // The tips are see-through, so flames fade out instead of being cut
            // off. The image format wants colors already dimmed by that much.
            let opacity = min(1, h * 4.2)
            for part in 0..<3 {
                let mixed = colors[lower][part] * (1 - share) + colors[lower + 1][part] * share
                pixels[i * 4 + part] = UInt8(mixed * opacity)
            }
            pixels[i * 4 + 3] = UInt8(opacity * 255)
        }
        guard let data = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                       bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: data, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}

#Preview { PixelFire().ignoresSafeArea().background(.black) }
