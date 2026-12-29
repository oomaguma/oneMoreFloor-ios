// WaitingEnemy.swift
// The next enemy in line, standing across the room and watching the fight.
// Only an unfolded iPhone Duo held sideways has the room for it.
//
// It takes the fight personally. When the hero gets hit it's thrilled: it hops,
// swings at the air and talks big. When the hero lands a hit it shakes, sweats
// and starts making excuses. Then the hero walks over, and it's their turn.
//
// It lives inside CombatScene's `world`, so it shares the fighters' scale and
// their floor. Like the scene, it knows nothing about the game: it's told who
// to be, and which way the hits are going.

import SpriteKit
import SwiftUI
import UIKit

final class WaitingEnemy: SKNode {

    // MARK: - State

    enum Mood { case hyped, scared }

    /// How long a mood holds before a hit the other way can change it. Hero and
    /// enemy trade a hit every turn, so without this it would flip every second.
    private static let holdTime: TimeInterval = 2.2
    /// After this long in one mood, another hit the same way gets a new line.
    private static let repeatTime: TimeInterval = 4.5
    /// Same size as the fighters (see CombatScene).
    private static let spriteScale: CGFloat = 2.5

    private var enemy: EnemyType?
    private var mood: Mood?
    private var moodSince: TimeInterval = 0
    /// Which kind of hit it reacts to first. A coin toss for every enemy:
    /// the hero always strikes first, so otherwise they'd all start out scared.
    private var firstMood: Mood = .hyped
    /// It let one hit of the other kind go by. It won't let a second: a hero who
    /// dodges everything would otherwise never get a reaction.
    private var letOnePass = false
    private var lastLine = ""

    // MARK: - Pieces

    private let sprite = SKSpriteNode()
    private let sweat  = SKNode()
    /// The words. They're drawn at screen size, whatever the world's scale is.
    private let plate  = SKNode()
    private let bubble = SKNode()

    /// Where the top of the enemy's head is, above this node's position.
    private var headHeight: CGFloat = 0
    /// Points per world unit, set by CombatScene's layout.
    private var worldScale: CGFloat = 1

    override init() {
        super.init()
        addChild(sprite)
        addChild(sweat)
        addChild(plate)
        addChild(bubble)
        bubble.zPosition = 30   // over the damage numbers
        bubble.alpha = 0
    }

    required init?(coder: NSCoder) { fatalError() }

    /// Settings > Accessibility > Motion: no hopping, shaking or dripping.
    /// The bubble and its color still tell the story.
    private var holdsStill: Bool { UIAccessibility.isReduceMotionEnabled }

    // MARK: - Who's waiting

    /// Puts someone new in the waiting spot. With no enemy (a boss floor) only
    /// the plate shows, naming the level that comes next.
    func show(_ enemy: EnemyType?, label: String, isBoss: Bool) {
        self.enemy = enemy
        calmDown()
        bubble.removeAllActions()
        bubble.alpha = 0
        firstMood = Bool.random() ? .hyped : .scared
        letOnePass = false
        buildPlate(label, isBoss: isBoss)

        sprite.removeAllActions()
        sprite.position = .zero
        sprite.isHidden = enemy == nil
        guard let enemy, let first = buildFrames(enemy.idle).first else { return }
        sprite.texture = first
        sprite.size    = first.size()
        sprite.xScale  = -Self.spriteScale   // facing left, toward the fight
        sprite.yScale  = Self.spriteScale
        playIdle()

        // Everyone's drawing sits differently in its 100-pixel frame (jellies
        // float, bosses are tall), so measure where this one's head really is.
        // The measuring picture has a few screen pixels per art pixel, so divide
        // that back out.
        let frame  = first.cgImage()
        let detail = CGFloat(frame.height) / first.size().height
        let top    = (SpriteFrames.visibleBox(of: frame)?.minY ?? 30 * detail) / detail
        headHeight = (first.size().height / 2 - top) * Self.spriteScale
        placeWords()
    }

    func setWorldScale(_ scale: CGFloat) {
        worldScale = scale
        plate.setScale(1 / scale)
        bubble.setScale(1 / scale)
        placeWords()
    }

    private func placeWords() {
        plate.position  = CGPoint(x: 0, y: -17 - 24 / worldScale)
        bubble.position = CGPoint(x: 0, y: headHeight + 16 / worldScale)
    }

    // MARK: - Watching the fight

    /// A hit landed: `.hyped` if the hero took it, `.scared` if the hero dealt it.
    func react(_ hit: Mood) {
        guard enemy != nil, !isHidden else { return }
        let now = CACurrentMediaTime()
        if let mood {
            let held = now - moodSince
            guard held >= (hit == mood ? Self.repeatTime : Self.holdTime) else { return }
        } else {
            guard hit == firstMood || letOnePass else { letOnePass = true; return }
        }
        feel(hit)
    }

    /// The hero is down. Nobody waits their turn to enjoy that.
    func gloat() {
        guard enemy != nil, !isHidden else { return }
        feel(.hyped)
    }

    /// Back to standing around. Called when the fight is won, so the enemy is on
    /// its own two feet by the time the hero starts walking over. The bubble
    /// stays: quick fights would otherwise cut it off before anyone could read it.
    func calmDown() {
        mood = nil
        sprite.removeAction(forKey: "mood")
        sprite.run(.move(to: .zero, duration: 0.12), withKey: "settle")
        sweat.removeAllChildren()
    }

    /// The plate would slide across the room with its owner, so it's hidden
    /// until they've stopped.
    func hidePlate() {
        plate.removeAllActions()
        plate.alpha = 0
    }
    func revealPlate() { plate.run(.fadeIn(withDuration: 0.25)) }

    // MARK: - Moods

    private func feel(_ new: Mood) {
        mood = new
        moodSince = CACurrentMediaTime()
        speak()

        sprite.removeAction(forKey: "settle")
        sprite.removeAction(forKey: "mood")
        sprite.position = .zero
        sweat.removeAllChildren()

        switch new {
        case .hyped:
            // One swing at thin air, to show the hero what's coming.
            if let swing = enemy?.attacks.randomElement() {
                sprite.run(.sequence([.animate(with: buildFrames(swing), timePerFrame: 0.10),
                                      .run { [weak self] in self?.playIdle() }]), withKey: "anim")
            }
            guard !holdsStill else { return }
            // Bouncing on the spot. abs(sin) lands sharply and floats at the top.
            sprite.run(.repeatForever(.customAction(withDuration: 0.45) { node, time in
                node.position.y = 6 * abs(sin(.pi * time / 0.45))
            }), withKey: "mood")
        case .scared:
            guard !holdsStill else { return }
            // Half a step back, then shaking.
            sprite.position.x = 7
            sprite.run(.repeatForever(.sequence([.moveBy(x: 1.6, y: 0, duration: 0.05),
                                                 .moveBy(x: -1.6, y: 0, duration: 0.05)])), withKey: "mood")
            addSweat()
        }
    }

    private func playIdle() {
        guard let enemy else { return }
        sprite.run(.repeatForever(.animate(with: buildFrames(enemy.idle), timePerFrame: 0.12)), withKey: "anim")
    }

    /// Three drops that take turns flying off the forehead.
    private func addSweat() {
        for i in 0..<3 {
            // One art pixel wide and two tall, so they match the sprite.
            let drop = SKSpriteNode(color: UIColor(Theme.Palette.frost), size: CGSize(width: 2.5, height: 5))
            let start = CGPoint(x: CGFloat(i - 1) * 20, y: headHeight - 6)
            drop.alpha = 0
            drop.run(.sequence([
                .wait(forDuration: Double(i) * 0.3),
                .repeatForever(.sequence([
                    .run { drop.position = start; drop.alpha = 1 },
                    .group([.moveBy(x: CGFloat(i - 1) * 6, y: 14, duration: 0.9), .fadeOut(withDuration: 0.9)]),
                ])),
            ]))
            sweat.addChild(drop)
        }
    }

    // MARK: - Words

    private func speak() {
        guard let enemy, let mood, let lines = NextEnemyDialog.lines[enemy.id] else { return }
        let choices = (mood == .hyped ? lines.hyped : lines.scared).filter { $0 != lastLine }
        guard let line = choices.randomElement() else { return }
        lastLine = line
        buildBubble(line, mood: mood)
        bubble.removeAllActions()
        bubble.run(.sequence([.fadeIn(withDuration: 0.1),
                              .wait(forDuration: 2.0),
                              .fadeOut(withDuration: 0.2)]))
    }

    /// A square-cornered comic bubble: yellow for big talk, pale blue for fear.
    private func buildBubble(_ line: String, mood: Mood) {
        bubble.removeAllChildren()
        let ink  = UIColor(Theme.Palette.stone)
        let fill = UIColor(mood == .hyped ? Theme.Palette.gold : Theme.Palette.frost.mix(with: .white, by: 0.65))

        let text = SKLabelNode()
        text.numberOfLines = 0
        text.preferredMaxLayoutWidth = 240
        let centered = NSMutableParagraphStyle()
        centered.alignment = .center
        text.attributedText = NSAttributedString(string: line, attributes: [
            .font: Self.pixelFont(23), .foregroundColor: ink, .paragraphStyle: centered,
        ])
        text.verticalAlignmentMode = .bottom
        text.position = CGPoint(x: 0, y: 18)
        text.zPosition = 2

        // The box and its tail are one outline, so no seam shows between them.
        // The tail's tip is this node's origin, right above the enemy's head.
        let w = text.frame.width / 2 + 13, top = text.frame.maxY + 9
        let outline = CGMutablePath()
        outline.addLines(between: [CGPoint(x: 0, y: 0), CGPoint(x: 9, y: 10), CGPoint(x: w, y: 10),
                                   CGPoint(x: w, y: top), CGPoint(x: -w, y: top), CGPoint(x: -w, y: 10),
                                   CGPoint(x: -9, y: 10)])
        outline.closeSubpath()
        let box = SKShapeNode(path: outline)
        box.fillColor   = fill
        box.strokeColor = ink
        box.lineWidth   = 3
        box.zPosition   = 1

        bubble.addChild(box)
        bubble.addChild(text)
    }

    /// "NEXT REEF CRAB" under the feet. A boss gets a red "NEXT BOSS".
    private func buildPlate(_ label: String, isBoss: Bool) {
        plate.removeAllChildren()
        func words(_ shadow: Bool) -> SKLabelNode {
            let color = { (c: Color) in shadow ? UIColor.black : UIColor(c) }
            let text = NSMutableAttributedString(string: isBoss ? "NEXT BOSS  " : "NEXT  ", attributes: [
                .font: Self.pixelFont(17),
                .foregroundColor: color(isBoss ? Theme.Palette.blood : Theme.Palette.gold),
            ])
            text.append(NSAttributedString(string: label.uppercased(), attributes: [
                .font: Self.pixelFont(22), .foregroundColor: color(Theme.Palette.parchment),
            ]))
            let node = SKLabelNode()
            node.attributedText = text
            node.verticalAlignmentMode = .baseline
            return node
        }
        // The same hard drop shadow the rest of the HUD's pixel text has.
        let shadow = words(true)
        shadow.position.y = -2
        let front = words(false)
        front.zPosition = 1
        plate.addChild(shadow)
        plate.addChild(front)
    }

    private static func pixelFont(_ size: CGFloat) -> UIFont {
        UIFont(name: Theme.pixelFontName, size: size) ?? .boldSystemFont(ofSize: size)
    }
}
