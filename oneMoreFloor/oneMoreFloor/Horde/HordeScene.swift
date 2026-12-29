// HordeScene.swift
// Draws a horde. HordeFight decides everything that happens; this scene moves
// it forward each frame, puts a sprite where each enemy stands, and acts out the
// events it reports (swings, hits, deaths).
//
// HordeView can't read SpriteKit nodes, so the numbers it shows are copied into
// `HordeHUD`, and only when they change. SwiftUI would otherwise redraw 60 times
// a second.

import SpriteKit
import SwiftUI

// MARK: - What the HUD shows

@Observable
final class HordeHUD {
    var heroHp = 0
    var wave = 0
    var wavesHeld = 0
    /// Waiting outside, because the room is full.
    var atTheDoor = 0
    /// Until the next wave: 1 = just arrived, 0 = here it comes.
    var drum = 1.0
    /// Ability cooldown: 1 = just used, 0 = ready.
    var abilityCooldown = 0.0
    var heavyIncoming = false

    // Bumped to set off the red flash, the screen shake and the wave banner.
    var hurtTrigger = 0
    var shakeTrigger = 0
    var bannerTrigger = 0
    var bannerIsBoss = false
}

// MARK: - One enemy's sprites

private final class FoeSprite {
    let body: SKSpriteNode
    let bar: SKSpriteNode
    let barFill: SKSpriteNode
    let type: EnemyType
    var warning: SKLabelNode?

    static let barWidth: CGFloat = 26

    init(type: EnemyType, isBoss: Bool) {
        self.type = type
        body = SKSpriteNode(texture: buildFrames(type.idle).first)
        // A negative xScale turns it left, to face the hero.
        let scale: CGFloat = isBoss ? 2.3 : 1.9
        body.xScale = -scale
        body.yScale = scale

        // The bar sits beside the body, not inside it, or it would flip too.
        bar = SKSpriteNode(color: UIColor(white: 0.1, alpha: 0.8),
                           size: CGSize(width: Self.barWidth, height: 3))
        barFill = SKSpriteNode(color: UIColor(red: 0.9, green: 0.2, blue: 0.2, alpha: 1),
                               size: CGSize(width: Self.barWidth, height: 3))
        barFill.anchorPoint = CGPoint(x: 0, y: 0.5)
        barFill.position = CGPoint(x: -Self.barWidth / 2, y: 0)
        barFill.zPosition = 0.1
        bar.addChild(barFill)
        playIdle()
    }

    func playIdle() {
        body.run(.repeatForever(.animate(with: buildFrames(type.idle), timePerFrame: 0.12)), withKey: "anim")
    }

    func play(_ spec: AnimationSpec, timePerFrame: TimeInterval) {
        body.run(.sequence([.animate(with: buildFrames(spec), timePerFrame: timePerFrame),
                            .run { [weak self] in self?.playIdle() }]), withKey: "anim")
    }
}

// MARK: - The scene

final class HordeScene: SKScene {

    let fight: HordeFight
    let hud = HordeHUD()
    /// Something worth saving happened: a wave was held, or it's over.
    var onProgress: (() -> Void)?
    /// An enemy died: its kind, and whether it led the wave.
    var onKill: ((String, Bool) -> Void)?
    /// The horde is over, and the hero's fall (if any) has finished playing.
    var onFinished: ((HordeFight.Ending) -> Void)?

    private let heroClass: CharacterClass
    private let zoneID: String
    private let types: [String: EnemyType]

    // MARK: Layout model
    //
    // Same idea as CombatScene: the fight is drawn in a fixed space 250 wide,
    // inside `world`, which is scaled to fit the view. The scenery fills the
    // view outside it. That's why every device shows the same ten enemies.

    private let world = SKNode()
    private var backdrop: ParallaxBackdrop?
    private static let designWidth: CGFloat = 250
    private static let designFeetY: CGFloat = 26
    private static let floorBand: CGFloat = 0.28
    private static let maxWorldScale: CGFloat = 2.9
    private static let heroSpot = CGPoint(x: 45, y: 62)
    /// The crowd stands in three rows: back, middle, front.
    private static let rowY: [CGFloat] = [73, 62, 51]

    private var heroNode = SKSpriteNode()
    private var sprites: [Int: FoeSprite] = [:]
    private var lastUpdate: TimeInterval = 0
    private var isFinishing = false

    private let focusRing: SKShapeNode = {
        let ring = SKShapeNode(ellipseOf: CGSize(width: 30, height: 9))
        ring.strokeColor = UIColor(red: 1.0, green: 0.80, blue: 0.28, alpha: 0.95)
        ring.fillColor   = UIColor(red: 1.0, green: 0.80, blue: 0.28, alpha: 0.18)
        ring.lineWidth   = 1.5
        ring.isHidden    = true
        return ring
    }()

    init(fight: HordeFight, hero: CharacterClass, zoneID: String) {
        self.fight = fight
        self.heroClass = hero
        self.zoneID = zoneID
        let residents = (DungeonGame.zoneEnemyPools[zoneID] ?? []) + [DungeonGame.zoneBossEnemies[zoneID]].compactMap { $0 }
        types = Dictionary(residents.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        super.init(size: CGSize(width: 300, height: 160))
        scaleMode = .resizeFill
        backgroundColor = .clear
        hud.heroHp = fight.heroHp
    }

    required init?(coder: NSCoder) { fatalError() }

    // MARK: Setup

    override func didMove(to view: SKView) {
        view.backgroundColor = .clear
        // SwiftUI can show the same scene twice (a fold, for one). Build it once.
        guard backdrop == nil else { return }

        // Every sheet is cut up now. Doing it when an enemy first walks in would
        // drop frames right as the wave arrives.
        for type in types.values {
            ([type.idle, type.hurt, type.death] + type.attacks).forEach { _ = buildFrames($0) }
        }

        // Darker than a normal fight, with this many sprites in front of it.
        // floor: 1 is the level's ordinary hall. The boss room is for its boss.
        let backdrop = ParallaxBackdrop(zoneID: zoneID, floor: 1, brightness: 0.55)
        backdrop.zPosition = -10
        self.backdrop = backdrop
        addChild(backdrop)
        addChild(world)
        focusRing.zPosition = -1
        world.addChild(focusRing)

        heroNode.texture = buildFrames(heroClass.idle).first
        heroNode.size = heroNode.texture?.size() ?? .zero
        heroNode.setScale(2.2)
        heroNode.position = Self.heroSpot
        heroNode.zPosition = 2
        world.addChild(heroNode)
        playHeroIdle()
        layoutForSize()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        layoutForSize()
    }

    private func layoutForSize() {
        guard let backdrop, size.width > 0, size.height > 0 else { return }
        // On an open, sideways iPhone Duo the fight uses only the left half.
        let area = DuoDevice.fightArea(in: size)
        backdrop.layout(size: size, centerX: area.midX)
        let k = min(area.width / Self.designWidth, size.height / 130, Self.maxWorldScale)
        world.setScale(k)
        world.position = CGPoint(x: area.midX - Self.designWidth * k / 2,
                                 y: size.height * Self.floorBand * 0.45 - Self.designFeetY * k)
    }

    // MARK: Every frame

    override func update(_ currentTime: TimeInterval) {
        // Coming back from the background looks like one enormous frame. Capping
        // it means the horde waited for you.
        let dt = lastUpdate == 0 ? 0 : min(0.1, currentTime - lastUpdate)
        lastUpdate = currentTime

        #if DEBUG
        playItself(dt)
        #endif
        fight.step(dt)
        playEvents()
        placeFoes()
        refreshHUD()
    }

    #if DEBUG
    /// -debugHordeTaps <per second>: plays like someone tapping that fast, who
    /// uses the ability and dodges most heavies. For checking hordes and
    /// recording clips without wearing out a finger.
    private var untilDebugTap = 0.0
    private func playItself(_ dt: Double) {
        let taps = UserDefaults.standard.double(forKey: "debugHordeTaps")
        guard taps > 0 else { return }
        untilDebugTap -= dt
        if untilDebugTap <= 0 { untilDebugTap = 1 / taps; fight.tap() }
        fight.useAbility()
        // A human-looking dodge: late in the wind-up, not the instant it starts.
        if fight.foes.contains(where: { $0.windup > 0 && $0.windup < 0.3 }) { dodge() }
    }
    #endif

    private func placeFoes() {
        for foe in fight.foes {
            let sprite = sprites[foe.id] ?? addSprite(for: foe)
            let y = Self.rowY[foe.rank]
            // A small hop while walking. The enemies have no walking pictures.
            let hop = foe.isWalking ? abs(sin(foe.x * 0.35)) * 2.5 : 0
            sprite.body.position = CGPoint(x: foe.x, y: y + hop)
            sprite.bar.position = CGPoint(x: foe.x, y: y + (foe.isBoss ? 28 : 23))
            sprite.barFill.size.width = FoeSprite.barWidth * CGFloat(foe.hp) / CGFloat(foe.maxHp)
            sprite.warning?.position = CGPoint(x: foe.x, y: y + 29)

            // The ones who can't reach you yet are dimmed, so it's clear who's
            // hitting you. Only those in reach wind up, so red never fights this.
            if foe.windup == 0 {
                sprite.body.color = .black
                sprite.body.colorBlendFactor = foe.spot < HordeKnobs.attackers ? 0 : 0.35
            }
        }
        if let focus = fight.focus {
            focusRing.isHidden = false
            focusRing.position = CGPoint(x: focus.x, y: Self.rowY[focus.rank] - 24)
        } else {
            focusRing.isHidden = true
        }
    }

    private func addSprite(for foe: HordeFoe) -> FoeSprite {
        let sprite = FoeSprite(type: types[foe.kind] ?? .skeleton, isBoss: foe.isBoss)
        // Front row over back row, and everyone's health bar over everyone.
        // Each gets its own depth, or overlapping sprites could flicker.
        sprite.body.zPosition = CGFloat(foe.rank) * 2 + 1 + CGFloat(foe.id % 20) * 0.02
        sprite.bar.zPosition = 10
        world.addChild(sprite.body)
        world.addChild(sprite.bar)
        sprites[foe.id] = sprite
        return sprite
    }

    /// Assigning an @Observable value redraws SwiftUI even if it's the same
    /// number, so each one is compared first.
    private func refreshHUD() {
        func set<T: Equatable>(_ path: ReferenceWritableKeyPath<HordeHUD, T>, _ value: T) {
            if hud[keyPath: path] != value { hud[keyPath: path] = value }
        }
        // Bars move in 2% steps, which is as fine as anyone can see.
        func stepped(_ fraction: Double) -> Double { (min(1, max(0, fraction)) * 50).rounded(.up) / 50 }
        set(\.heroHp, fight.heroHp)
        set(\.wave, fight.wave)
        set(\.wavesHeld, fight.wavesHeld)
        set(\.atTheDoor, fight.door.count)
        set(\.drum, stepped(fight.drum / HordeKnobs.drum))
        set(\.heavyIncoming, fight.isHeavyComing)
        let cooldown = stepped(fight.abilityRemaining / max(0.1, fight.hero.abilityCooldown))
        if hud.abilityCooldown > 0 && cooldown == 0 { SoundManager.shared.play("ability_ready") }
        set(\.abilityCooldown, cooldown)
    }

    // MARK: Acting out what happened

    private func playEvents() {
        for event in fight.takeEvents() {
            switch event {
            case .waveArrived(_, let boss):
                hud.bannerIsBoss = boss
                hud.bannerTrigger += 1
                SoundManager.shared.play("boss_arrives")
                if boss { hud.shakeTrigger += 1; Haptics.notify(.warning) } else { Haptics.impact(.heavy) }
            case .waveHeld:
                floatText("WAVE HELD", at: CGPoint(x: 150, y: 104), color: .hordeGreen, size: 15)
                Haptics.notify(.success)
                onProgress?()
            case .roomCleared(let healed), .healed(let healed):
                floatText("+\(healed)", at: CGPoint(x: 44, y: 86), color: .hordeGreen, size: 15)
                SoundManager.shared.play("heal")
            case .heroSwung:
                playHero(heroClass.attacks.randomElement(), timePerFrame: 0.09)
                SoundManager.shared.play("swing")
            case .foeHit(let foe, let damage, let crit):
                showHit(foe, damage: damage, crit: crit)
            case .foeDied(let foe):
                showDeath(of: foe)
                onKill?(foe.kind, foe.isBoss)
            case .foeSwung(let foe):
                calmDown(foe)
                if let sprite = sprites[foe.id], let attack = sprite.type.attacks.randomElement() {
                    sprite.play(attack, timePerFrame: 0.09)
                }
            case .windup(let foe):
                warn(foe)
            case .heroHurt(let damage, let heavy):
                floatText(heavy ? "-\(damage)!" : "-\(damage)", at: CGPoint(x: 44, y: 80),
                          color: .hordeRed, size: heavy ? 18 : 12)
                SoundManager.shared.play("hero_hurt")
                hud.hurtTrigger += 1
                if heavy { hud.shakeTrigger += 1; Haptics.impact(.heavy) }
            case .dodged(let heavy):
                floatText(heavy ? "DODGED!" : "MISS", at: CGPoint(x: 44, y: 88), color: .hordeBlue, size: heavy ? 15 : 11)
                if heavy { SoundManager.shared.play("dodged"); Haptics.notify(.success) }
            case .abilityUsed:
                showAbility()
            case .ended(let ending):
                finish(ending)
            }
        }
        if fight.guardRemaining == 0 { heroNode.colorBlendFactor = 0 }
    }

    private func showHit(_ foe: HordeFoe, damage: Int, crit: Bool) {
        guard let sprite = sprites[foe.id] else { return }
        floatText(crit ? "\(damage)!" : "\(damage)", at: CGPoint(x: foe.x + 4, y: Self.rowY[foe.rank] + 18),
                  color: crit ? .hordeGold : .hordeOrange, size: crit ? 16 : 11)
        // A winding-up enemy keeps its pose, or the "!" would look cancelled.
        if foe.hp > 0, foe.windup == 0 { sprite.play(sprite.type.hurt, timePerFrame: 0.09) }
        SoundManager.shared.play(crit ? "crit" : "enemy_hit")
        if crit { hud.shakeTrigger += 1; Haptics.impact(.medium) }
    }

    private func showDeath(of foe: HordeFoe) {
        calmDown(foe)
        guard let sprite = sprites.removeValue(forKey: foe.id) else { return }
        sprite.bar.removeFromParent()
        SoundManager.shared.play("enemy_death")
        // Fallen enemies drop behind the living and fade before the next wave.
        sprite.body.zPosition = 0
        sprite.body.run(.sequence([.animate(with: buildFrames(sprite.type.death), timePerFrame: 0.1),
                                   .fadeOut(withDuration: 0.3), .removeFromParent()]), withKey: "anim")
    }

    /// The red "!" and flashing: a heavy is coming, so press DODGE.
    private func warn(_ foe: HordeFoe) {
        guard let sprite = sprites[foe.id] else { return }
        let mark = SKLabelNode(text: "!")
        mark.fontName = "AvenirNext-Heavy"
        mark.fontSize = 24
        mark.fontColor = .hordeRed
        mark.zPosition = 25
        mark.position = CGPoint(x: foe.x, y: Self.rowY[foe.rank] + 29)
        mark.run(.repeatForever(.sequence([.scale(to: 1.35, duration: 0.15), .scale(to: 1, duration: 0.15)])))
        world.addChild(mark)
        sprite.warning = mark
        sprite.body.color = .red
        sprite.body.run(.repeatForever(.sequence([.colorize(withColorBlendFactor: 0.6, duration: 0.15),
                                                  .colorize(withColorBlendFactor: 0, duration: 0.15)])), withKey: "windup")
        SoundManager.shared.play("heavy_windup")
        Haptics.impact(.rigid)
    }

    private func calmDown(_ foe: HordeFoe) {
        guard let sprite = sprites[foe.id] else { return }
        sprite.warning?.removeFromParent()
        sprite.warning = nil
        sprite.body.removeAction(forKey: "windup")
        sprite.body.colorBlendFactor = 0
    }

    private func showAbility() {
        let isGuard: Bool
        if case .guardUp = heroClass.signatureAbility.effect { isGuard = true } else { isGuard = false }
        floatText(heroClass.signatureAbility.name.uppercased(), at: CGPoint(x: 72, y: 106),
                  color: isGuard ? .hordeBlue : .hordeGold, size: 14)
        if isGuard {
            heroNode.color = .hordeBlue
            heroNode.colorBlendFactor = 0.45
        }
    }

    private func finish(_ ending: HordeFight.Ending) {
        guard !isFinishing else { return }
        isFinishing = true
        onProgress?()   // saved now, so quitting during the fall changes nothing
        guard ending == .overrun else { onFinished?(.left); return }
        SoundManager.shared.play("8_bit_defeated")
        Haptics.notify(.error)
        heroNode.run(.animate(with: buildFrames(heroClass.death), timePerFrame: 0.15), withKey: "anim")
        run(.sequence([.wait(forDuration: 1.8), .run { [weak self] in self?.onFinished?(.overrun) }]))
    }

    // MARK: Hero animations

    private func playHeroIdle() {
        heroNode.run(.repeatForever(.animate(with: buildFrames(heroClass.idle), timePerFrame: 0.12)), withKey: "anim")
    }

    private func playHero(_ spec: AnimationSpec?, timePerFrame: TimeInterval) {
        guard let spec, !isFinishing else { return }
        heroNode.run(.sequence([.animate(with: buildFrames(spec), timePerFrame: timePerFrame),
                                .run { [weak self] in self?.playHeroIdle() }]), withKey: "anim")
    }

    // MARK: Player input

    /// `point` is where the finger landed, in SwiftUI's top-left coordinates.
    func tap(at point: CGPoint) {
        let spot = world.convert(CGPoint(x: point.x, y: size.height - point.y), from: self)
        func distance(_ foe: HordeFoe) -> CGFloat { hypot(CGFloat(foe.x) - spot.x, Self.rowY[foe.rank] - spot.y) }
        let nearest = fight.foes.min { distance($0) < distance($1) }
        fight.tap(nearest.flatMap { distance($0) < 24 ? $0 : nil })
    }

    func dodge() {
        guard fight.dodge() else { return }
        SoundManager.shared.play("dodge")
        // A quick hop back, see-through while nothing can land.
        heroNode.run(.sequence([
            .group([.move(to: CGPoint(x: Self.heroSpot.x - 14, y: Self.heroSpot.y + 4), duration: 0.1),
                    .fadeAlpha(to: 0.55, duration: 0.1)]),
            .wait(forDuration: HordeKnobs.dodgeWindow - 0.1),
            .group([.move(to: Self.heroSpot, duration: 0.15), .fadeAlpha(to: 1, duration: 0.15)]),
        ]), withKey: "dodge")
    }

    // MARK: Floating numbers

    private func floatText(_ text: String, at base: CGPoint, color: UIColor, size: CGFloat) {
        let font = UIFont(name: "AvenirNext-Heavy", size: size) ?? .boldSystemFont(ofSize: size)
        let label = SKLabelNode(attributedText: NSAttributedString(string: text, attributes: [
            .font: font, .foregroundColor: color, .strokeColor: UIColor.black, .strokeWidth: -5.0,
        ]))
        label.position = base
        label.zPosition = 20
        world.addChild(label)
        label.run(.sequence([.group([.moveBy(x: 0, y: 26, duration: 0.7),
                                     .sequence([.wait(forDuration: 0.25), .fadeOut(withDuration: 0.45)])]),
                             .removeFromParent()]))
    }
}

private extension UIColor {
    static let hordeRed    = UIColor(red: 1.0, green: 0.28, blue: 0.28, alpha: 1)
    static let hordeOrange = UIColor(red: 1.0, green: 0.60, blue: 0.15, alpha: 1)
    static let hordeGold   = UIColor(red: 1.0, green: 0.88, blue: 0.12, alpha: 1)
    static let hordeGreen  = UIColor(red: 0.30, green: 0.90, blue: 0.40, alpha: 1)
    static let hordeBlue   = UIColor(red: 0.45, green: 0.85, blue: 1.0, alpha: 1)
}
