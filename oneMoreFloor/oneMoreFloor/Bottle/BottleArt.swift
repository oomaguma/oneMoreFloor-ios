// BottleArt.swift
// How the bottle looks: the glass, the cork, and one trimmed picture of each
// enemy. Shared by the live bottle (SlainBottleScene) and the still ones on
// the cellar's shelves and share cards (StillBottleView), so they match.

import SpriteKit
import SwiftUI
import UIKit

enum BottleArt {

    // MARK: - The grid

    /// Drawn on a tiny grid and blown up, to match the chunky pixels of the
    /// sprites. Grid (y down) × pixel = points at full size.
    static let gridSize = CGSize(width: 100, height: 144)
    static let pixel: CGFloat = 4
    static let fullSize = CGSize(width: gridSize.width * pixel, height: gridSize.height * pixel)

    /// The inside wall on the grid, from the top left of the neck around to
    /// the top right. The drawing and the physics both use it, so they agree.
    static let outline: [CGPoint] = [
        CGPoint(x: 35, y: 8),  CGPoint(x: 35, y: 34),
        CGPoint(x: 14, y: 52), CGPoint(x: 8, y: 64),
        CGPoint(x: 8, y: 134), CGPoint(x: 16, y: 143),
        CGPoint(x: 84, y: 143), CGPoint(x: 92, y: 134),
        CGPoint(x: 92, y: 64), CGPoint(x: 86, y: 52),
        CGPoint(x: 65, y: 34), CGPoint(x: 65, y: 8)
    ]

    /// Where the cork sits once the bottle is full, on the same grid.
    static let corkFrame = CGRect(x: 33, y: 0, width: 34, height: 17)

    // MARK: - Glass and cork

    static let glassBack  = draw(gridSize) { glass($0, front: false) }
    static let glassFront = draw(gridSize) { glass($0, front: true) }
    static let cork       = draw(corkFrame.size, corkPixels)

    /// Draws at 1 grid square = 1 pixel with smoothing off; nearest-neighbour
    /// scaling then keeps the squares crisp.
    private static func draw(_ size: CGSize, _ paint: (CGContext) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            renderer.cgContext.setShouldAntialias(false)
            paint(renderer.cgContext)
        }
    }

    private static func glass(_ context: CGContext, front: Bool) {
        let path = CGMutablePath()
        path.addLines(between: outline)
        guard front else {
            context.setFillColor(UIColor(red: 0.30, green: 0.50, blue: 0.52, alpha: 0.22).cgColor)
            context.addPath(path)
            context.fillPath()
            return
        }
        let rim = UIColor(red: 0.62, green: 0.80, blue: 0.82, alpha: 1).cgColor
        context.setStrokeColor(rim)
        context.setLineWidth(2)
        context.addPath(path)
        context.strokePath()
        // The lip around the opening.
        context.setFillColor(rim)
        context.fill([CGRect(x: 31, y: 6, width: 5, height: 4), CGRect(x: 64, y: 6, width: 5, height: 4)])
        // Streaks of light down the left side sell it as glass.
        context.setFillColor(UIColor(white: 1, alpha: 0.28).cgColor)
        context.fill([CGRect(x: 13, y: 66, width: 3, height: 44), CGRect(x: 13, y: 114, width: 3, height: 8),
                      CGRect(x: 39, y: 14, width: 2, height: 16)])
    }

    private static func corkPixels(_ context: CGContext) {
        func fill(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, _ rects: [CGRect]) {
            context.setFillColor(UIColor(red: red, green: green, blue: blue, alpha: 1).cgColor)
            context.fill(rects)
        }
        // The plug that goes down the neck, then the wider cap on top.
        fill(0.55, 0.36, 0.20, [CGRect(x: 4, y: 7, width: 26, height: 10)])
        fill(0.72, 0.50, 0.29, [CGRect(x: 0, y: 0, width: 34, height: 8)])
        fill(0.85, 0.64, 0.40, [CGRect(x: 0, y: 0, width: 34, height: 2)])
        // Specks and a shadow under the cap.
        fill(0.42, 0.26, 0.14, [CGRect(x: 4, y: 8, width: 26, height: 1), CGRect(x: 7, y: 4, width: 2, height: 2),
                                CGRect(x: 18, y: 3, width: 3, height: 1), CGRect(x: 26, y: 5, width: 2, height: 2),
                                CGRect(x: 11, y: 12, width: 2, height: 2), CGRect(x: 22, y: 11, width: 2, height: 2)])
    }

    // MARK: - Enemies

    private static var bodies: [String: UIImage] = [:]

    /// One still of the enemy with the empty space around it trimmed off.
    /// Sprite frames are mostly transparent, and the physics box has to match
    /// the part you can see or the pile would float.
    static func body(_ enemyID: String) -> UIImage? {
        if let cached = bodies[enemyID] { return cached }
        guard let enemy = EnemyType.all.first(where: { $0.id == enemyID }),
              let frame = buildFrames(enemy.idle).first?.cgImage(),
              let trimmed = trimmed(frame) else { return nil }
        let image = UIImage(cgImage: trimmed)
        bodies[enemyID] = image
        return image
    }

    /// Sprites are about 20 px, blown up to match the fight's chunky look, with
    /// bosses half as big again. The caps on the longest side do two jobs:
    /// nothing jams the neck (120 wide), and a full bottle, bosses included,
    /// settles below the neck with room for the cork.
    static func bodySize(_ image: UIImage, isBoss: Bool) -> CGSize {
        let art = image.size
        let longest = max(art.width, art.height)
        let scale = isBoss ? min(3.3, 82 / longest) : min(2.25, 55 / longest)
        return CGSize(width: art.width * scale, height: art.height * scale)
    }

    /// Redraws the frame into a buffer we can read, finds the visible bounds,
    /// and cuts to them.
    private static func trimmed(_ frame: CGImage) -> CGImage? {
        let width = frame.width, height = frame.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        return pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(data: buffer.baseAddress, width: width, height: height,
                                          bitsPerComponent: 8, bytesPerRow: width * 4,
                                          space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return nil }
            context.draw(frame, in: CGRect(x: 0, y: 0, width: width, height: height))
            var minX = width, minY = height, maxX = -1, maxY = -1
            for y in 0..<height {
                // Above 100 skips the soft shadow some sprites stand on.
                for x in 0..<width where buffer[(y * width + x) * 4 + 3] > 100 {
                    minX = min(minX, x); maxX = max(maxX, x)
                    minY = min(minY, y); maxY = max(maxY, y)
                }
            }
            guard maxX >= 0 else { return nil }
            return context.makeImage()?.cropping(to: CGRect(x: minX, y: minY,
                                                            width: maxX - minX + 1, height: maxY - minY + 1))
        }
    }
}

// MARK: - Still bottle

/// A corked bottle as a picture, for the shelves and the share card. No
/// physics: bodies are laid in rows with a fixed jumble, so the same bottle
/// always looks the same.
struct StillBottleView: View {
    let bottle: SealedBottle

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / BottleArt.fullSize.width, y: size.height / BottleArt.fullSize.height)
            let whole = CGRect(origin: .zero, size: BottleArt.fullSize)
            context.draw(Self.pixelated(BottleArt.glassBack), in: whole)
            for (index, enemyID) in bottle.enemyIDs.enumerated() {
                guard let body = BottleArt.body(enemyID) else { continue }
                let bodySize = BottleArt.bodySize(body, isBoss: bottle.bossSlots.contains(index))
                let angle = Self.angle(index)
                let spot = Self.insideGlass(Self.spot(index), size: bodySize, angle: angle)
                // A copy, so each body's turn doesn't carry over to the next.
                var tumbled = context
                tumbled.translateBy(x: spot.x, y: spot.y)
                tumbled.rotate(by: .radians(angle))
                tumbled.draw(Self.pixelated(body), in: CGRect(x: -bodySize.width / 2, y: -bodySize.height / 2,
                                                              width: bodySize.width, height: bodySize.height))
            }
            context.draw(Self.pixelated(BottleArt.glassFront), in: whole)
            let cork = BottleArt.corkFrame, pixel = BottleArt.pixel
            context.draw(Self.pixelated(BottleArt.cork),
                         in: CGRect(x: cork.minX * pixel, y: cork.minY * pixel,
                                    width: cork.width * pixel, height: cork.height * pixel))
        }
        .aspectRatio(BottleArt.gridSize, contentMode: .fit)
        .accessibilityHidden(true)   // the label beside it says it better
    }

    private static func pixelated(_ image: UIImage) -> Image {
        Image(uiImage: image).interpolation(.none)
    }

    // MARK: Where each body lies

    /// Rows of seven from the bottom up, nudged so they don't look like rows.
    static func spot(_ index: Int) -> CGPoint {
        let row = index / 7, column = index % 7
        return CGPoint(x: 70 + CGFloat(column) * 43 + CGFloat(index * 29 % 17) - 8,
                       y: 540 - CGFloat(row) * 39 - CGFloat(index * 53 % 15))
    }

    /// How far each body has tumbled, in radians.
    static func angle(_ index: Int) -> Double {
        Double(index * 137 % 360) * .pi / 180
    }

    /// The rows don't know how big a body is, so a boss at the end of one would
    /// poke through the glass. This plays the part physics plays in the live
    /// bottle: check the body against each wall, and if it reaches past, slide
    /// it straight back in by exactly that much.
    static func insideGlass(_ spot: CGPoint, size: CGSize, angle: Double) -> CGPoint {
        // Everything below the neck, from the left shoulder around to the right.
        let walls = BottleArt.outline.dropFirst().dropLast().map {
            CGPoint(x: $0.x * BottleArt.pixel, y: $0.y * BottleArt.pixel)
        }
        // The rim is drawn 2 grid squares wide, centered on the wall line, so
        // half of it is on the inside.
        let rim = BottleArt.pixel
        var center = spot
        // Sliding off one wall can nudge a body into its neighbour, so go
        // around a few times until it settles.
        for _ in 0..<6 {
            for (start, end) in zip(walls, walls.dropFirst()) {
                let length = hypot(end.x - start.x, end.y - start.y)
                // The direction pointing straight into the bottle from this wall.
                let inward = CGVector(dx: (end.y - start.y) / length, dy: -(end.x - start.x) / length)
                // How far the turned body sticks out toward the wall.
                let reach = abs(inward.dx * cos(angle) + inward.dy * sin(angle)) * size.width / 2
                          + abs(inward.dy * cos(angle) - inward.dx * sin(angle)) * size.height / 2
                let distance = (center.x - start.x) * inward.dx + (center.y - start.y) * inward.dy
                let overlap = reach + rim - distance
                if overlap > 0 {
                    center.x += inward.dx * overlap
                    center.y += inward.dy * overlap
                }
            }
        }
        return center
    }
}
