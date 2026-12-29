import SpriteKit

// Shared SKView used only to rasterize atlas-backed textures into plain textures,
// which is required because SKTexture(rect:in:) gives wrong dimensions when
// the source texture is backed by a compiled .atlasc file.
// Internal (not private) so HordeScene.swift can share the same baker and helper.
let _sheetBaker = SKView()

/// Frames already built, keyed by sheet name, frame count and outfit. Building is the
/// expensive part (an offscreen render of the whole sheet), and profiling
/// showed it running on every enemy spawn — every floor, and every horde
/// enemy — for sheets that never change. Now each sheet is built once per
/// launch and reused. Main thread only, like the scenes that call it.
private struct FrameKey: Hashable { let sheet: String; let frameCount: Int; let look: HeroLook? }
private var _frameCache: [FrameKey: [SKTexture]] = [:]

func buildFrames(_ spec: AnimationSpec) -> [SKTexture] {
    let key = FrameKey(sheet: spec.imageName, frameCount: spec.frameCount, look: spec.look)
    if let cached = _frameCache[key] { return cached }
    let frames = renderFrames(spec)
    _frameCache[key] = frames
    return frames
}

/// True once a sheet has been built, so asking for it costs nothing.
func framesAreReady(_ spec: AnimationSpec) -> Bool {
    _frameCache[FrameKey(sheet: spec.imageName, frameCount: spec.frameCount, look: spec.look)] != nil
}

/// The whole sheet, straight from its atlas.
private func rawSheet(_ spec: AnimationSpec) -> SKTexture {
    // Compiled .atlasc stores texture names with %20 for spaces; encode before lookup.
    SKTexture(imageNamed: spec.imageName.replacingOccurrences(of: " ", with: "%20"))
}

/// Forgets the frames of every outfit but this one. A hero changes gear all
/// through a run and there are 25 outfits, so keeping them all would pile up
/// memory for pictures that may never be needed again.
func forgetOutfits(except look: HeroLook?) {
    _frameCache = _frameCache.filter { $0.key.look == nil || $0.key.look == look }
}

/// The uncached work: render the atlas-backed sheet into a plain texture and
/// slice it into `frameCount` equal frames.
private func renderFrames(_ spec: AnimationSpec) -> [SKTexture] {
    let raw = rawSheet(spec)
    raw.filteringMode = .nearest

    // Rasterize to a plain (non-atlas) texture so SKTexture(rect:in:) works correctly.
    // Enemy sheets are one row. A hero's has a row per outfit: it goes in twice,
    // slid up or down so the armor's row and then the weapon's row line up with
    // the strip we keep. The crop throws the other rows away.
    let rows  = spec.look == nil ? 1 : HeroLook.rowCount
    let strip = CGRect(x: 0, y: 0, width: raw.size().width, height: raw.size().height / CGFloat(rows))
    let node  = SKNode()
    for row in spec.look.map({ [$0.armorRow, $0.weaponRow] }) ?? [0] {
        let layer = SKSpriteNode(texture: raw)
        layer.anchorPoint = .zero
        // Rows count from the top of the sheet, SpriteKit's y from the bottom.
        layer.position = CGPoint(x: 0, y: -CGFloat(rows - 1 - row) * strip.height)
        layer.zPosition = CGFloat(row)          // weapons are the later rows, so they go on top
        node.addChild(layer)
    }
    _sheetBaker.frame = strip
    let sheet = _sheetBaker.texture(from: node, crop: strip) ?? raw
    sheet.filteringMode = .nearest

    let w = 1.0 / CGFloat(spec.frameCount)
    return (0..<spec.frameCount).map { i in
        let t = SKTexture(rect: CGRect(x: CGFloat(i) * w, y: 0, width: w, height: 1), in: sheet)
        t.filteringMode = .nearest
        return t
    }
}

// MARK: - Combat Scene

class CombatScene: SKScene {

    // MARK: Layout model
    //
    // The fight is authored in a fixed 200×200 "design space" (hero at x 50,
    // enemy at x 150, feet around y 35). All gameplay nodes — sprites,
    // projectiles, floating numbers — live inside `world`, which is scaled
    // and positioned to fit whatever size the SpriteView gives us. The zone
    // backdrop sits *outside* `world` and simply fills the view.
    //
    // Why: the glow-up made the arena full-bleed and tall. With the old fixed
    // 200×200 scene + `.aspectFill`, a tall view zoomed in until the fighters
    // were cropped off the edges. Now the fighters always fit the width.

    private let world = SKNode()
    private static let designWidth: CGFloat = 200
    private static let designFeetY: CGFloat = 35      // where sprite feet land in design space
    private static let floorBand:   CGFloat = 0.28    // backdrop floor = bottom 28% of each bg image
    /// The biggest `world` may scale. iPhones sit around 2.2 and never reach
    /// it; on iPad the fight stops at ~1.6× phone size, centered, instead of
    /// growing with the screen width.
    private static let maxWorldScale: CGFloat = 3.6

    private var backdrop: ParallaxBackdrop!
    private var heroNode: SKSpriteNode!
    private var enemyNode: SKSpriteNode!
    /// The next enemy, watching from across the room. Hidden unless this is an
    /// unfolded iPhone Duo held sideways.
    private let waiting = WaitingEnemy()
    private var nextEnemy: (type: EnemyType?, label: String, isBoss: Bool)?
    private var showsNextEnemy: Bool { DuoDevice.showsNextEnemy(in: size) }

    /// Where the enemy fights, and where the next one waits: exactly one window
    /// apart (layoutForSize), so walking there carries it into the right spot.
    private static let enemyX: CGFloat = 150
    private var waitingX: CGFloat = 0

    private(set) var currentZoneID: String
    /// The floor the scenery is showing.
    private(set) var currentFloor: Int

    private var isReady             = false
    private var isHeroDeathPlaying  = false
    private var isEnemyDeathPlaying = false

    // A boss's death (Battle/BossDeath.swift): the dark behind the fighters,
    // and what's left of the boss while it comes apart.
    private let veil = SKSpriteNode(color: .black, size: CGSize(width: 1, height: 1))
    private var remains: BossRemains?
    /// The boss's gold, held back until the body is out of the way.
    private var bossGold: Int?
    private var bossFarewell = BossFarewell.dust
    private var isBossDying: Bool { action(forKey: "bossDeath") != nil }
    /// How far to lift a number off a dying boss. In slow motion it hangs there
    /// long enough to hide the very thing everyone is watching.
    private var numberLift: CGFloat { isBossDying ? 40 : 0 }

    // Incremented each time a new enemy spawns; delayed closures capture the value
    // at dispatch time and bail out if it no longer matches (stale callback guard).
    private var enemyGeneration = 0

    // Seconds between the hero beginning an attack and the hit visually landing.
    private var heroHitDelay: TimeInterval {
        heroProjectileTexture != nil ? 0.63 : 0.30
    }

    private var heroIdleFrames:      [SKTexture]   = []
    private var heroAttackFrameSets: [[SKTexture]]  = []
    private var heroHurtFrames:      [SKTexture]   = []
    private var heroDeathFrames:     [SKTexture]   = []
    private var heroBlockFrames:     [SKTexture]   = []
    private var heroHealFrames:      [SKTexture]   = []

    private var enemyIdleFrames:      [SKTexture]  = []
    private var enemyAttackFrameSets: [[SKTexture]] = []
    private var enemyHurtFrames:      [SKTexture]  = []
    private var enemyDeathFrames:     [SKTexture]  = []

    private var heroProjectileTexture:  SKTexture?
    private var enemyProjectileTexture: SKTexture?

    private var heroClass: CharacterClass
    private var currentEnemy: EnemyType

    init(hero: CharacterClass, initialEnemy: EnemyType, initialZoneID: String = "entrance", initialFloor: Int = 1) {
        heroClass     = hero
        currentEnemy  = initialEnemy
        currentZoneID = initialZoneID
        currentFloor  = initialFloor
        super.init(size: CGSize(width: 200, height: 200))
        // resizeFill: the scene's size tracks the view's size in points, and
        // `layoutForSize()` places everything to match.
        scaleMode       = .resizeFill
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) { fatalError() }

    override func didMove(to view: SKView) {
        view.backgroundColor = .clear

        // The zone's scenery fills the whole view behind the fight, dimmed so
        // the character sprites stand out against it. Sized in layoutForSize().
        backdrop = ParallaxBackdrop(zoneID: currentZoneID, floor: currentFloor, brightness: 0.6)
        backdrop.zPosition = -10
        addChild(backdrop)
        addChild(world)
        // Between the scenery and the fighters, and see-through until a boss dies.
        veil.removeFromParent()
        veil.zPosition = -1
        veil.alpha     = 0
        addChild(veil)

        loadHeroFrames()
        heroNode = SKSpriteNode(texture: heroIdleFrames.first)
        heroNode.setScale(2.5)
        heroNode.position = CGPoint(x: 50, y: 76)
        world.addChild(heroNode)

        loadEnemyFrames(currentEnemy)
        enemyNode = SKSpriteNode(texture: enemyIdleFrames.first)
        enemyNode.setScale(2.5)
        enemyNode.position = CGPoint(x: Self.enemyX, y: 76)
        enemyNode.xScale   = -2.5
        world.addChild(enemyNode)
        waiting.removeFromParent()
        waiting.isHidden = true
        world.addChild(waiting)

        isReady = true
        layoutForSize()
        playHeroIdle()
        playEnemyIdle()
    }

    // MARK: - Frame loading

    // MARK: - Layout

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        layoutForSize()
    }

    /// Fits the design space to the current view size:
    ///  1. The backdrop fills the view, with a window centered on the fight.
    ///  2. `world` scales so the 200-wide fight spans the screen width — capped
    ///     on short/wide views (iPad, landscape) so sprites never get huge.
    ///  3. `world` shifts vertically so sprite feet stand inside the
    ///     backdrop's floor band instead of floating on the wall.
    private func layoutForSize() {
        guard isReady, size.width > 0, size.height > 0 else { return }
        veil.size     = size
        veil.position = CGPoint(x: size.width / 2, y: size.height / 2)

        // 2. World scale.
        // Capped by maxWorldScale too: a portrait iPad is tall, so the height
        // cap never kicks in there, and scaling to the width alone made the
        // sprites 5×+ — giants that dwarfed the HUD. An iPhone is ~2.2×.
        let fight = DuoDevice.fightArea(in: size)
        if showsNextEnemy {
            layoutWithNextEnemy(fight: fight)
            return
        }
        waiting.isHidden = true
        // 1. Backdrop. It repeats sideways, so any width is covered.
        backdrop.layout(size: size, centerX: fight.midX)
        let k = min(fight.width / Self.designWidth, size.height / 170, Self.maxWorldScale)
        world.setScale(k)

        // 3. Feet a bit under halfway up the floor band.
        let feetY = size.height * Self.floorBand * 0.45
        // Where the HUD is compact there's little height to spare, so the fighters
        // stand nearer the front of the floor, just above their health bars.
        // (24 design points is the gap most sprites leave under their feet.)
        //
        // An iPhone SE is short on height too, more so with a row of Holy Vials
        // under the fight: the greed gauge and health bars came down over the
        // hero's face. There the fighters step forward bit by bit as the arena
        // gets shorter, so using up the last vial never makes them jump. Every
        // taller phone's arena is over 500 points, where this is 0.
        let short = min(1, max(0, (500 - size.height) / 70))
        let lowered: CGFloat = DuoDevice.needsCompactHUD(in: size) ? 24 : 24 * short
        world.position = CGPoint(x: fight.midX - Self.designWidth * k / 2,
                                 y: feetY - (Self.designFeetY + lowered) * k)
    }

    /// The open, sideways Duo: the fight on the left, the next enemy on the right.
    ///
    /// The scenery is zoomed in until one window is as wide as the gap between
    /// the two enemies. Its extra height is cropped, mostly off the top, where
    /// the HUD's shadow hides it anyway.
    private func layoutWithNextEnemy(fight: CGRect) {
        // Two points per world unit on today's 951-point screen.
        let k = fight.width / 237.75
        let artScale = k * 1.25
        let feetY = size.height * 0.2125
        // The fighters' feet belong on the floor's 55th row from the bottom.
        backdrop.layout(size: size, centerX: fight.midX, artScale: artScale, sunkBy: 55 * artScale - feetY)

        world.setScale(k)
        // (24 design points is the gap most sprites leave under their feet.)
        world.position = CGPoint(x: fight.midX - 107 * k, y: feetY - (Self.designFeetY + 24) * k)

        waitingX = Self.enemyX + backdrop.windowWidth(atHeight: feetY) / k
        waiting.position = CGPoint(x: waitingX, y: 76)
        waiting.setWorldScale(k)
        // Just unfolded, or just launched: bring in whoever's next.
        if waiting.isHidden {
            waiting.isHidden = false
            showNextEnemy()
        }
    }

    private func frames(_ spec: AnimationSpec) -> [SKTexture] { buildFrames(spec) }

    private func loadHeroFrames() {
        heroIdleFrames         = frames(heroClass.idle)
        heroAttackFrameSets    = heroClass.attacks.map { frames($0) }
        heroHurtFrames         = frames(heroClass.hurt)
        heroDeathFrames        = frames(heroClass.death)
        heroBlockFrames        = heroClass.block.map { frames($0) } ?? []
        heroHealFrames         = heroClass.heal.map  { frames($0) } ?? []
        heroProjectileTexture  = heroClass.projectile.map {
            buildFrames(AnimationSpec(imageName: $0, frameCount: 1)).first!
        }
    }

    private func loadEnemyFrames(_ enemy: EnemyType) {
        enemyIdleFrames         = frames(enemy.idle)
        enemyAttackFrameSets    = enemy.attacks.map { frames($0) }
        enemyHurtFrames         = frames(enemy.hurt)
        enemyDeathFrames        = frames(enemy.death)
        enemyProjectileTexture  = enemy.projectile.map {
            buildFrames(AnimationSpec(imageName: $0, frameCount: 1)).first!
        }
    }

    func updateEnemy(_ enemy: EnemyType) {
        enemyGeneration    += 1
        currentEnemy        = enemy
        isEnemyDeathPlaying = false
        endBossDeath()
        enemyNode?.isHidden = false
        enemyNode?.alpha    = 1
        loadEnemyFrames(enemy)
        enemyNode?.removeAllActions()
        enemyNode?.texture = enemyIdleFrames.first
        // Reset scale in case a tap-pop or telegraph pulse was mid-flight.
        enemyNode?.xScale = -2.5
        enemyNode?.yScale = 2.5
    }

    /// Who's waiting one floor down. Every device is told, but only the unfolded
    /// Duo loads the art and shows it.
    func updateNextEnemy(_ enemy: EnemyType?, label: String, isBoss: Bool) {
        nextEnemy = (enemy, label, isBoss)
        if isReady, showsNextEnemy { showNextEnemy() }
        if let enemy { prepareFrames(for: enemy) }
    }

    /// Gets the next enemy's art ready while this fight is still going on.
    ///
    /// An enemy has five or six sheets. Building them all as the hero set off froze
    /// the game for several frames, which showed most on the long walk to a boss.
    /// So once the current walk is over, it's done in small steps, one sheet at a
    /// time: open the picture, then a moment later cut it up. Each step is quick
    /// enough to fit inside a frame. If a fight ends before that's done, whatever is
    /// left is built on the spot, as before.
    ///
    /// Tempting, but don't: another thread, or `SKTexture.preload`, would be smoother
    /// still, but both can crash. SpriteKit looks sheets up by name in a list that the
    /// main thread may be changing at that moment.
    private func prepareFrames(for enemy: EnemyType) {
        removeAction(forKey: "prepare")
        let shots  = enemy.projectile.map { [AnimationSpec(imageName: $0, frameCount: 1)] } ?? []
        let sheets = ([enemy.idle] + enemy.attacks + [enemy.hurt, enemy.death] + shots)
            .filter { !framesAreReady($0) }
        guard !sheets.isEmpty else { return }

        let steps = sheets.flatMap { sheet in
            let raw = rawSheet(sheet)
            return [SKAction.run { _ = raw.size() },         .wait(forDuration: 0.06),   // asking the size opens it
                    SKAction.run { _ = buildFrames(sheet) }, .wait(forDuration: 0.06)]
        }
        let walk = ParallaxBackdrop.walkDuration(toFloor: currentFloor)
        run(.sequence([.wait(forDuration: walk + 0.1)] + steps), withKey: "prepare")
    }

    private func showNextEnemy() {
        guard let nextEnemy else { return }
        waiting.show(nextEnemy.type, label: nextEnemy.label, isBoss: nextEnemy.isBoss)
    }

    /// Swaps the hero sprite's class — used when the player retires or
    /// changes their hero mid-run without rebuilding the whole scene.
    /// Caller should follow up with `playHeroIdle()` to resume animating.
    func updateHero(_ hero: CharacterClass) {
        heroClass           = hero
        isHeroDeathPlaying  = false
        loadHeroFrames()
        heroNode?.removeAllActions()
        heroNode?.texture = heroIdleFrames.first
        heroNode?.setScale(2.5)
    }

    /// Puts new gear on the hero, mid-fight or not.
    func dressHero(_ look: HeroLook) {
        guard heroClass.idle.look != look else { return }
        heroClass = heroClass.wearing(look)
        forgetOutfits(except: look)
        guard isReady else { return }       // didMove(to:) loads the frames later
        loadHeroFrames()
        // A fallen hero stays down. The new outfit shows when they get up.
        if !isHeroDeathPlaying { playHeroIdle() }
    }

    // MARK: - Zone background

    /// Swaps the zone backdrop. Safe to call every floor change — it only
    /// touches the texture when the zone actually changes. Call this while the
    /// SpriteView is faded out (during a floor transition) so the swap is hidden.
    func updateBackdrop(zoneID: String, floor: Int) {
        currentZoneID = zoneID
        currentFloor  = floor
        backdrop?.show(zoneID: zoneID, floor: floor)
    }

    // MARK: - Walking to the next enemy

    /// How long to wait after a kill before walking: the blow has to land (an
    /// arrow takes longer than a sword) and the enemy has to start falling.
    var killSettleTime: TimeInterval { heroHitDelay + 0.35 }

    /// The hero walks on to the next floor (or into the boss room): the scenery scrolls, the fallen
    /// enemy slides off to the left with the ground, and `spawnNext` puts the
    /// next one just ahead, so it slides in and stops in its usual place.
    /// Returns how long the walk takes, so GameView knows when to resume the fight.
    func walkToNextEnemy(floor: Int, spawnNext: () -> Void) -> TimeInterval {
        currentFloor = floor
        guard isReady else { spawnNext(); return 0 }
        let duration = ParallaxBackdrop.walkDuration(toFloor: floor)

        // Leave a copy of the fallen enemy where it lies. The real enemy node is
        // about to become the next enemy, and it can't be in two places at once.
        let fallen = SKSpriteNode(texture: enemyNode.texture)
        fallen.xScale   = enemyNode.xScale
        fallen.yScale   = enemyNode.yScale
        fallen.position = enemyNode.position
        // Any death frames it hasn't shown yet play out on the copy.
        if let shown = enemyDeathFrames.firstIndex(where: { $0 === enemyNode.texture }) {
            fallen.run(.animate(with: Array(enemyDeathFrames[shown...]), timePerFrame: 0.15))
        }
        world.addChild(fallen)
        spawnNext()

        // The ground's travel, measured at the fighters' feet (sprites leave 24
        // design points of empty space under them) and turned into world units.
        let feet     = world.position.y + (Self.designFeetY + 24) * world.yScale
        let distance = backdrop.walkDistance(toFloor: floor, atHeight: feet) / world.xScale
        let homeX = Self.enemyX
        // On an unfolded Duo this enemy has been standing in plain view, so it
        // starts from there, and whoever is after it follows from off screen.
        // An ordinary walk covers exactly that gap. The boss's room is three
        // windows away, so there it backs off ahead of the hero instead.
        let watched   = showsNextEnemy
        let nextHomeX = waitingX
        let approach  = watched ? nextHomeX - homeX : distance
        enemyNode.position.x = homeX + approach
        if watched {
            waiting.position.x = nextHomeX + approach
            waiting.hidePlate()
        }
        backdrop.walk(toFloor: floor) { [weak self] walked in
            self?.enemyNode.position.x = homeX + approach * (1 - walked)
            fallen.position.x          = homeX - distance * walked
            if watched { self?.waiting.position.x = nextHomeX + approach * (1 - walked) }
        }
        if watched {
            run(.sequence([.wait(forDuration: duration), .run { [weak self] in self?.waiting.revealPlate() }]))
        }
        fallen.run(.sequence([.wait(forDuration: duration), .removeFromParent()]))

        // There are no walking frames in the hero art, so small bobs stand in
        // for footsteps, four a second, and keep the hero from gliding.
        let bobs = Int((duration * 4).rounded())
        let step = duration / Double(bobs * 2)
        heroNode.run(.repeat(.sequence([.moveBy(x: 0, y: 3, duration: step),
                                        .moveBy(x: 0, y: -3, duration: step)]), count: bobs))
        return duration
    }

    // MARK: - Hero

    func playHeroIdle() {
        guard isReady else { return }
        isHeroDeathPlaying = false
        heroNode.removeAction(forKey: "anim")
        heroNode.run(
            .repeatForever(.animate(with: heroIdleFrames, timePerFrame: 0.12)),
            withKey: "anim"
        )
    }

    func playHeroAttack() {
        guard isReady, !isHeroDeathPlaying else { return }
        let i = Int.random(in: 0..<heroAttackFrameSets.count)
        heroOneShot(heroAttackFrameSets[i], fps: 0.10)
        SoundManager.shared.play("swing")
        if let tex = heroProjectileTexture {
            run(.sequence([.wait(forDuration: 0.35),
                           .run { [weak self] in self?.fireProjectile(texture: tex, fromHero: true) }]))
        }
    }

    func playHeroHurt() {
        guard isReady, !isHeroDeathPlaying else { return }
        heroOneShot(heroHurtFrames, fps: 0.12)
        SoundManager.shared.play("hero_hurt")
    }

    func playHeroDeath() {
        guard isReady else { return }
        isHeroDeathPlaying = true
        waiting.gloat()
        heroNode.removeAction(forKey: "anim")
        heroNode.run(.animate(with: heroDeathFrames, timePerFrame: 0.15), withKey: "anim")
    }

    func playHeroBlock() {
        guard isReady, !isHeroDeathPlaying, !heroBlockFrames.isEmpty else { return }
        heroOneShot(heroBlockFrames, fps: 0.10)
        SoundManager.shared.play("sword_clash")
    }

    func playHeroHeal() {
        guard isReady, !isHeroDeathPlaying, !heroHealFrames.isEmpty else { return }
        heroOneShot(heroHealFrames, fps: 0.12)
        SoundManager.shared.play("heal")
    }

    private func heroOneShot(_ frames: [SKTexture], fps: TimeInterval) {
        heroNode.removeAction(forKey: "anim")
        let anim = SKAction.animate(with: frames, timePerFrame: fps)
        let done = SKAction.run { [weak self] in self?.playHeroIdle() }
        heroNode.run(.sequence([anim, done]), withKey: "anim")
    }

    // MARK: - Enemy

    func playEnemyIdle() {
        guard isReady else { return }
        isEnemyDeathPlaying = false
        enemyNode.removeAction(forKey: "anim")
        enemyNode.run(
            .repeatForever(.animate(with: enemyIdleFrames, timePerFrame: 0.12)),
            withKey: "anim"
        )
    }

    func playEnemyAttack() {
        guard isReady, !isEnemyDeathPlaying else { return }
        let i = Int.random(in: 0..<enemyAttackFrameSets.count)
        enemyOneShot(enemyAttackFrameSets[i], fps: 0.10)
        SoundManager.shared.play("punch")
        if let tex = enemyProjectileTexture {
            run(.sequence([.wait(forDuration: 0.35),
                           .run { [weak self] in self?.fireProjectile(texture: tex, fromHero: false) }]))
        }
    }

    func playEnemyHurt() {
        guard isReady, !isEnemyDeathPlaying else { return }
        let gen = enemyGeneration
        run(.sequence([
            .wait(forDuration: heroHitDelay),
            .run { [weak self] in
                guard let self, self.enemyGeneration == gen, !self.isEnemyDeathPlaying else { return }
                self.enemyOneShot(self.enemyHurtFrames, fps: 0.12)
                SoundManager.shared.play("enemy_hit")
            }
        ]))
    }

    func playEnemyDeath() {
        guard isReady else { return }
        isEnemyDeathPlaying = true
        waiting.calmDown()   // their turn is coming: stand up straight
        let gen = enemyGeneration
        run(.sequence([
            .wait(forDuration: heroHitDelay),
            .run { [weak self] in
                guard let self, self.enemyGeneration == gen else { return }
                self.enemyNode.removeAction(forKey: "anim")
                self.enemyNode.run(.animate(with: self.enemyDeathFrames, timePerFrame: 0.15), withKey: "anim")
                SoundManager.shared.play("enemy_death")
            }
        ]))
    }

    // MARK: - Boss death

    /// The boss's last moments, in slow motion. Returns when each beat lands, so
    /// GameView can add the shake and hold back the ZONE CLEARED screen.
    ///
    /// The beats are timed on the scene itself, which always runs at full speed.
    /// Only `world`, where the fighters and the damage numbers live, slows down.
    /// `farewell` is how the pieces leave: normally the boss's own way.
    func playBossDeath(calm: Bool, farewell: BossFarewell? = nil) -> BossDeathTiming {
        bossFarewell = farewell ?? BossFarewell(enemyID: currentEnemy.id)
        let timing = BossDeathTiming(hitDelay: heroHitDelay, frameCount: enemyDeathFrames.count, calm: calm)
        guard isReady else { return timing }
        isEnemyDeathPlaying = true
        waiting.calmDown()
        // A tap-pop or a wind-up pulse may still be going; the boss dies at its
        // normal size.
        enemyNode.removeAction(forKey: "tapPop")
        enemyNode.removeAction(forKey: "telegraph")
        enemyNode.xScale = -2.5
        enemyNode.yScale = 2.5

        let land   = SKAction.run { [weak self] in self?.bossTakesLastBlow(calm: calm) }
        let topple = SKAction.run { [weak self] in self?.bossTopples(calm: calm) }
        let leave  = SKAction.run { [weak self] in self?.bossComesApart(calm: calm) }
        let freeze = calm ? 0 : BossDeathTiming.freeze
        run(.sequence([.wait(forDuration: timing.impact), land,
                       .wait(forDuration: freeze), topple,
                       .wait(forDuration: timing.crumble - timing.impact - freeze), leave]),
            withKey: "bossDeath")
        return timing
    }

    /// The hit connects: the lights go down, and everyone freezes.
    private func bossTakesLastBlow(calm: Bool) {
        veil.run(.fadeAlpha(to: 0.6, duration: calm ? 0.4 : 0.12), withKey: "veil")
        enemyNode.removeAction(forKey: "anim")
        enemyNode.texture = enemyHurtFrames.first
        SoundManager.shared.play("enemy_hit")
        guard !calm else { return }
        SoundManager.shared.play("boss_arrives")   // the bass hit it walked in on
        world.speed = 0

        // One flash. Adding the sprite's own picture on top of itself lights it
        // up without needing a white copy of every boss.
        let glow = SKSpriteNode(texture: enemyHurtFrames.first)
        glow.blendMode = .add
        enemyNode.addChild(glow)
        glow.run(.sequence([.fadeOut(withDuration: 0.3 * Double(BossDeathTiming.slowMotion)), .removeFromParent()]))
    }

    /// The death frames, stretched out. The hero's follow-through and the damage
    /// number are in the same slowed-down world, so they hang there too.
    private func bossTopples(calm: Bool) {
        let speed = calm ? 1 : BossDeathTiming.slowMotion
        world.speed = speed
        // Stop on the frame that comes apart. The Star Eater's isn't its last, and
        // playing on would shrink it to crumbs and then bring it back.
        let last = calm ? enemyDeathFrames.count - 1
                        : bossFarewell.crumblingFrame(of: enemyDeathFrames.count)
        enemyNode.run(.animate(with: Array(enemyDeathFrames.prefix(last + 1)),
                               timePerFrame: BossDeathTiming.frameTime * Double(speed)), withKey: "anim")
    }

    /// Time picks up again and the body goes.
    private func bossComesApart(calm: Bool) {
        world.speed = 1
        SoundManager.shared.play("enemy_death")
        if let gold = bossGold { floatGold(gold, y: 100) }   // over the pieces, not in them
        bossGold = nil
        guard !calm else {
            enemyNode.run(.fadeOut(withDuration: 0.4), withKey: "leave")
            return
        }
        let farewell = bossFarewell
        let frame = enemyDeathFrames[farewell.crumblingFrame(of: enemyDeathFrames.count)]
        // (24 design points is the gap most sprites leave under their feet.)
        let pieces = BossRemains(frame: frame, scale: CGPoint(x: enemyNode.xScale, y: enemyNode.yScale),
                                 floorY: Self.designFeetY + 24 - enemyNode.position.y, farewell: farewell)
        pieces.position  = enemyNode.position
        pieces.zPosition = 5
        world.addChild(pieces)
        remains = pieces
        enemyNode.isHidden = true
        pieces.scatter(over: BossDeathTiming.crumbleTime)
    }

    /// Puts time and light back to normal. Runs when the death is over, when the
    /// player skips it, and before any new enemy, so nothing can stay slowed.
    func endBossDeath() {
        guard isReady, world.speed != 1 || action(forKey: "bossDeath") != nil
                || remains != nil || veil.alpha > 0 else { return }
        removeAction(forKey: "bossDeath")
        bossGold = nil
        world.speed = 1
        remains?.removeFromParent()
        remains = nil
        veil.run(.fadeOut(withDuration: 0.3), withKey: "veil")
        enemyNode.isHidden = true   // it's dead, however much of this played
    }

    private func enemyOneShot(_ frames: [SKTexture], fps: TimeInterval) {
        enemyNode.removeAction(forKey: "anim")
        let anim = SKAction.animate(with: frames, timePerFrame: fps)
        let done = SKAction.run { [weak self] in self?.playEnemyIdle() }
        enemyNode.run(.sequence([anim, done]), withKey: "anim")
    }

    /// Instant squash-and-pop on the enemy when the player taps. The damage
    /// number and hurt animation still arrive on their usual delay; this just
    /// gives the tap an immediate, satisfying response.
    ///
    /// The enemy faces left via a negative xScale (base 2.5), so a uniform
    /// `scale(to:)` would flip the sprite. Instead we snap to a squashed scale
    /// and grow back with a custom action that drives both axes explicitly —
    /// which also stays correct under rapid, overlapping taps.
    func tapFeedback() {
        guard isReady, !isEnemyDeathPlaying else { return }
        enemyNode.removeAction(forKey: "tapPop")
        enemyNode.xScale = -2.25
        enemyNode.yScale = 2.25
        let grow = SKAction.customAction(withDuration: 0.10) { node, elapsed in
            let s = 2.25 + (2.5 - 2.25) * (elapsed / 0.10)
            node.xScale = -s
            node.yScale = s
        }
        enemyNode.run(grow, withKey: "tapPop")
    }

    // MARK: - Hit-stop

    /// Freezes the whole scene for a split second, then resumes. Fighting games
    /// do this on big hits so the impact registers before the action moves on.
    /// It's ~4 frames, short enough to feel like weight rather than lag.
    func hitStop(_ duration: TimeInterval) {
        guard isReady, !isPaused else { return }
        isPaused = true
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) { [weak self] in
            self?.isPaused = false
        }
    }

    // MARK: - Heavy-attack telegraph (Phase 2b)

    /// Signal that the enemy is charging a heavy attack: a few scale pulses plus
    /// a warning glyph, so the player knows a dodge is coming up.
    func showTelegraph() {
        guard isReady, !isEnemyDeathPlaying else { return }
        enemyNode.removeAction(forKey: "tapPop")
        enemyNode.removeAction(forKey: "telegraph")
        // Relative scale keeps the enemy's left-facing (negative xScale) intact.
        let up   = SKAction.scale(by: 1.20, duration: 0.16)
        let down = SKAction.scale(by: 1.0 / 1.20, duration: 0.16)
        enemyNode.run(.repeat(.sequence([up, down]), count: 3), withKey: "telegraph")
        floatText("⚠", at: CGPoint(x: 150, y: 112),
                  color: UIColor(red: 1.0, green: 0.32, blue: 0.18, alpha: 1), fontSize: 24)
    }

    /// Feedback for a successful dodge: a blue "DODGED!" and a quick sidestep.
    func showDodge() {
        guard isReady else { return }
        floatText("DODGED!", at: CGPoint(x: 52, y: 104),
                  color: UIColor(red: 0.40, green: 0.85, blue: 1.0, alpha: 1), fontSize: 15)
        heroNode.run(.sequence([.moveBy(x: -14, y: 0, duration: 0.08),
                                .moveBy(x:  14, y: 0, duration: 0.12)]))
    }

    private func fireProjectile(texture: SKTexture, fromHero: Bool) {
        let arrow = SKSpriteNode(texture: texture)
        arrow.yScale    = 1.5
        arrow.xScale    = fromHero ? 1.5 : -1.5
        arrow.zPosition = 10
        // The Archer's bow is taller than the Archer, so the arrow leaves it high
        // and comes down a little, to hit short enemies too. Enemies shoot level.
        arrow.position  = fromHero ? CGPoint(x: 85, y: 101) : CGPoint(x: 135, y: 70)
        let target = fromHero ? CGPoint(x: 145, y: 82) : CGPoint(x: 55, y: 70)
        arrow.run(.sequence([.move(to: target, duration: 0.28), .removeFromParent()]))
        world.addChild(arrow)
    }

    // MARK: - Floating combat text

    func showHeroDamage(_ amount: Int) {
        waiting.react(.hyped)
        floatText("-\(amount)", at: CGPoint(x: 44, y: 81),
                  color: UIColor(red: 1.0, green: 0.28, blue: 0.28, alpha: 1))
    }

    func showMonsterDamage(_ amount: Int) {
        run(.sequence([
            .wait(forDuration: heroHitDelay),
            .run { [weak self] in
                guard let self else { return }
                self.enemyWasHit()
                self.floatText("-\(amount)", at: CGPoint(x: 156, y: 81 + self.numberLift),
                                color: UIColor(red: 1.0, green: 0.60, blue: 0.15, alpha: 1))
            }
        ]))
    }

    func showMonsterCritDamage(_ amount: Int) {
        run(.sequence([
            .wait(forDuration: heroHitDelay),
            .run { [weak self] in
                guard let self else { return }
                self.enemyWasHit()
                self.floatText("\(amount)!", at: CGPoint(x: 156, y: 86 + self.numberLift),
                                color: UIColor(red: 1.0, green: 0.88, blue: 0.12, alpha: 1),
                                fontSize: 22)
                // Crits freeze the action for a few frames — the impact "lands".
                self.hitStop(0.07)
            }
        ]))
    }

    /// Bad news for whoever's next, unless this was the last blow: then they've
    /// already pulled themselves together for the hero's arrival.
    private func enemyWasHit() {
        if !isEnemyDeathPlaying { waiting.react(.scared) }
    }

    func showHeroHeal(_ amount: Int) {
        floatText("+\(amount)", at: CGPoint(x: 44, y: 81),
                  color: UIColor(red: 0.20, green: 0.90, blue: 0.38, alpha: 1))
    }

    func showGoldReward(_ amount: Int) {
        let wait  = SKAction.wait(forDuration: heroHitDelay + 0.38)
        let spawn = SKAction.run { [weak self] in
            guard let self else { return }
            if self.isBossDying { self.bossGold = amount } else { self.floatGold(amount) }
        }
        run(.sequence([wait, spawn]))
    }

    private func floatGold(_ amount: Int, y: CGFloat = 61) {
        floatText("+\(amount)g", at: CGPoint(x: 150, y: y),
                  color: UIColor(red: 0.95, green: 0.82, blue: 0.10, alpha: 1))
        SoundManager.shared.play("gold_tick")
    }

    private func floatText(_ text: String, at base: CGPoint, color: UIColor, fontSize: CGFloat = 14) {
        // Heavy font with a thick black outline, so numbers pop off the busy
        // pixel-art backdrop instead of dissolving into it (the old Courier did).
        let font = UIFont(name: "AvenirNext-Heavy", size: fontSize) ?? .boldSystemFont(ofSize: fontSize)
        let label = SKLabelNode()
        label.attributedText = NSAttributedString(string: text, attributes: [
            .font: font,
            .foregroundColor: color,
            .strokeColor: UIColor.black,
            .strokeWidth: -5.0          // negative = fill AND stroke
        ])
        label.position  = CGPoint(x: base.x + CGFloat.random(in: -8...8), y: base.y)
        label.zPosition = 20
        world.addChild(label)

        let moveUp = SKAction.moveBy(x: 0, y: 34, duration: 0.80)
        let fade   = SKAction.sequence([
            SKAction.wait(forDuration: 0.28),
            SKAction.fadeOut(withDuration: 0.52)
        ])
        let pop = SKAction.sequence([
            SKAction.scale(to: 1.3, duration: 0.09),
            SKAction.scale(to: 1.0, duration: 0.09)
        ])
        label.run(.sequence([.group([moveUp, fade, pop]), .removeFromParent()]))
    }
}
