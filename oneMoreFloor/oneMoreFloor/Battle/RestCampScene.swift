// RestCampScene.swift
// The rest stop after a boss: your hero by a small fire, in the room the boss
// just lost.
//
// Like the hero camp, it comes in two pieces:
//   • RestCampLayout is plain math, so tests can check that everything fits.
//   • RestCampScene (SpriteKit) draws it.
// The words and buttons are SwiftUI, in RestCampView.swift.
//
// The rooms are painted by Tools/backdrops/rest_scene.py, 480 × 300, with the
// fire at (250, 222). One unit in here is one pixel of the hero.

import SpriteKit

// MARK: - Layout

struct RestCampLayout: Equatable {

    /// How wide the group around the fire is: a seat on each side.
    private static let groupWidth: CGFloat = 132
    /// How tall it is, from the top of the flames to under the logs, with air above.
    private static let groupHeight: CGFloat = 72
    /// On a big iPad the hero stops growing here.
    private static let maxScale: CGFloat = 7

    /// The open space between the heading and the buttons.
    let area: CGRect
    /// The whole screen's height. Resting hides the buttons, so the camera may
    /// use the floor they were covering.
    let screenHeight: CGFloat
    /// Whether the space sits beside the buttons, instead of above them.
    let isWide: Bool

    init(area: CGRect, screenHeight: CGFloat, isWide: Bool) {
        self.area = area
        self.screenHeight = screenHeight
        self.isWide = isWide
    }

    /// Where the camera is, told by where the fire ends up.
    struct Shot: Equatable {
        /// Points per hero pixel.
        let scale: CGFloat
        /// The foot of the fire, in the same coordinates as `area`.
        let fire: CGPoint
    }

    func shot(isResting: Bool, isMounted: Bool) -> Shot {
        isResting ? closeShot(isMounted: isMounted) : wideShot(isMounted: isMounted)
    }

    /// The whole camp: the fire in the middle, with a seat on each side.
    private func wideShot(isMounted: Bool) -> Shot {
        // Never zero: SwiftUI measures some views at no size at all first.
        let fit = max(0.1, min(area.width / Self.groupWidth, area.height / Self.groupHeight, Self.maxScale))
        // Beside the buttons there's floor to spare, so the fire moves up a little.
        let below = max(8 + 16.3 * fit, isWide ? area.height * 0.18 : 0)
        // The Lancer's horse needs more room.
        return Shot(scale: fit * (isMounted ? 0.86 : 1), fire: CGPoint(x: area.midX, y: area.maxY - below))
    }

    /// Resting: only the hero and the fire, as big as they fit. The empty seat
    /// slides out of the picture, and so does the edge of the camp.
    private func closeShot(isMounted: Bool) -> Shot {
        let left: CGFloat  = isMounted ? 75 : 61    // from the fire to the hero's back
        let right: CGFloat = 24                     // to the far side of the fire's stones
        let up: CGFloat = 50, down: CGFloat = 18    // flames above, logs below
        let bottom = max(area.maxY, screenHeight - 24)
        let scale  = max(0.1, min(area.width / (left + right), (bottom - area.minY) / (up + down),
                                  Self.maxScale * 1.4))
        return Shot(scale: scale,
                    fire: CGPoint(x: area.midX + (left - right) / 2 * scale,
                                  y: (area.minY + bottom) / 2 + (up - down) / 2 * scale))
    }
}

// MARK: - Scene

final class RestCampScene: SKScene {

    /// How long the camera takes to move in on a resting hero.
    static let moveInSeconds = 0.7

    /// Everything hangs off this one node, with the foot of the fire at its center.
    private let camp = SKNode()
    private var fire = SKSpriteNode()
    private let heroNode = SKSpriteNode()

    private let hero: CharacterClass
    private let room: String
    private var isMounted: Bool { hero.id == "lancer" }

    /// The open space for the fire.
    let spot = SceneSpot()
    private(set) var layout: RestCampLayout?
    private(set) var isResting = false
    private var isBuilt = false
    /// Settings > Accessibility > Motion > Reduce Motion: a still picture.
    private var still: Bool { UIAccessibility.isReduceMotionEnabled }

    // MARK: Setup

    /// `room` is one of the pictures `Self.room` names.
    init(hero: CharacterClass, room: String) {
        self.hero = hero
        self.room = room
        super.init(size: CGSize(width: 400, height: 800))
        scaleMode       = .resizeFill
        backgroundColor = SKColor(red: 0.027, green: 0.020, blue: 0.059, alpha: 1)
        addChild(camp)
    }

    required init?(coder: NSCoder) { fatalError() }

    /// The picture for a camp on this floor. Beating a boss moves the hero one
    /// floor on, so the room is the one *behind* them. A new player's first camp
    /// comes before any boss, and gets the plain hall.
    static func room(forCampOn floor: Int) -> String {
        guard DungeonGame.isBoss(floor: floor - 1) else { return "camp_rest_hall" }
        return "camp_rest_\(Journey.zone(forFloor: floor - 1, mode: .endless).id)"
    }

    override func didMove(to view: SKView) {
        guard !isBuilt else { return }
        isBuilt = true
        buildRoom()
        buildFire()
        buildHero()
        place()
    }

    private func buildRoom() {
        let painting = CampArt.texture(room)
        let picture  = SKSpriteNode(texture: painting, size: CGSize(width: 480, height: 300))
        picture.position  = CGPoint(x: -10, y: 72)      // puts the painted fire pit at 0, 0
        picture.zPosition = -1000
        camp.addChild(picture)

        // Tall screens can see past the painting. Its top and bottom rows are
        // nearly plain, so stretching them carries the wall and the floor on.
        for (row, y) in [(299.0, 321.0), (0.0, -177.0)] {
            let strip = SKTexture(rect: CGRect(x: 0, y: row / 300, width: 1, height: 1.0 / 300), in: painting)
            strip.filteringMode = .nearest
            let node = SKSpriteNode(texture: strip, size: CGSize(width: 480, height: 200))
            node.position  = CGPoint(x: -10, y: y)
            node.zPosition = -1001
            camp.addChild(node)
        }

        let glow = CampArt.glow(still: still)
        glow.setScale(0.5)
        glow.zPosition = -900
        camp.addChild(glow)
    }

    private func buildFire() {
        fire = CampArt.fire(still: still)
        fire.setScale(0.5)              // its sheet is drawn at two pixels per hero pixel
        camp.addChild(fire)

        // A log on each side. The right one stays empty for now.
        for side in [-1.0, 1.0] where !(isMounted && side < 0) {
            let log = SKSpriteNode(texture: CampArt.texture("camp_rest_log"), size: CGSize(width: 42, height: 14))
            log.position  = CGPoint(x: 45 * side, y: -9)
            log.xScale    = -side
            log.zPosition = 10
            camp.addChild(log)
        }
    }

    private func buildHero() {
        let frames = buildFrames(hero.idle)
        heroNode.texture = frames.first
        heroNode.size    = CGSize(width: 100, height: 100)
        camp.addChild(heroNode)
        seatHero()
        guard !still else { return }
        heroNode.run(.repeatForever(.animate(with: frames, timePerFrame: 0.15)))
    }

    /// Standing in front of the log, or sitting behind it. There's no sitting art:
    /// the log hides the legs. The Lancer stays on the horse.
    private func seatHero() {
        let sits = isResting && !isMounted
        heroNode.position  = CGPoint(x: isMounted ? -50 : sits ? -45 : -38, y: sits ? -4 : -5)
        heroNode.zPosition = sits ? 5 : 15
    }

    // MARK: Resting

    /// The hero sits down, the fire flares, and the camera moves in.
    func rest() {
        guard !isResting else { return }
        isResting = true
        seatHero()
        guard let shot = cameraShot, !still else { return place() }
        fire.run(.sequence([.scale(to: 0.62, duration: 0.15), .scale(to: 0.5, duration: 0.6)]))
        let move = SKAction.group([.move(to: shot.position, duration: Self.moveInSeconds),
                                   .scale(to: shot.scale, duration: Self.moveInSeconds)])
        move.timingMode = .easeOut
        camp.run(move)
    }

    // MARK: Fitting the screen

    /// Runs before every frame. If the free space moved (the phone was turned or
    /// folded), the camp moves with it.
    override func update(_ currentTime: TimeInterval) { follow() }

    private func follow() {
        guard let view, let area = spot.area(in: view) else { return }
        let layout = RestCampLayout(area: area, screenHeight: view.bounds.height,
                                    isWide: view.bounds.width > view.bounds.height)
        guard layout != self.layout else { return }     // or this would stop the camera's move
        self.layout = layout
        place()
    }

    override func didChangeSize(_ oldSize: CGSize) { place() }

    private var cameraShot: (position: CGPoint, scale: CGFloat)? {
        guard let layout else { return nil }
        let shot = layout.shot(isResting: isResting, isMounted: isMounted)
        // SwiftUI measures down from the top, SpriteKit up from the bottom.
        return (CGPoint(x: shot.fire.x, y: size.height - shot.fire.y), shot.scale)
    }

    private func place() {
        guard let shot = cameraShot else { return }
        camp.removeAllActions()
        camp.position = shot.position
        camp.setScale(shot.scale)
    }
}
