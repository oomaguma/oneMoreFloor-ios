// BossDeath.swift
// How a boss goes down: the last blow lands, time slows to a crawl, the boss
// topples, and then its body comes apart into the very pixels it's drawn with.
//
// One effect covers every boss, because the pieces are read straight from the
// boss's own art. What makes each death its own is how those pieces leave: the
// treant sheds leaves, the shark goes up in bubbles, the golem blows apart.
//
// This file only knows how the pieces look and move. CombatScene plays the
// death, and GameView decides when the ZONE CLEARED screen may come up.

import SpriteKit
import SwiftUI
import UIKit

// MARK: - Timing

/// When each beat of a boss's death happens, in real seconds after the strike.
/// All of it together has to stay short: on AUTO a player sees a lot of these.
struct BossDeathTiming {
    /// The blow connects (an arrow takes longer to get there than a sword).
    let impact: TimeInterval
    /// The body starts coming apart.
    let crumble: TimeInterval
    /// It's over, and the ZONE CLEARED screen can come up.
    let end: TimeInterval

    /// Everything stops dead for this long when the blow lands...
    static let freeze: TimeInterval = 0.14
    /// ...and then the world runs at a quarter of its speed while the boss falls.
    static let slowMotion: CGFloat = 0.25
    /// How long each of the four death frames shows, in real seconds.
    static let frameTime: TimeInterval = 0.24
    static let crumbleTime: TimeInterval = 1.1

    /// `calm` is the Reduce Motion version: the boss topples and fades away.
    /// Nothing freezes, nothing flies, and it's a good deal shorter.
    init(hitDelay: TimeInterval, frameCount: Int, calm: Bool) {
        impact  = hitDelay
        crumble = hitDelay + (calm ? 0 : Self.freeze) + Double(frameCount) * Self.frameTime
        end     = crumble + (calm ? 0.4 : Self.crumbleTime)
    }
}

// MARK: - Telling a skip from a strike

/// The last blow usually comes from someone hammering STRIKE, and their thumb
/// doesn't stop because the boss did. Those taps mustn't skip the death they
/// just earned, or press a button on whatever card comes up next.
///
/// So a tap only counts after a short pause. Keep hammering and nothing
/// happens; stop for a moment, tap once, and it skips.
struct MashGuard {
    static let pause: TimeInterval = 0.5
    private var lastTap: TimeInterval

    /// Starts counting from now, as if the player had just tapped.
    init(now: TimeInterval = CACurrentMediaTime()) { lastTap = now }

    mutating func isDeliberate(now: TimeInterval = CACurrentMediaTime()) -> Bool {
        defer { lastTap = now }
        return now - lastTap >= Self.pause
    }
}

// MARK: - Farewells

/// The way a boss's pieces leave the room.
enum BossFarewell: CaseIterable {
    case leaves, bones, dust, bubbles, implosion, explosion, embers
    /// The Keeper, at the end of a journey. It borrows an ordinary monster's body,
    /// so no enemy id leads here: GameView asks for this one by name.
    case release

    init(enemyID: String) {
        switch enemyID {
        case "elderTreant":        self = .leaves      // a tree in autumn, all at once
        case "greatswordSkeleton": self = .bones       // clatters to the floor and bounces
        case "anchorShark":        self = .bubbles     // floats up and away
        case "starEater":          self = .implosion   // swallows itself
        case "furnaceGolem":       self = .explosion   // the boiler goes
        case "pitLord":            self = .embers      // burns up from the feet
        default:                   self = .dust        // the Elite Orc, and any boss added later
        }
    }

    /// Which death frame falls apart. Normally the last one, lying on the floor.
    /// The Star Eater's last frame is only a few crumbs, so it goes one earlier,
    /// while it's still a ball with something to swallow.
    func crumblingFrame(of count: Int) -> Int {
        max(0, self == .implosion ? count - 2 : count - 1)
    }

    /// The color the pieces turn on their way out, or nil to keep their own.
    var tint: UIColor? {
        switch self {
        case .leaves, .bones, .dust: return nil
        case .bubbles:   return UIColor(Theme.Palette.frost.mix(with: .white, by: 0.4))
        case .implosion: return UIColor(red: 0.72, green: 0.45, blue: 1.0, alpha: 1)
        case .explosion: return UIColor(Theme.Palette.flame)
        case .embers:    return UIColor(Theme.Palette.ember)
        case .release:   return UIColor(Theme.Palette.gold)
        }
    }

    // MARK: Motion

    struct Pose {
        var position: CGPoint
        var alpha: CGFloat
        /// How far toward `tint` the color has turned, 0 to 1.
        var tint: CGFloat
    }

    /// Where a piece is at `time` (0 = the body is whole, 1 = it's gone).
    /// Positions are in world units from the middle of the boss's frame, and
    /// `floor` is the height of the ground its feet were on.
    ///
    /// `a` and `b` are two random numbers from 0 to 1 that belong to the piece,
    /// so no two move quite alike. Everything else is worked out from `time`, so
    /// the pieces keep no state and a skipped animation leaves nothing behind.
    func pose(from start: CGPoint, floor: CGFloat, a: CGFloat, b: CGFloat, time: CGFloat) -> Pose {
        // Pieces don't all let go at once. Most bodies come apart in a random
        // patter; the Pit Lord catches fire at the feet and burns upward.
        let height = min(1, max(0, (start.y - floor) / 70))
        // The Keeper goes the other way: head first, like a weight coming off.
        let wait: CGFloat
        switch self {
        case .embers:  wait = height * 0.35 + a * 0.15
        case .release: wait = (1 - height) * 0.35 + a * 0.15
        default:       wait = a * 0.3
        }
        let t = min(1, max(0, (time - wait) / (1 - wait)))

        // The room has depth, so what lands is spread over the floor, front to
        // back. On one exact height it would draw a ruler line across it.
        let ground = floor - b * 10

        var at = start
        // Solid until the last third, unless a farewell fades sooner.
        var alpha = min(1, (1 - t) * 3)
        var tint = min(1, t * 2)

        switch self {
        case .leaves:
            // Tossed up, then rocking side to side on the way down.
            at.x += (a - 0.5) * 70 * t + sin(t * 9 + b * 6.28) * 7 * t
            at.y += (ground - start.y) * t + sin(.pi * t) * (22 + 34 * b)
        case .bones:
            // A drop and two bounces, each lower than the last.
            at.x += (a - 0.5) * 60 * t
            at.y += (ground - start.y) * min(1, t * 2) + abs(sin(.pi * 2.5 * t)) * (1 - t) * (12 + 26 * b)
        case .dust:
            // The wind takes it, away from the hero.
            at.x += t * t * (50 + 60 * a)
            at.y += t * (8 + 20 * b)
            alpha = 1 - t
        case .bubbles:
            at.x += sin(t * 8 + a * 6.28) * 6 * t
            at.y += t * t * (50 + 70 * b)
            alpha = 1 - t * t
        case .implosion:
            // A spiral into its own middle, a little above the ground.
            let center = CGPoint(x: 0, y: floor + 22)
            let dx = start.x - center.x, dy = start.y - center.y
            let turn = t * t * 5, reach = 1 - t * t
            at.x = center.x + (dx * cos(turn) - dy * sin(turn)) * reach
            at.y = center.y + (dx * sin(turn) + dy * cos(turn)) * reach
        case .explosion:
            // Outward from the middle, then gravity wins. Rubble stays on the floor.
            at.x += (start.x * 1.6 + (a - 0.5) * 60) * t
            at.y = max(ground, start.y + (45 + 90 * b) * t - 170 * t * t)
            tint = max(0, 1 - t * 1.4) * min(1, t * 8)   // white-hot at first, then it cools
        case .embers:
            at.x += sin(t * 7 + a * 6.28) * 5 * t
            at.y += t * t * (35 + 55 * b)
            alpha = 1 - t * t
            tint = min(1, t * 4)
        case .release:
            // Gold, and straight up. Free to go at last.
            at.x += sin(t * 4 + a * 6.28) * 3 * t
            at.y += t * t * (90 + 70 * b)
            alpha = 1 - t * t
            tint = min(1, t * 3)
        }
        return Pose(position: at, alpha: alpha, tint: tint)
    }
}

// MARK: - The pieces

/// A boss's body as loose pixels. It takes the sprite's place without a visible
/// seam, because every piece starts exactly where that pixel was drawn.
final class BossRemains: SKNode {

    private struct Piece {
        let node: SKSpriteNode
        let start: CGPoint
        let color: SIMD3<Double>
        let a: CGFloat
        let b: CGFloat
    }

    private var pieces: [Piece] = []
    private let farewell: BossFarewell
    private let floorY: CGFloat

    /// `scale` is the sprite's own scale (its xScale is negative: it faces left).
    init(frame: SKTexture, scale: CGPoint, floorY: CGFloat, farewell: BossFarewell) {
        self.farewell = farewell
        self.floorY   = floorY
        super.init()
        build(from: frame, scale: scale)
    }

    required init?(coder: NSCoder) { fatalError() }

    var count: Int { pieces.count }

    private func build(from texture: SKTexture, scale: CGPoint) {
        // Redraw the frame at its true size, one sample per art pixel. (The
        // texture's own picture has a few screen pixels for each.)
        let width = Int(texture.size().width.rounded()), height = Int(texture.size().height.rounded())
        guard width > 0, height > 0 else { return }
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        guard let context = CGContext(data: &pixels, width: width, height: height,
                                      bitsPerComponent: 8, bytesPerRow: width * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return }
        context.interpolationQuality = .none
        context.draw(texture.cgImage(), in: CGRect(x: 0, y: 0, width: width, height: height))

        // Row 0 is the top of the picture.
        for row in 0..<height {
            for column in 0..<width {
                let i = (row * width + column) * 4
                guard pixels[i + 3] > 127 else { continue }
                let color = SIMD3(Double(pixels[i]), Double(pixels[i + 1]), Double(pixels[i + 2])) / 255
                let start = CGPoint(x: (CGFloat(column) + 0.5 - CGFloat(width) / 2) * scale.x,
                                    y: (CGFloat(height) / 2 - CGFloat(row) - 0.5) * scale.y)
                let node = SKSpriteNode(color: UIColor(red: color.x, green: color.y, blue: color.z, alpha: 1),
                                        size: CGSize(width: abs(scale.x), height: abs(scale.y)))
                node.position = start
                addChild(node)
                pieces.append(Piece(node: node, start: start, color: color,
                                    a: .random(in: 0...1), b: .random(in: 0...1)))
            }
        }
    }

    /// Lets go. The node removes itself once the last piece is gone.
    func scatter(over duration: TimeInterval) {
        var target = SIMD3<Double>(1, 1, 1)
        if let tint = farewell.tint {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0
            tint.getRed(&r, green: &g, blue: &b, alpha: nil)
            target = SIMD3(Double(r), Double(g), Double(b))
        }
        let changesColor = farewell.tint != nil

        // One action moves every piece. A separate one each would be hundreds.
        run(.sequence([.customAction(withDuration: duration) { [weak self] _, elapsed in
            guard let self else { return }
            let time = min(1, elapsed / CGFloat(duration))
            for piece in self.pieces {
                let pose = self.farewell.pose(from: piece.start, floor: self.floorY,
                                              a: piece.a, b: piece.b, time: time)
                piece.node.position = pose.position
                piece.node.alpha    = pose.alpha
                if changesColor {
                    let c = piece.color + (target - piece.color) * Double(pose.tint)
                    piece.node.color = UIColor(red: c.x, green: c.y, blue: c.z, alpha: 1)
                }
            }
        }, .removeFromParent()]))
    }
}
