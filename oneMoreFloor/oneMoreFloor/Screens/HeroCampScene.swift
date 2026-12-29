// HeroCampScene.swift
// The camp on the hero selection screen: eight heroes around a fire at night.
//
// Two pieces work together:
//   • CampLayout is plain math. It answers "where does everything go in this
//     much space?" and knows nothing about drawing, so tests can check it.
//   • HeroCampScene (SpriteKit) draws the picture, the fire and the heroes
//     wherever the layout says.
// The names, the panel and the taps are SwiftUI, in CharacterSelectView.swift.
//
// The camp is one big painting, 800 × 720 art pixels, made by
// Tools/backdrops/camp_scene.py. Each device sees as much of it as fits.

import SpriteKit
import SwiftUI

// MARK: - Layout

struct CampLayout: Equatable {

    // MARK: Where the heroes stand

    /// One hero's place at the camp. All numbers are art pixels, measured from
    /// the middle of the fire: x to the right, y *down* (like SwiftUI).
    struct Spot {
        let feet: CGPoint
        /// How big the hero looks, for the tap area and the arrow overhead: the
        /// body, without the weapon. Weapons reach toward the fire, and counting
        /// them would make neighbors' tap areas overlap.
        let size: CGSize

        /// Everyone faces the fire. The art faces right, so the right half flips.
        var facesLeft: Bool { feet.x > 0 }
    }

    /// Keyed by CharacterClass.id. The painting has each hero's long shadow in
    /// it, so these must match HEROES in Tools/backdrops/camp_scene.py.
    static let spots: [String: Spot] = [
        "lancer":        Spot(feet: CGPoint(x:  -92, y: -60), size: CGSize(width: 62, height: 74)),
        "wizard":        Spot(feet: CGPoint(x:  -30, y: -84), size: CGSize(width: 40, height: 58)),
        "priest":        Spot(feet: CGPoint(x:   30, y: -84), size: CGSize(width: 40, height: 54)),
        "archer":        Spot(feet: CGPoint(x:   92, y: -58), size: CGSize(width: 48, height: 52)),
        "knightTemplar": Spot(feet: CGPoint(x: -104, y:  14), size: CGSize(width: 52, height: 46)),
        "swordsman":     Spot(feet: CGPoint(x:  104, y:  14), size: CGSize(width: 52, height: 44)),
        "knight":        Spot(feet: CGPoint(x:  -66, y:  84), size: CGSize(width: 52, height: 50)),
        "soldier":       Spot(feet: CGPoint(x:   66, y:  84), size: CGSize(width: 44, height: 44)),
    ]

    // MARK: Fitting the space

    /// How wide the ring of heroes is, names included.
    private static let ringWidth: CGFloat = 270
    /// From the fire down to the bottom of the front row's names.
    private static let below: CGFloat = 110
    /// From the fire up to the top of the tents' flags.
    private static let above: CGFloat = 176
    /// The same, letting the flags slip behind the heading. Short screens use
    /// this, because bigger heroes matter more than a clear view of a flag.
    private static let aboveWhenTight: CGFloat = 160
    /// On a big iPad the heroes stop growing here.
    private static let maxScale: CGFloat = 3

    /// Points per art pixel.
    let scale: CGFloat
    /// The middle of the fire, in the same coordinates as `area`.
    let fire: CGPoint

    /// `area` is the open space the screen has left for the camp, between the
    /// heading and the hero's panel.
    init(area: CGRect) {
        let tight  = area.height / (Self.above + Self.below) < 1.2
        let above  = tight ? Self.aboveWhenTight : Self.above
        let height = above + Self.below
        // Never zero: SwiftUI measures some views at no size at all first.
        scale = max(0.1, min(area.width / Self.ringWidth, area.height / height, Self.maxScale))
        fire  = CGPoint(x: area.midX,
                        y: area.minY + (area.height - height * scale) / 2 + above * scale)
    }

    /// Turns a spot measured from the fire into a place on screen.
    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: fire.x + x * scale, y: fire.y + y * scale)
    }

    /// Where a tap picks this hero: the body and the name under it.
    func tapArea(for spot: Spot) -> CGRect {
        let corner = point(spot.feet.x - spot.size.width / 2, spot.feet.y - spot.size.height)
        return CGRect(origin: corner, size: CGSize(width: spot.size.width * scale,
                                                   height: (spot.size.height + 14) * scale))
    }
}

// MARK: - Scene

final class HeroCampScene: SKScene {

    /// Everything hangs off this one node. Its center is the fire and one unit
    /// inside it is one art pixel, so fitting a new screen means moving and
    /// scaling this node and nothing else.
    private let camp = SKNode()
    private var heroes: [String: SKSpriteNode] = [:]
    private let ring  = SKSpriteNode()
    private let arrow = SKSpriteNode()

    /// The open space between the heading and the panel.
    let spot = SceneSpot()
    private(set) var layout: CampLayout?
    private var selected: CharacterClass?
    private var isBuilt = false
    /// Settings > Accessibility > Motion > Reduce Motion: the camp holds still.
    private var still: Bool { UIAccessibility.isReduceMotionEnabled }

    // MARK: Setup

    override init() {
        super.init(size: CGSize(width: 400, height: 800))
        scaleMode       = .resizeFill
        // The painting's darkest ground, for any sliver it doesn't reach.
        backgroundColor = SKColor(red: 0.027, green: 0.059, blue: 0.133, alpha: 1)
        addChild(camp)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func didMove(to view: SKView) {
        guard !isBuilt else { return }
        isBuilt = true
        buildGround()
        buildFire()
        CharacterClass.all.forEach(buildHero)
        buildMarkers()
        place()
        showSelection()
    }

    /// The painting, with a pool of warm light on top of it. The light jumps
    /// between brightnesses, which is the flicker. The uneven order keeps it
    /// from looking like a blinking bulb.
    private func buildGround() {
        let painting = texture("camp_ground")
        // On a wide screen the camp sits left of center, and one painting can't
        // reach the far edge. A mirror image on each side carries the woods on,
        // and mirrored edges always line up.
        for side in -1...1 {
            let ground = SKSpriteNode(texture: painting)
            // The fire is painted at (400, 400), 40 pixels below the picture's middle.
            ground.position  = CGPoint(x: CGFloat(side) * painting.size().width, y: 40)
            ground.xScale    = side == 0 ? 1 : -1
            ground.zPosition = -1000
            camp.addChild(ground)
        }

        let glow = SKSpriteNode(texture: texture("camp_glow"))
        glow.blendMode = .add       // brightens what's under it, like real light
        glow.alpha     = 0.6
        glow.zPosition = -900
        camp.addChild(glow)
        guard !still else { return }
        let steps = [0.55, 0.8, 0.6, 0.35, 0.65, 0.9, 0.7, 0.45, 0.6, 0.3, 0.55, 0.75, 0.5, 0.85, 0.6, 0.4]
        glow.run(.repeatForever(.sequence(steps.map { .fadeAlpha(to: $0, duration: 0.13) })))
    }

    /// 32 frames in one sheet, 8 across and 4 down.
    private func buildFire() {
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
        fire.position  = CGPoint(x: 0, y: 38)
        fire.zPosition = 0      // heroes behind the fire are below 0, those in front above
        camp.addChild(fire)
        guard !still else { return }
        fire.run(.repeatForever(.animate(with: frames, timePerFrame: 0.07)))
    }

    private func buildHero(_ hero: CharacterClass) {
        guard let spot = CampLayout.spots[hero.id],
              let first = buildFrames(hero.idle).first else { return }
        // One sprite pixel covers 2 × 2 art pixels: 100-pixel frames draw at 200.
        let node = SKSpriteNode(texture: first, size: CGSize(width: 200, height: 200))
        // The feet sit 14 below a frame's middle, and the body 2 left of it.
        node.position  = CGPoint(x: spot.feet.x + (spot.facesLeft ? -2 : 2), y: 14 - spot.feet.y)
        node.xScale    = spot.facesLeft ? -1 : 1
        node.zPosition = spot.feet.y        // nearer heroes overlap farther ones
        camp.addChild(node)
        heroes[hero.id] = node
        breathe(hero)
    }

    private func buildMarkers() {
        ring.texture = texture("camp_ring")
        ring.size    = CGSize(width: 54, height: 22)
        ring.colorBlendFactor = 1           // the ring is white, so this tints it fully
        ring.zPosition = -500               // on the ground, under every hero
        camp.addChild(ring)

        arrow.texture = texture("camp_arrow")
        arrow.size    = CGSize(width: 18, height: 14)
        arrow.zPosition = 500
        camp.addChild(arrow)
    }

    private func texture(_ name: String) -> SKTexture {
        let texture = SKTexture(imageNamed: name)
        texture.filteringMode = .nearest    // crisp squares, no smoothing
        return texture
    }

    // MARK: Fitting the screen

    /// Runs before every frame. If the free space moved (the phone was turned or
    /// folded), the camp moves with it.
    override func update(_ currentTime: TimeInterval) { follow() }

    private func follow() {
        guard let view, let area = spot.area(in: view) else { return }
        let layout = CampLayout(area: area)
        guard layout != self.layout else { return }
        self.layout = layout
        place()
    }

    override func didChangeSize(_ oldSize: CGSize) { place() }

    private func place() {
        guard let layout else { return }
        camp.setScale(layout.scale)
        // SwiftUI measures down from the top, SpriteKit up from the bottom.
        camp.position = CGPoint(x: layout.fire.x, y: size.height - layout.fire.y)
    }

    // MARK: Heroes

    /// The game's own idle: a small breath, straight up and down.
    private func breathe(_ hero: CharacterClass) {
        guard !still, let node = heroes[hero.id] else { return }
        node.run(.repeatForever(.animate(with: buildFrames(hero.idle), timePerFrame: 0.15)), withKey: "act")
    }

    /// Moves the ring and arrow to this hero. With `showOff`, they also swing
    /// their weapon once.
    func select(_ hero: CharacterClass, showOff: Bool) {
        selected = hero
        showSelection()
        guard showOff, !still, let node = heroes[hero.id], let attack = hero.attacks.first else { return }
        // Same key as the breathing, so one replaces the other.
        node.run(.sequence([
            .animate(with: buildFrames(attack), timePerFrame: 0.09),
            .run { [weak self] in self?.breathe(hero) }
        ]), withKey: "act")
    }

    private func showSelection() {
        guard isBuilt, let selected, let spot = CampLayout.spots[selected.id] else { return }
        ring.color    = SKColor(selected.roleColor)
        ring.position = CGPoint(x: spot.feet.x, y: 1 - spot.feet.y)

        arrow.removeAllActions()
        arrow.position = CGPoint(x: spot.feet.x, y: spot.size.height + 6 - spot.feet.y)
        guard !still else { return }
        // Two positions, no gliding between them: that's how pixel art bobs.
        arrow.run(.repeatForever(.sequence([
            .wait(forDuration: 0.4), .moveBy(x: 0, y: 2, duration: 0),
            .wait(forDuration: 0.4), .moveBy(x: 0, y: -2, duration: 0)
        ])))
    }
}
