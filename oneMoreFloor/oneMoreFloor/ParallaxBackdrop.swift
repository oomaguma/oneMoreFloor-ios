// ParallaxBackdrop.swift
// The scrolling scenery behind every fight, shared by CombatScene and HordeScene.
//
// How the depth works: each level is painted as nine separate pictures (sky,
// clouds, far, mid, near, mist, wall, floor, veil) stacked back to front. When
// the hero walks, one number (`camera`) moves, and every layer slides by its own
// share of it. The wall moves the full distance, the hills only a little, the sky
// not at all. Your eye reads those different speeds as distance.
//
// The backdrop holds perfectly still during a fight. Only walking moves it.
//
// Boss rooms: each level's last floor has a second set of nine pictures, named
// "<level>_boss". It's the far end of the same hall, so the hero walks into it:
// the wall and floor simply continue into the room, while everything seen through
// the windows (sky, hills, mist) blends over to the room's colors on the way.
//
// Everything is chosen by level and by floor within the level, never by the exact
// floor number, so levels can repeat deeper down.
//
// The art comes from Tools/backdrops; every picture tiles sideways every 480
// pixels, and the wall repeats one window every 120.

import SpriteKit

final class ParallaxBackdrop: SKNode {

    // MARK: - The art's measurements (in art pixels)

    static let artHeight: CGFloat = 270
    /// The floor is the bottom 76 rows. Fighters stand inside it.
    static let floorRows: CGFloat = 76
    /// One window plus one pillar: how far the hero walks between fights, so
    /// every fight ends up framed by a window.
    static let bay: CGFloat = 120

    // MARK: - Where each floor is

    /// Where the hero stands on a floor, counted in windows. Floors 1 to 9 of a
    /// level are one window apart. The boss room is three further on, because
    /// it's wider than a window and needs a proper approach.
    ///
    /// The room has to land on a multiple of 4: the pictures repeat every 4
    /// windows, and only there do its bricks line up with the hall's.
    static func stop(forFloor floor: Int) -> Int {
        DungeonGame.isBoss(floor: floor) ? bossStop : max(1, floor % 10)
    }
    static let bossStop = 12

    private static let firstCamera = bay
    private static let bossCamera  = CGFloat(bossStop) * bay

    // MARK: - Layers

    /// Back to front: a layer's name and its share of the walking distance.
    /// The veil is mist in front of the floor, so it moves faster than the wall.
    private static let layers: [(name: String, share: CGFloat)] = [
        ("sky", 0), ("clouds", 0.06), ("far", 0.14), ("mid", 0.28),
        ("near", 0.48), ("mist", 0.60), ("wall", 1), ("floor", 1), ("veil", 1.6),
    ]
    /// The level's ordinary hall, and its boss room. Same nine layers each.
    private var hall: [SKSpriteNode] = []
    private var room: [SKSpriteNode] = []

    // MARK: - State

    private(set) var zoneID: String
    private(set) var floor: Int
    /// How far into the level the hero has walked, in art pixels. Everything
    /// else follows from this one number.
    private var camera: CGFloat = 0
    /// Points per art pixel, set by layout().
    private(set) var artScale: CGFloat = 1
    /// The level whose boss room pictures are loaded, if any.
    private var loadedRoom: String?
    /// Which of those pictures are still waiting their turn (see loadRoomIfNear).
    private var roomLayersToLoad: [Int] = []

    /// `brightness` below 1 dims the scenery so the fighters stand out.
    init(zoneID: String, floor: Int, brightness: CGFloat) {
        self.zoneID = zoneID
        self.floor  = floor
        super.init()
        hall = makeSprites(brightness: brightness, lift: 0)
        // Each room layer sits just in front of the hall layer it takes over from.
        room = makeSprites(brightness: brightness, lift: 0.05)
        camera = CGFloat(Self.stop(forFloor: floor)) * Self.bay
        loadTextures(into: hall, named: zoneID)
        loadRoomIfNear()
        slideLayers()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func makeSprites(brightness: CGFloat, lift: CGFloat) -> [SKSpriteNode] {
        Self.layers.enumerated().map { index, layer in
            let sprite = SKSpriteNode(color: .white, size: CGSize(width: 1, height: 1))
            sprite.anchorPoint = .zero
            sprite.zPosition   = CGFloat(index) * 0.1 + lift
            sprite.shader      = layer.name == "floor" ? Self.floorShader : Self.layerShader
            sprite.setValue(SKAttributeValue(float: Float(brightness)), forAttribute: "a_brightness")
            addChild(sprite)
            return sprite
        }
    }

    /// Jumps straight to a floor, with no walking. Does nothing if already there.
    func show(zoneID: String, floor: Int) {
        guard zoneID != self.zoneID || floor != self.floor else { return }
        if zoneID != self.zoneID { loadTextures(into: hall, named: zoneID) }
        removeAction(forKey: "walk")
        finishLoadingRoom()
        self.zoneID = zoneID
        self.floor  = floor
        camera = CGFloat(Self.stop(forFloor: floor)) * Self.bay
        loadRoomIfNear()
        slideLayers()
    }

    /// The room's pictures are only needed at the end of a level, so they load
    /// one floor early: ready before the walk, and no memory spent before that.
    ///
    /// `gently` loads them one at a time while the fight goes on, because all nine
    /// at once is enough work to miss a frame. Then it hands them to the graphics
    /// chip, which otherwise wouldn't see them until they appear mid-walk.
    private func loadRoomIfNear(gently: Bool = false) {
        guard Self.stop(forFloor: floor) >= 9, loadedRoom != zoneID else { return }
        loadedRoom = zoneID
        roomLayersToLoad = Array(room.indices)
        guard gently else { return finishLoadingRoom() }

        let oneByOne = SKAction.sequence([.run { [weak self] in self?.loadNextRoomLayer() },
                                          .wait(forDuration: 0.05)])
        let upload = SKAction.run { [weak self] in
            SKTexture.preload(self?.room.compactMap(\.texture) ?? []) {}
        }
        run(.sequence([.repeat(oneByOne, count: room.count), upload]), withKey: "room")
    }

    private func loadNextRoomLayer() {
        guard let zone = loadedRoom, !roomLayersToLoad.isEmpty else { return }
        let index = roomLayersToLoad.removeFirst()
        loadTexture(into: room[index], named: "\(zone)_boss_\(Self.layers[index].name)")
    }

    /// Loads whatever is left right away, for when the room is needed now.
    private func finishLoadingRoom() {
        removeAction(forKey: "room")
        while !roomLayersToLoad.isEmpty { loadNextRoomLayer() }
    }

    private func loadTextures(into sprites: [SKSpriteNode], named prefix: String) {
        for (sprite, layer) in zip(sprites, Self.layers) {
            loadTexture(into: sprite, named: "\(prefix)_\(layer.name)")
        }
    }

    private func loadTexture(into sprite: SKSpriteNode, named name: String) {
        // Going through UIImage gives each picture a texture of its own.
        // SKTexture(imageNamed:) may hand back a corner of a shared sheet,
        // and then the shader's wrap-around would show its neighbours.
        guard let image = UIImage(named: name) else { return }
        let texture = SKTexture(image: image)
        texture.filteringMode = .nearest   // crisp pixels, no smoothing
        sprite.texture = texture
    }

    // MARK: - Layout

    /// Fills `size` from the bottom up. A window is centered on `centerX`, the
    /// middle of the fight (which isn't the middle of the screen when the
    /// iPhone Duo shows the next enemy).
    ///
    /// `artScale` zooms the scenery in past an exact fit, and `sunkBy` slides it
    /// down by that many points, so the extra comes off the top and the bottom.
    func layout(size: CGSize, centerX: CGFloat, artScale zoom: CGFloat? = nil, sunkBy: CGFloat = 0) {
        artScale = zoom ?? size.height / Self.artHeight
        position.y = -sunkBy
        for sprites in [hall, room] {
            for (sprite, layer) in zip(sprites, Self.layers) {
                let rows = layer.name == "floor" ? Self.floorRows : Self.artHeight
                sprite.size = CGSize(width: size.width, height: rows * artScale)
                // The shader needs to know the sprite's width and its center in art pixels.
                sprite.setValue(SKAttributeValue(float: Float(size.width / artScale)), forAttribute: "a_width")
                sprite.setValue(SKAttributeValue(float: Float(centerX / artScale)), forAttribute: "a_center")
            }
        }
        slideLayers()
    }

    /// Puts every layer where `camera` says it belongs.
    private func slideLayers() {
        // How much of the room's scenery shows through the windows: none until
        // the last approach, then blending in over the middle half of that walk.
        let approach = (camera - 9 * Self.bay) / (Self.bossCamera - 9 * Self.bay)
        let blend    = min(1, max(0, (approach - 0.25) / 0.5))

        for (index, layer) in Self.layers.enumerated() {
            if layer.share == 1 {
                // Wall and floor: solid ground, so no blending. The room owns one
                // 480-pixel stretch of it and the hall owns the rest. The floor's
                // stretch starts half a window sooner, because that's how it's painted.
                let start = Self.bossCamera - camera - (layer.name == "floor" ? 300 : 240)
                place(hall[index], slide: camera, roomStart: start, isRoom: false)
                place(room[index], slide: camera, roomStart: start, isRoom: true)
                room[index].isHidden = approach <= 0
            } else {
                // Scenery outside: each set is centered on its own place in the
                // level, so the first floor and the boss both get the best view.
                place(hall[index], slide: (camera - Self.firstCamera) * layer.share)
                place(room[index], slide: (camera - Self.bossCamera) * layer.share)
                room[index].alpha = blend
                // The hall's layer only starts leaving once the room's is half in,
                // so the view never goes see-through. The sky just gets covered.
                hall[index].alpha = layer.name == "sky" ? 1 : min(1, 2 * (1 - blend))
                room[index].isHidden = blend <= 0
                hall[index].isHidden = blend >= 1
            }
        }
    }

    /// `roomStart` is where the boss room begins, in art pixels from the fight's
    /// center. `isRoom` says which side of that line this sprite may draw on.
    private func place(_ sprite: SKSpriteNode, slide: CGFloat,
                       roomStart: CGFloat = 99_999, isRoom: Bool = false) {
        // Every picture repeats after 480 pixels, so keep the number small:
        // a shader loses precision on big ones, and long runs would shimmer.
        let wrapped = slide.truncatingRemainder(dividingBy: 480)
        sprite.setValue(SKAttributeValue(float: Float(wrapped)),    forAttribute: "a_slide")
        sprite.setValue(SKAttributeValue(float: Float(roomStart)),  forAttribute: "a_room_start")
        sprite.setValue(SKAttributeValue(float: isRoom ? 1 : 0),    forAttribute: "a_is_room")
    }

    // MARK: - Walking

    /// How long the walk to a floor takes. Three times as far to a boss, but not
    /// three times as long: the hero picks up the pace.
    static func walkDuration(toFloor floor: Int) -> TimeInterval {
        DungeonGame.isBoss(floor: floor) ? 2.6 : 1.0
    }

    /// Scrolls on to the next floor, easing in and out. `onStep` gets the
    /// fraction walked so far (0…1), so the scene can move things standing on
    /// the ground along with it.
    func walk(toFloor next: Int, onStep: @escaping (CGFloat) -> Void) {
        let start    = camera
        let distance = CGFloat(Self.stop(forFloor: next)) * Self.bay - start
        let duration = Self.walkDuration(toFloor: next)
        floor = next
        finishLoadingRoom()   // usually long done, but a very quick fight can beat it
        let scroll = SKAction.customAction(withDuration: duration) { [weak self] _, elapsed in
            guard let self else { return }
            let t = min(1, elapsed / CGFloat(duration))
            let eased = t * t * (3 - 2 * t)
            camera = start + distance * eased
            slideLayers()
            onStep(eased)
        }
        run(.sequence([scroll, .run { [weak self] in self?.loadRoomIfNear(gently: true) }]), withKey: "walk")
    }

    /// How far the ground under something standing at `height` points above the
    /// bottom of the scene moves on the walk to `next`. Nearer ground moves
    /// further, matching the floor shader below. Ask before calling walk().
    func walkDistance(toFloor next: Int, atHeight height: CGFloat) -> CGFloat {
        let windows = CGFloat(Self.stop(forFloor: next)) - camera / Self.bay
        return windows * windowWidth(atHeight: height)
    }

    /// How wide one window's stretch of floor is, in points, for something
    /// standing at `height` points above the bottom of the scene. One ordinary
    /// walk covers exactly this much.
    func windowWidth(atHeight height: CGFloat) -> CGFloat {
        let row = max(0, Self.floorRows - (height - position.y) / artScale)
        return Self.bay * (1 + row / 40) * artScale
    }

    // MARK: - Shaders
    //
    // A shader is a tiny program the graphics chip runs for every pixel. These
    // answer one question: "which art pixel goes here?" `fract` keeps only the
    // part after the decimal point, and that's what makes the picture repeat.
    // `mine` is 1 on this sprite's side of the boss room's walls and 0 on the other.

    private static let attributes = [
        SKAttribute(name: "a_brightness", type: .float),
        SKAttribute(name: "a_width",      type: .float),
        SKAttribute(name: "a_center",     type: .float),
        SKAttribute(name: "a_slide",      type: .float),
        SKAttribute(name: "a_room_start", type: .float),
        SKAttribute(name: "a_is_room",    type: .float),
    ]

    /// Ordinary layers: slide sideways and repeat.
    private static let layerShader: SKShader = {
        let shader = SKShader(source: """
        void main() {
            float x = v_tex_coord.x * a_width - a_center;
            float inRoom = step(a_room_start, x) * (1.0 - step(a_room_start + 480.0, x));
            float mine = 1.0 - abs(inRoom - a_is_room);
            vec4 c = texture2D(u_texture, vec2(fract((x + a_slide + 240.0) / 480.0), v_tex_coord.y));
            gl_FragColor = vec4(c.rgb * a_brightness, c.a) * v_color_mix.a * mine;
        }
        """)
        shader.attributes = attributes
        return shader
    }()

    /// The floor: every row is stretched by how near it is, so the stones
    /// close to the player slide past faster than the ones by the wall.
    private static let floorShader: SKShader = {
        let shader = SKShader(source: """
        void main() {
            float row = floor((1.0 - v_tex_coord.y) * 76.0);
            float x = (v_tex_coord.x * a_width - a_center) / (1.0 + row / 40.0);
            float inRoom = step(a_room_start, x) * (1.0 - step(a_room_start + 480.0, x));
            float mine = 1.0 - abs(inRoom - a_is_room);
            vec4 c = texture2D(u_texture, vec2(fract((x + a_slide + 300.0) / 480.0), v_tex_coord.y));
            gl_FragColor = vec4(c.rgb * a_brightness, c.a) * v_color_mix.a * mine;
        }
        """)
        shader.attributes = attributes
        return shader
    }()
}
