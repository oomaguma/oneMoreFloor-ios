// CampArt.swift
// The pieces every camp shares: the fire, and the light it throws.
// The art comes from Tools/backdrops.

import SpriteKit

enum CampArt {

    /// A camp picture with crisp squares and no smoothing.
    static func texture(_ name: String) -> SKTexture {
        let texture = SKTexture(imageNamed: name)
        texture.filteringMode = .nearest
        return texture
    }

    /// The campfire: 32 frames in one sheet, 8 across and 4 down. It stands on
    /// its own position, so it can flare up without leaving the ground. `still`
    /// is for Reduce Motion.
    static func fire(still: Bool) -> SKSpriteNode {
        let sheet  = texture("camp_fire")
        let frames = (0..<32).map { i -> SKTexture in
            // Texture coordinates run 0...1 and start at the *bottom*, so the
            // sheet's first row is the highest one.
            let frame = SKTexture(rect: CGRect(x: CGFloat(i % 8) / 8, y: CGFloat(3 - i / 8) / 4,
                                               width: 1.0 / 8, height: 1.0 / 4), in: sheet)
            frame.filteringMode = .nearest
            return frame
        }
        let fire = SKSpriteNode(texture: frames[0], size: CGSize(width: 68, height: 92))
        fire.anchorPoint = CGPoint(x: 0.5, y: 8.0 / 92)     // the logs' middle
        if !still { fire.run(.repeatForever(.animate(with: frames, timePerFrame: 0.07))) }
        return fire
    }

    /// A pool of warm light. It jumps between brightnesses, which is the flicker.
    /// The uneven order keeps it from looking like a blinking bulb.
    static func glow(still: Bool) -> SKSpriteNode {
        let glow = SKSpriteNode(texture: texture("camp_glow"))
        glow.blendMode = .add       // brightens what's under it, like real light
        glow.alpha     = 0.6
        if !still {
            let steps = [0.55, 0.8, 0.6, 0.35, 0.65, 0.9, 0.7, 0.45, 0.6, 0.3, 0.55, 0.75, 0.5, 0.85, 0.6, 0.4]
            glow.run(.repeatForever(.sequence(steps.map { .fadeAlpha(to: $0, duration: 0.13) })))
        }
        return glow
    }
}
