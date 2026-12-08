import SceneKit
import UIKit
import GameController

// MARK: - Save data

struct SaveData: Codable, Equatable {
    var beaten: [String: String] = [:]
    var coins = 0
    var owned: [String] = ["klecks"]
    var weapon = "klecks"
    var charm = ""
    var mx: Float = 150
    var my: Float = 385

    static func load() -> SaveData {
        if let d = UserDefaults.standard.data(forKey: "inkhead3d-save"), let s = try? JSONDecoder().decode(SaveData.self, from: d) { return s }
        return SaveData()
    }

    func store() {
        if let d = try? JSONEncoder().encode(self) { UserDefaults.standard.set(d, forKey: "inkhead3d-save") }
    }
}

struct Item { let id: String; let name: String; let desc: String; let price: Int; let charm: Bool }

let ITEMS: [Item] = [
    Item(id: "klecks", name: "Klecks-Spritzer", desc: "Schnelle Tintentropfen mit großer Reichweite.", price: 0, charm: false),
    Item(id: "streu", name: "Streufeder", desc: "Drei Tropfen im Fächer. Stark aus der Nähe, kurze Reichweite.", price: 2, charm: false),
    Item(id: "such", name: "Suchfeder", desc: "Die Tropfen finden ihr Ziel von selbst, sind aber schwächer.", price: 3, charm: false),
    Item(id: "herz", name: "Extra-Herz", desc: "Talisman: ein Leben mehr, dafür 15 % weniger Schaden.", price: 3, charm: true)
]

struct ResultInfo: Equatable { var id: String; var name: String; var time: String; var hp: Int; var parries: Int; var ex: Int; var coins: Int; var grade: String }
struct DeathInfo: Equatable { var id: String; var name: String; var progress: Double; var marks: [Double] }

// MARK: - Overworld data (in the 960 × 540 map coordinates of the 2D version)

struct Island { let cx: Float; let cy: Float; let rx: Float; let ry: Float; let name: String; let color: UIColor }
struct MapNode { let id: String; let x: Float; let y: Float; let isl: Int }

let ISLANDS: [Island] = [
    Island(cx: 215, cy: 335, rx: 178, ry: 138, name: "Papierwiesen", color: col(0x9bb06a)),
    Island(cx: 500, cy: 168, rx: 168, ry: 112, name: "Kaffeeküste", color: col(0xc9a46a)),
    Island(cx: 785, cy: 365, rx: 162, ry: 138, name: "Schreibtisch-Gipfel", color: col(0xb39ab9))
]
let BRIDGES: [(Float, Float, Float, Float)] = [(300, 245, 395, 200), (610, 215, 690, 295)]
let NODES: [MapNode] = [
    MapNode(id: "rudi", x: 118, y: 300, isl: 0), MapNode(id: "krake", x: 290, y: 405, isl: 0), MapNode(id: "laden", x: 225, y: 250, isl: 0),
    MapNode(id: "bohne", x: 440, y: 150, isl: 1), MapNode(id: "zucker", x: 580, y: 172, isl: 1),
    MapNode(id: "baron", x: 735, y: 320, isl: 2), MapNode(id: "klecks", x: 850, y: 410, isl: 2)
]
@inline(__always) func wx(_ x: Float) -> Float { (x - 480) / 40 }
@inline(__always) func wz(_ y: Float) -> Float { (y - 270) / 40 }

final class MapWorld {
    let scene = SCNScene()
    let cam = SCNNode()
    let hero = HeroModel()
    private var ripples: [SCNNode] = []
    private var clouds: [SCNNode] = []
    private var t: Float = 0

    init(save: SaveData, open: (Int) -> Bool, nodeOpen: (MapNode) -> Bool) {
        let root = scene.rootNode
        scene.background.contents = col(0x8fb3b8)
        Arena.lights(root, dark: false)
        let sea = add(root, bx(120, 0.2, 120), col(0x6f97a0), v3(0, -0.1, 0))
        sea.name = "sea"
        for i in 0..<40 {
            let r = add(root, cap(0.05, 0.7), Pal.white, v3(Float(i * 157 % 960) / 40 - 12, 0.02, Float(i * 89 % 540) / 40 - 6.75), rot: v3(0, 0, .pi / 2), flat: true)
            ripples.append(r)
        }
        for (i, isl) in ISLANDS.enumerated() {
            let c = SCNNode()
            c.position = v3(wx(isl.cx), 0, wz(isl.cy))
            root.addChildNode(c)
            let r = isl.rx / 40, zs = isl.ry / isl.rx
            let sand = add(c, cyl(CGFloat(r), 0.5, seg: 48), col(0xe6d3a0), v3(0, 0.25, 0), scale: v3(1, 1, zs))
            addOutline(sand, width: 0.06)
            let grass = add(c, cyl(CGFloat(r - 0.35), 0.25, seg: 48), isl.color, v3(0, 0.55, 0), scale: v3(1, 1, zs))
            addOutline(grass, width: 0.04)
            for k in 0..<10 {
                let a = Float(k) * 2.4 + Float(i), rr = 0.5 + Float(k * 37 % 30) / 100
                let p = v3(cos(a) * r * rr * 0.85, 0.67, sin(a) * r * zs * rr * 0.85)
                let d = SCNNode()
                d.position = p
                c.addChildNode(d)
                switch k % 3 {
                case 0:
                    add(d, cyl(0.08, 0.5), col(0x5c4425), v3(0, 0.25, 0))
                    add(d, sph(0.35), col(0x5e7a3e), v3(0, 0.7, 0))
                case 1:
                    add(d, sph(0.2), col(0xd9c49a), v3(0, 0.05, 0), scale: v3(1.3, 0.6, 1))
                default:
                    add(d, sph(0.14), [Pal.white, Pal.pink, col(0xffd84a)][i], v3(0, 0.15, 0))
                }
                addOutline(d, width: 0.03)
            }
            let label = label3D(isl.name, size: 0.55)
            label.position = v3(0, 0.9, isl.ry / 40 + 0.15)
            label.eulerAngles.x = -0.55
            c.addChildNode(label)
            if !open(i) {
                for k in 0..<10 {
                    let a = Float(k) / 10 * TAU
                    let cl = add(c, sph(1.3), Pal.cream, v3(cos(a) * r * 0.55, 1.2, sin(a) * r * zs * 0.5), scale: v3(1.3, 0.7, 1))
                    addOutline(cl, width: 0.05)
                    clouds.append(cl)
                }
                let mid = add(c, sph(1.8), Pal.cream, v3(0, 1.5, 0), scale: v3(1.5, 0.7, 1))
                addOutline(mid, width: 0.05)
                let lock = label3D("Noch verschlossen", size: 0.45)
                lock.position = v3(0, 2.4, 0.6)
                lock.eulerAngles.x = -0.6
                c.addChildNode(lock)
            }
        }
        for (i, b) in BRIDGES.enumerated() {
            let ax = wx(b.0), az = wz(b.1), bx2 = wx(b.2), bz = wz(b.3)
            let dx = bx2 - ax, dz = bz - az, len = sqrt(dx * dx + dz * dz)
            if open(i + 1) {
                let br = add(root, bx(CGFloat(len) + 0.6, 0.15, 0.75), col(0xa8743f), v3((ax + bx2) / 2, 0.55, (az + bz) / 2), rot: v3(0, -atan2(dz, dx), 0))
                for k in 0..<9 { add(br, bx(0.05, 0.16, 0.77), Pal.ink, v3(-len / 2 + Float(k) * len / 8, 0, 0), flat: true, name: "noline") }
                addOutline(br, width: 0.04)
            } else {
                for k in 0...6 {
                    let s = Float(k) / 6
                    add(root, cyl(0.12, 0.1), col(0x7f8a86), v3(ax + dx * s, 0.03, az + dz * s))
                }
            }
        }
        for n in NODES where open(n.isl) {
            let d = SCNNode()
            d.position = v3(wx(n.x), 0.67, wz(n.y))
            root.addChildNode(d)
            if n.id == "laden" {
                add(d, bx(0.9, 0.7, 0.8), Pal.red, v3(0, 0.35, 0))
                add(d, SCNPyramid(width: 1.1, height: 0.6, length: 1), Pal.cream, v3(0, 0.7, 0))
                add(d, bx(0.25, 0.4, 0.05), col(0x5c4425), v3(0, 0.2, 0.41))
                let l = label3D("Laden", size: 0.32)
                l.position = v3(0, 1.65, 0)
                l.eulerAngles.x = -0.55
                d.addChildNode(l)
            } else {
                let info = bossInfo(n.id)
                let ok = nodeOpen(n)
                add(d, SCNPyramid(width: 0.9, height: 1.1, length: 0.9), ok ? info.color : col(0x8a8070), v3(0, 0, 0))
                add(d, cyl(0.03, 0.7), Pal.ink, v3(0, 1.3, 0))
                add(d, bx(0.35, 0.22, 0.04), save.beaten[n.id] != nil ? Pal.gold : Pal.red, v3(0.18, 1.52, 0))
                if let g = save.beaten[n.id] {
                    let l = label3D(g, size: 0.4, color: col(0xffd84a))
                    l.position = v3(0, 2.0, 0)
                    l.eulerAngles.x = -0.55
                    d.addChildNode(l)
                } else if !ok {
                    let l = label3D("?", size: 0.5)
                    l.position = v3(0, 2.0, 0)
                    l.eulerAngles.x = -0.55
                    d.addChildNode(l)
                }
            }
            addOutline(d, width: 0.04)
        }
        hero.root.scale = v3(0.55, 0.55, 0.55)
        root.addChildNode(hero.root)
        let camera = SCNCamera()
        camera.fieldOfView = 48
        camera.zFar = 200
        cam.camera = camera
        root.addChildNode(cam)
    }

    func place(x: Float, y: Float, angle: Float, run: Float, moving: Bool) {
        let hx = wx(x), hz = wz(y)
        hero.root.position = v3(hx, 0.67, hz)
        hero.walk(angle: angle, run: run, moving: moving)
        let cx = clampf(hx, -6.5, 6.5), cz = clampf(hz, -4, 4)
        cam.position = v3(cx, 9, cz + 8)
        cam.look(at: v3(cx, 0, cz - 0.4))
    }

    func animate(_ dt: Float) {
        t += dt
        for (i, r) in ripples.enumerated() { r.position.y = 0.02 + sin(t * 1.5 + Float(i)) * 0.03; r.position.x += sin(t + Float(i)) * 0.002 }
        for (i, c) in clouds.enumerated() { c.position.y = 1.2 + sin(t + Float(i)) * 0.1 }
    }
}

final class TitleWorld {
    let scene = SCNScene()
    let cam = SCNNode()
    let hero = HeroModel()
    private var t: Float = 0

    init() {
        scene.background.contents = Arena.build("wiese", scene.rootNode)
        Arena.lights(scene.rootNode, dark: false)
        scene.rootNode.addChildNode(hero.root)
        hero.root.scale = v3(1.6, 1.6, 1.6)
        let c = SCNCamera()
        c.projectionDirection = .horizontal
        c.fieldOfView = 60
        c.zFar = 200
        cam.camera = c
        scene.rootNode.addChildNode(cam)
    }

    func update(_ dt: Float) {
        t += dt
        let x = sin(t * 0.9) * 4.5
        let face: Float = cos(t * 0.9) > 0 ? 1 : -1
        hero.root.position = v3(x, abs(sin(t * 6)) * 0.25, 1)
        hero.pose(face: face, run: t, duck: false, air: false, ax: face, ay: 0, t: t, dash: false)
        cam.position = v3(sin(t * 0.2) * 2, 3.2, 13)
        cam.look(at: v3(0, 2.2, 0))
    }
}

// MARK: - Game: owns the 3D view, the frame loop, input and all menus

final class Game: NSObject, ObservableObject {
    enum Mode { case title, map, fight }
    enum Panel: Equatable { case title, confirmNew, boss(String), shop, result(ResultInfo), death(DeathInfo), pause, end }

    @Published var mode: Mode = .title
    @Published var panel: Panel? = .title
    @Published var save = SaveData.load()
    @Published var hp = 3
    @Published var cards: Double = 0
    @Published var banner: String?
    @Published var subBanner: String?
    @Published var nearLabel: String?
    @Published var autoFire = true
    @Published var muted = false

    let view = SCNView()
    private var fight: Fight?
    private var map: MapWorld?
    private var titleWorld: TitleWorld?
    private var link: CADisplayLink?
    private var last: CFTimeInterval = 0

    // touch input, written by the SwiftUI controls
    var stick = CGPoint.zero
    var held = Set<String>()
    private var prev = Input()

    // map walking
    private var mx: Float = 150, my: Float = 385, mface: Float = 0, mrun: Float = 0, stepT: Float = 0
    private var target: (Float, Float)?
    private var near: MapNode?

    override init() {
        super.init()
        view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond = 60
        view.rendersContinuously = true
        view.isPlaying = true
        view.backgroundColor = .black
        let tap = UITapGestureRecognizer(target: self, action: #selector(tapped(_:)))
        view.addGestureRecognizer(tap)
        mx = save.mx
        my = save.my
        if !walkable(mx, my) { mx = 150; my = 385 }
        autoFire = GCKeyboard.coalesced == nil
        showTitle()
        let l = CADisplayLink(target: self, selector: #selector(step(_:)))
        l.add(to: .main, forMode: .common)
        link = l
    }

    // MARK: scenes

    func showTitle() {
        let tw = TitleWorld()
        titleWorld = tw
        view.scene = tw.scene
        view.pointOfView = tw.cam
        fight = nil
        mode = .title
        panel = .title
        banner = nil
    }

    func toMap() {
        let m = MapWorld(save: save, open: { [unowned self] in self.islOpen($0) }, nodeOpen: { [unowned self] in self.nodeOpen($0) })
        map = m
        m.place(x: mx, y: my, angle: mface, run: 0, moving: false)
        view.scene = m.scene
        view.pointOfView = m.cam
        fight?.cleanup()
        fight = nil
        mode = .map
        panel = nil
        banner = nil
        subBanner = nil
        Synth.shared.start()
    }

    func startFight(_ id: String) {
        fight?.cleanup()
        let f = Fight(info: bossInfo(id), weapon: save.weapon, heart: save.charm == "herz")
        fight = f
        view.scene = f.scene
        view.pointOfView = f.cam
        mode = .fight
        panel = nil
        hp = f.hp
        cards = 0
        Synth.shared.start()
    }

    func newGame() {
        save = SaveData()
        save.store()
        mx = 150; my = 385
        toMap()
    }

    func resume() { panel = nil }

    func restart() { if let f = fight { startFight(f.info.id) } }

    func toggleMute() {
        muted.toggle()
        Synth.shared.muted = muted
    }

    func buy(_ item: Item) {
        guard save.coins >= item.price, !save.owned.contains(item.id) else { return }
        save.coins -= item.price
        save.owned.append(item.id)
        save.store()
        Synth.shared.play(.coin)
    }

    func equip(_ item: Item) {
        if item.charm { save.charm = save.charm == item.id ? "" : item.id } else { save.weapon = item.id }
        save.store()
    }

    /// What Jump / Enter does while a menu is open.
    func primary() {
        guard let p = panel else { return }
        switch p {
        case .title: toMap()
        case .confirmNew: newGame()
        case .boss(let id): startFight(id)
        case .shop: toMap()
        case .result(let r): if r.id == "klecks" { panel = .end } else { toMap() }
        case .death(let d): startFight(d.id)
        case .pause: resume()
        case .end: toMap()
        }
    }

    // MARK: map rules

    func islOpen(_ i: Int) -> Bool {
        switch i {
        case 0: return true
        case 1: return save.beaten["rudi"] != nil && save.beaten["krake"] != nil
        default: return save.beaten["bohne"] != nil && save.beaten["zucker"] != nil
        }
    }

    func nodeOpen(_ n: MapNode) -> Bool { islOpen(n.isl) && (n.id != "klecks" || save.beaten["baron"] != nil) }

    func walkable(_ x: Float, _ y: Float) -> Bool {
        for (i, I) in ISLANDS.enumerated() where islOpen(i) {
            let a = (x - I.cx) / I.rx, b = (y - I.cy) / I.ry
            if a * a + b * b < 0.86 { return true }
        }
        for (i, br) in BRIDGES.enumerated() where islOpen(i + 1) {
            let dx = br.2 - br.0, dy = br.3 - br.1
            let k = clampf(((x - br.0) * dx + (y - br.1) * dy) / (dx * dx + dy * dy), 0, 1)
            if hypot(x - br.0 - dx * k, y - br.1 - dy * k) < 16 { return true }
        }
        return false
    }

    private func enter(_ n: MapNode) {
        save.mx = mx
        save.my = my
        save.store()
        target = nil
        held.removeAll()
        panel = n.id == "laden" ? .shop : .boss(n.id)
    }

    private func updateMap(_ dt: Float, _ k: Input, _ e: Input) {
        var dx: Float = (k.right ? 1 : 0) - (k.left ? 1 : 0)
        var dy: Float = (k.down ? 1 : 0) - (k.up ? 1 : 0)
        if dx != 0 || dy != 0 {
            target = nil
        } else if let tg = target {
            let ddx = tg.0 - mx, ddy = tg.1 - my, d = sqrt(ddx * ddx + ddy * ddy)
            if d < 4 { target = nil } else { dx = ddx / d; dy = ddy / d }
        }
        let m = sqrt(dx * dx + dy * dy)
        var moving = false
        if m > 0 {
            dx /= m; dy /= m
            let sp = 150 * dt, nx = mx + dx * sp, ny = my + dy * sp
            if walkable(nx, ny) { mx = nx; my = ny; moving = true }
            else if walkable(nx, my) { mx = nx; moving = true }
            else if walkable(mx, ny) { my = ny; moving = true }
            else { target = nil }
            mface = atan2(dx, dy)
            if moving {
                mrun += dt
                stepT -= dt
                if stepT <= 0 { stepT = 0.22; Synth.shared.play(.step) }
            }
        }
        near = NODES.first { nodeOpen($0) && hypot($0.x - mx, $0.y - my) < 36 }
        let label: String? = near.map { $0.id == "laden" ? "Tintenladen" : bossInfo($0.id).name }
        if label != nearLabel { nearLabel = label }
        map?.place(x: mx, y: my, angle: mface, run: mrun, moving: moving)
        if (e.jump || e.act), let n = near { enter(n) }
        if e.pause { panel = .pause }
    }

    @objc private func tapped(_ g: UITapGestureRecognizer) {
        guard mode == .map, panel == nil else { return }
        let p = g.location(in: view)
        let hits = view.hitTest(p, options: [SCNHitTestOption.searchMode: SCNHitTestSearchMode.closest.rawValue])
        guard let h = hits.first else { return }
        let w = h.worldCoordinates
        let tx = w.x * 40 + 480, ty = w.z * 40 + 270
        if let n = NODES.first(where: { nodeOpen($0) && hypot($0.x - tx, $0.y - ty) < 40 }) {
            if near?.id == n.id { enter(n); return }
            target = (n.x, n.y)
        } else {
            target = (tx, ty)
        }
    }

    // MARK: input

    private func readInput() -> Input {
        var i = Input()
        let dz: CGFloat = 0.35
        i.left = stick.x < -dz
        i.right = stick.x > dz
        i.up = stick.y < -dz
        i.down = stick.y > dz
        i.jump = held.contains("jump")
        i.dash = held.contains("dash")
        i.ex = held.contains("ex")
        if let kb = GCKeyboard.coalesced?.keyboardInput {
            func p(_ c: GCKeyCode) -> Bool { kb.button(forKeyCode: c)?.isPressed ?? false }
            i.left = i.left || p(.leftArrow) || p(.keyA)
            i.right = i.right || p(.rightArrow) || p(.keyD)
            i.up = i.up || p(.upArrow) || p(.keyW)
            i.down = i.down || p(.downArrow) || p(.keyS)
            i.jump = i.jump || p(.spacebar) || p(.keyZ) || p(.keyK)
            i.shoot = i.shoot || p(.keyX) || p(.keyJ)
            i.dash = i.dash || p(.leftShift) || p(.rightShift) || p(.keyL)
            i.ex = i.ex || p(.keyV) || p(.keyI)
            i.lock = i.lock || p(.keyC)
            i.act = i.act || p(.returnOrEnter)
            i.pause = i.pause || p(.escape) || p(.keyP)
        }
        if let gp = GCController.current?.extendedGamepad {
            let x = gp.leftThumbstick.xAxis.value, y = gp.leftThumbstick.yAxis.value
            i.left = i.left || x < -0.4 || gp.dpad.left.isPressed
            i.right = i.right || x > 0.4 || gp.dpad.right.isPressed
            i.up = i.up || y > 0.4 || gp.dpad.up.isPressed
            i.down = i.down || y < -0.4 || gp.dpad.down.isPressed
            i.jump = i.jump || gp.buttonA.isPressed
            i.shoot = i.shoot || gp.buttonX.isPressed || gp.rightTrigger.isPressed
            i.dash = i.dash || gp.buttonB.isPressed || gp.rightShoulder.isPressed
            i.ex = i.ex || gp.buttonY.isPressed
            i.lock = i.lock || gp.leftShoulder.isPressed || gp.leftTrigger.isPressed
            i.pause = i.pause || gp.buttonMenu.isPressed
        }
        return i
    }

    // MARK: frame loop

    @objc private func step(_ l: CADisplayLink) {
        let now = l.timestamp
        let dt = Float(min(1.0 / 30, last == 0 ? 1.0 / 60 : now - last))
        last = now
        let k = readInput()
        var e = Input()
        e.left = k.left && !prev.left
        e.right = k.right && !prev.right
        e.up = k.up && !prev.up
        e.down = k.down && !prev.down
        e.jump = k.jump && !prev.jump
        e.dash = k.dash && !prev.dash
        e.ex = k.ex && !prev.ex
        e.act = k.act && !prev.act
        e.pause = k.pause && !prev.pause
        prev = k

        if panel != nil {
            if e.jump || e.act { primary() }
            else if e.pause, panel == .pause { resume() }
        }

        switch mode {
        case .title:
            titleWorld?.update(dt)
        case .map:
            map?.animate(dt)
            if panel == nil { updateMap(dt, k, e) }
        case .fight:
            if let f = fight, panel == nil {
                f.autoFire = autoFire
                f.update(dt, k, e)
                publish(f)
                if e.pause { panel = .pause }
                if f.outcome != .none { finish(f) }
            }
        }
        Synth.shared.tempo = mode == .fight ? 0.18 : 0.22
        Synth.shared.music(Double(dt))
    }

    private func publish(_ f: Fight) {
        if hp != f.hp { hp = f.hp }
        let c = (Double(f.cards) * 10).rounded() / 10
        if c != cards { cards = c }
        var b: String? = nil, s: String? = nil
        if f.intro > 1.1 { b = f.info.name; s = f.info.sub }
        else if f.intro > 0 { b = "Kleckst los!" }
        else if f.ko { b = "AUSGEKLECKST!" }
        else if f.dead > 0.2 { b = "Ausgelaufen …" }
        if b != banner { banner = b }
        if s != subBanner { subBanner = s }
    }

    private func finish(_ f: Fight) {
        let info = f.info
        banner = nil
        subBanner = nil
        if f.outcome == .lose {
            let prog = Double(1 - max(0, f.boss.hp) / f.boss.maxHP)
            panel = .death(DeathInfo(id: info.id, name: info.name, progress: prog, marks: info.ph.map { 1 - Double($0) }))
            return
        }
        let t = f.time
        let tp = t < info.par ? 2 : (t < info.par * 1.5 ? 1 : 0)
        let score = tp + min(3, f.hp) + min(3, f.parries) + min(3, f.exUsed)
        let grade: String
        switch score {
        case 10...: grade = "A+"
        case 8...9: grade = "A"
        case 7: grade = "A-"
        case 6: grade = "B+"
        case 5: grade = "B"
        case 4: grade = "B-"
        case 2...3: grade = "C"
        default: grade = "D"
        }
        let order = ["D", "C", "B-", "B", "B+", "A-", "A", "A+"]
        let first = save.beaten[info.id] == nil
        var coins = 0
        if first && info.id != "klecks" { coins = 2; save.coins += 2 }
        if first || (order.firstIndex(of: grade) ?? 0) > (order.firstIndex(of: save.beaten[info.id] ?? "D") ?? 0) {
            save.beaten[info.id] = grade
        }
        save.store()
        if coins > 0 { Synth.shared.play(.coin) }
        let secs = Int(t)
        panel = .result(ResultInfo(id: info.id, name: info.name, time: String(format: "%d:%02d", secs / 60, secs % 60), hp: f.hp, parries: f.parries, ex: f.exUsed, coins: coins, grade: grade))
    }
}
