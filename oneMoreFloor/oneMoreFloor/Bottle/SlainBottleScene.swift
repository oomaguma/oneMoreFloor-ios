// SlainBottleScene.swift
// The bottle itself, with real physics: slain enemies drop in through the
// neck, tumble and pile up. Tilt the phone and the pile slides; tap the glass
// and it rattles; bosses land with a thud; a full bottle gets its cork.
//
// Like CombatScene, it knows nothing about the game. It's handed a list of
// enemies and works out what's new.

import CoreMotion
import SpriteKit
import SwiftUI
import UIKit

final class SlainBottleScene: SKScene, SKPhysicsContactDelegate {

    // MARK: - State

    private static let pull: CGFloat = 7
    private static let bossCategory: UInt32 = 2

    /// Enemies waiting their turn to fall in. They go one at a time so they
    /// don't spawn on top of each other and explode apart.
    private var waiting: [(id: String, isBoss: Bool)] = []
    private var shownIDs: [String] = []
    private var nextDropTime: TimeInterval = 0
    /// True while refilling a bottle the player has seen before. Only fresh
    /// kills make a noise: unfolding the phone shouldn't thud three times.
    private var isRefilling = true
    /// Many bodies are falling in at once, so the tilt has to wait.
    private var isPouring = false
    private var isBuilt = false
    private let bodies = SKNode()
    private var cork: SKSpriteNode?

    private let motion = CMMotionManager()

    // MARK: - Setup

    override init() {
        super.init(size: BottleArt.fullSize)
        // A fixed design size that iOS scales to fit, so nothing here has to
        // be re-laid out when the panel changes size.
        scaleMode = .aspectFit
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) { fatalError() }

    override func didMove(to view: SKView) {
        view.backgroundColor = .clear
        startTilt(in: view)
        // A scene can be presented more than once; only build it the first time.
        guard !isBuilt else { return }
        isBuilt = true

        physicsWorld.gravity = CGVector(dx: 0, dy: -Self.pull)
        physicsWorld.contactDelegate = self

        // Dark glass behind the pile, a bright outline in front of it.
        addLayer(BottleArt.glassBack, z: -1)
        addChild(bodies)
        addLayer(BottleArt.glassFront, z: 10)

        // The walls: an open line down one side, along the bottom and up the
        // other. Edges have no thickness and never move. The top points sit
        // well above the scene so nothing can bounce out of the open neck.
        let walls = CGMutablePath()
        let points = BottleArt.outline.map(Self.toScene)
        walls.move(to: CGPoint(x: points[0].x, y: size.height + 400))
        points.forEach { walls.addLine(to: $0) }
        walls.addLine(to: CGPoint(x: points[points.count - 1].x, y: size.height + 400))
        let glass = SKNode()
        glass.physicsBody = SKPhysicsBody(edgeChainFrom: walls)
        glass.physicsBody?.friction = 0.1   // slick, so nobody gets wedged in the neck
        addChild(glass)
    }

    /// The sensor costs battery, so it only runs while the bottle is on screen.
    override func willMove(from view: SKView) {
        motion.stopDeviceMotionUpdates()
        // The manager holds on to its view, and the view holds this scene.
        if #available(iOS 27.0, *) { motion.deviceMotionBody = nil }
    }

    private func addLayer(_ image: UIImage, z: CGFloat) {
        let node = SKSpriteNode(texture: Self.texture(image), size: size)
        node.position = CGPoint(x: size.width / 2, y: size.height / 2)
        node.zPosition = z
        addChild(node)
    }

    private static func texture(_ image: UIImage) -> SKTexture {
        let texture = SKTexture(image: image)
        texture.filteringMode = .nearest
        return texture
    }

    private static func toScene(_ p: CGPoint) -> CGPoint {
        CGPoint(x: p.x * BottleArt.pixel, y: (BottleArt.gridSize.height - p.y) * BottleArt.pixel)
    }

    // MARK: - Contents

    /// Match the scene to a bottle. New kills are queued to drop in; if this
    /// is a different bottle (a new one was started), empty it first.
    func show(enemyIDs: [String], bossSlots: Set<Int>) {
        let sameBottle = enemyIDs.starts(with: shownIDs)
        if sameBottle && !shownIDs.isEmpty && waiting.isEmpty { isRefilling = false }
        if !sameBottle {
            waiting = []
            bodies.removeAllChildren()
            cork?.removeFromParent()
            cork = nil
            isRefilling = false   // a fresh bottle is always filled by fresh kills
        }
        let firstNew = sameBottle ? shownIDs.count : 0
        for slot in firstNew..<enemyIDs.count {
            waiting.append((enemyIDs[slot], bossSlots.contains(slot)))
        }
        shownIDs = enemyIDs
        if waiting.count > 3 { isPouring = true }
    }

    override func update(_ currentTime: TimeInterval) {
        // Pour straight down, and only let the tilt take over once everyone is
        // in: leaning during a refill used to jam the pile in the neck.
        // (nextDropTime also covers the last one's fall.) A single kill
        // doesn't count, or a leaning pile would twitch upright every time.
        if waiting.isEmpty && currentTime >= nextDropTime { isPouring = false }
        if isPouring { setGravity(CGVector(dx: 0, dy: -1)) } else { applyTilt() }
        guard currentTime >= nextDropTime else { return }
        if !waiting.isEmpty {
            nextDropTime = currentTime + 0.14
            let next = waiting.removeFirst()
            drop(next.id, isBoss: next.isBoss)
            // Give the last one time to fall through the neck before the cork.
            if waiting.isEmpty { nextDropTime = currentTime + 1.2 }
        } else if cork == nil && shownIDs.count >= SlainBottle.capacity {
            addCork()
        }
    }

    private func drop(_ enemyID: String, isBoss: Bool) {
        guard let art = BottleArt.body(enemyID) else { return }
        let node = SKSpriteNode(texture: Self.texture(art), size: BottleArt.bodySize(art, isBoss: isBoss))
        node.position = CGPoint(x: size.width / 2 + .random(in: -20...20), y: size.height + 30)
        node.zRotation = .random(in: 0...(2 * .pi))

        // A box a bit smaller than the art, so the pile looks packed.
        let body = SKPhysicsBody(rectangleOf: CGSize(width: node.size.width * 0.8,
                                                     height: node.size.height * 0.8))
        body.restitution = 0.15
        body.friction = 0.3
        body.velocity = CGVector(dx: 0, dy: -350)
        body.angularVelocity = .random(in: -3...3)
        // Fast little bodies can skip through a zero-thickness wall between
        // two frames; this makes SpriteKit check the path in between.
        body.usesPreciseCollisionDetection = true
        if isBoss {
            node.addChild(Self.bossGlow(size: node.size))
            if !isRefilling {
                // Ask to be told when this one lands (see didBegin below).
                body.categoryBitMask = Self.bossCategory
                body.contactTestBitMask = .max
            }
        }
        node.physicsBody = body
        bodies.addChild(node)
    }

    /// An ember-colored halo that never quite goes out, so you can pick the
    /// bosses out of the pile.
    private static func bossGlow(size: CGSize) -> SKNode {
        // No bigger, or a boss against the glass has its halo cut off in a
        // straight line at the edge of the scene.
        let side = max(size.width, size.height) * 1.3
        let glow = SKSpriteNode(texture: glowTexture, size: CGSize(width: side, height: side))
        glow.zPosition = -0.5
        glow.blendMode = .add
        glow.run(.repeatForever(.sequence([.fadeAlpha(to: 0.35, duration: 1.4),
                                           .fadeAlpha(to: 0.7, duration: 1.4)])))
        return glow
    }

    private static let glowTexture: SKTexture = {
        let size = CGSize(width: 64, height: 64)
        let image = UIGraphicsImageRenderer(size: size).image { renderer in
            let colors = [UIColor(Theme.Palette.flame).cgColor,
                          UIColor(Theme.Palette.flame).withAlphaComponent(0).cgColor] as CFArray
            guard let fade = CGGradient(colorsSpace: nil, colors: colors, locations: [0, 1]) else { return }
            let middle = CGPoint(x: 32, y: 32)
            renderer.cgContext.drawRadialGradient(fade, startCenter: middle, startRadius: 0,
                                                  endCenter: middle, endRadius: 32, options: [])
        }
        return SKTexture(image: image)
    }()

    private func addCork() {
        let frame = BottleArt.corkFrame
        let node = SKSpriteNode(texture: Self.texture(BottleArt.cork),
                                size: CGSize(width: frame.width * BottleArt.pixel, height: frame.height * BottleArt.pixel))
        let rest = Self.toScene(CGPoint(x: frame.midX, y: frame.midY))
        node.zPosition = 11
        node.position = rest
        addChild(node)
        cork = node
        guard !isRefilling else { return }
        // A fresh one drops in from above and gets pushed home.
        node.position.y += 90
        node.run(.sequence([.move(to: rest, duration: 0.18), .run { [weak self] in
            Haptics.impact(.medium)
            SoundManager.shared.play("pop_1")
            self?.rattle(from: rest, strength: 0.3)
        }]))
    }

    // MARK: - Boss landing

    /// SpriteKit calls this when a boss first touches anything: glass or pile.
    func didBegin(_ contact: SKPhysicsContact) {
        for body in [contact.bodyA, contact.bodyB] where body.categoryBitMask == Self.bossCategory {
            body.contactTestBitMask = 0   // one thud per boss
            Haptics.impact(.heavy)
            SoundManager.shared.play("boss_arrives")
            rattle(from: contact.contactPoint, strength: 0.6)
        }
    }

    // MARK: - Tapping the glass

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        Haptics.impact(.rigid)
        SoundManager.shared.play("dodged")   // the parry clink: closest thing to glass
        rattle(from: touch.location(in: self), strength: 1)
    }

    /// Knock every body away from a point, the nearest ones hardest.
    func rattle(from point: CGPoint, strength: CGFloat) {
        for node in bodies.children {
            guard let body = node.physicsBody else { continue }
            let away = CGVector(dx: node.position.x - point.x, dy: node.position.y - point.y)
            let distance = max(30, hypot(away.dx, away.dy))
            let kick = strength * 420 * max(0.15, 1 - distance / 420)
            // Change the speed directly rather than apply a force, so a heavy
            // boss hops as lively as a slime. Always a little upward.
            body.velocity.dx += away.dx / distance * kick
            body.velocity.dy += abs(away.dy) / distance * kick + kick * 0.4
            body.angularVelocity += .random(in: -4...4) * strength
        }
    }

    // MARK: - Tilting the phone

    private func startTilt(in view: SKView) {
        // Reduce Motion asks apps not to move things because the phone moved.
        guard motion.isDeviceMotionAvailable, !UIAccessibility.isReduceMotionEnabled else { return }
        motion.deviceMotionUpdateInterval = 1.0 / 30
        // Ask for gravity as the bottle's view sees it, rather than as the
        // phone's body does. On an unfolded Duo those disagree: iOS calls the
        // wide inner screen "landscape" while the body is still upright, and
        // working it out from the orientation made everyone fall to the left.
        if #available(iOS 27.0, *) { motion.deviceMotionBody = view }
        // No handler: update() reads the latest value once a frame. The reading
        // is used on the spot and never stored or sent anywhere.
        motion.startDeviceMotionUpdates()
    }

    private func applyTilt() {
        #if DEBUG
        // -debugTilt <-1...1>: the simulator has no motion sensor, so pretend
        // the phone leans left (-1) or right (1).
        let fake = UserDefaults.standard.double(forKey: "debugTilt")
        if fake != 0 { return setGravity(Self.downhill(x: fake, y: -0.5, orientation: .portrait)) }
        #endif
        guard let gravity = motion.deviceMotion?.gravity,
              let orientation = view?.window?.windowScene?.effectiveGeometry.interfaceOrientation else { return }
        // From iOS 27 the reading already matches the screen (see startTilt),
        // so it needs no turning. Before that, there were no folding phones
        // and the orientation says all we need.
        if #available(iOS 27.0, *) {
            setGravity(Self.downhill(x: gravity.x, y: gravity.y, orientation: .portrait))
        } else {
            setGravity(Self.downhill(x: gravity.x, y: gravity.y, orientation: orientation))
        }
    }

    /// Turns the sensor's idea of "down", fixed to the phone's body, into the
    /// screen's (x right, y up), which depends on how the phone is turned.
    static func downhill(x: Double, y: Double, orientation: UIInterfaceOrientation) -> CGVector {
        let screen: CGVector = switch orientation {
        case .landscapeRight:     CGVector(dx: -y, dy: x)
        case .landscapeLeft:      CGVector(dx: y, dy: -x)
        case .portraitUpsideDown: CGVector(dx: -x, dy: -y)
        default:                  CGVector(dx: x, dy: y)
        }
        // Always pull at least a little toward the bottom. Lying flat on a
        // table the pile would otherwise float, and upside down it would pour
        // out of the neck.
        let pull = CGVector(dx: screen.dx, dy: min(screen.dy, -0.35))
        // Keep the direction but always at full strength. Reclined in your
        // hands, most of real gravity goes *through* the screen, and using
        // what's left made the bodies fall in slow motion.
        let strength = hypot(pull.dx, pull.dy)
        return CGVector(dx: pull.dx / strength, dy: pull.dy / strength)
    }

    private func setGravity(_ direction: CGVector) {
        let new = CGVector(dx: direction.dx * Self.pull, dy: direction.dy * Self.pull)
        let old = physicsWorld.gravity
        // Ignore the tremble of a hand, so a settled pile can fall asleep and
        // stop costing battery.
        guard hypot(new.dx - old.dx, new.dy - old.dy) > 0.35 else { return }
        physicsWorld.gravity = new
        // Bodies at rest are asleep and don't notice gravity changing.
        bodies.children.forEach { $0.physicsBody?.isResting = false }
    }
}
