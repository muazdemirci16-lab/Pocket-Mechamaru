import SceneKit
import UIKit

struct BossInfo {
    let id: String
    let name: String
    let sub: String
    let island: Int
    let arena: String
    let hp: Float
    let par: Float
    let ph: [Float]
    let color: UIColor
}

let BOSSES: [BossInfo] = [
    BossInfo(id: "rudi", name: "Radier-Rudi", sub: "der Radiergummi-Rüpel", island: 0, arena: "wiese", hp: 1500, par: 100, ph: [0.6, 0.28], color: col(0xe7929c)),
    BossInfo(id: "krake", name: "Madame Krake", sub: "die Dame vom Tintenteich", island: 0, arena: "teich", hp: 1700, par: 110, ph: [0.55, 0.25], color: col(0x6a4fa0)),
    BossInfo(id: "bohne", name: "Barista Bohne", sub: "der überbrühte Kaffeekoch", island: 1, arena: "cafe", hp: 1750, par: 110, ph: [0.55, 0.25], color: col(0x7a4a2a)),
    BossInfo(id: "zucker", name: "Die Zucker-Zwillinge", sub: "Krümel & Kristall", island: 1, arena: "kueche", hp: 1800, par: 110, ph: [0.5, 0.2], color: col(0xe9e4da)),
    BossInfo(id: "baron", name: "Bleistift-Baron", sub: "General der spitzen Feder", island: 2, arena: "schreibtisch", hp: 1850, par: 115, ph: [0.55, 0.25], color: col(0xe8b93a)),
    BossInfo(id: "klecks", name: "König Klecks", sub: "Herrscher über alle Farben", island: 2, arena: "thron", hp: 2600, par: 140, ph: [0.65, 0.3], color: col(0x2a2140))
]

func bossInfo(_ id: String) -> BossInfo { BOSSES.first { $0.id == id } ?? BOSSES[0] }

func makeBoss(_ info: BossInfo, _ f: Fight) -> Boss {
    switch info.id {
    case "rudi": return Rudi(info: info, f: f)
    case "krake": return Krake(info: info, f: f)
    case "bohne": return Bohne(info: info, f: f)
    case "zucker": return Zucker(info: info, f: f)
    case "baron": return Baron(info: info, f: f)
    default: return Klecks(info: info, f: f)
    }
}

struct Circle { var x: Float; var y: Float; var r: Float }

class Boss {
    let info: BossInfo
    unowned let f: Fight
    var hp: Float
    let maxHP: Float
    var phase = 0
    var x: Float = 0, y: Float = 0, sq: Float = 1, arm: Float = 0, mouth: Float = 0, flash: Float = 0
    let root = SCNNode()
    var eyes: [(SCNNode, SCNNode, Float)] = []
    // hopping
    var hop = false
    var ht: Float = 0, hd: Float = 1, hh: Float = 3, x0: Float = 0, x1: Float = 0

    init(info: BossInfo, f: Fight) {
        self.info = info
        self.f = f
        hp = info.hp
        maxHP = info.hp
    }

    var alive: Bool { hp > 0 && !f.ko && f.boss === self }
    func update(_ dt: Float) {}
    func hits() -> [Circle] { [] }
    func onPhase(_ n: Int) {}
    func sync(_ dt: Float) { root.position = v3(x, y, 0) }

    func addEye(_ parent: SCNNode, _ p: SCNVector3, _ r: Float) {
        let (h, pu) = eye(parent, p, r)
        eyes.append((h, pu, r))
    }

    func look() {
        for (h, pu, r) in eyes {
            let w = h.convertPosition(SCNVector3Zero, to: nil)
            let dx = f.px - w.x, dy = f.py + 0.6 - w.y
            let m = max(0.001, sqrt(dx * dx + dy * dy))
            pu.position = v3(dx / m * r * 0.3, dy / m * r * 0.3, r * 0.42)
        }
    }

    func startHop(_ dur: Float, _ h: Float, _ minX: Float, _ maxX: Float) {
        hop = true; ht = 0; hd = dur; hh = h; x0 = x
        var tx = clampf(f.px + rnd(-0.8, 0.8), minX, maxX)
        if abs(tx - x) < 2.2 { tx = x < 0 ? x + 5 : x - 5 }
        x1 = clampf(tx, minX, maxX)
        Synth.shared.play(.boing)
    }

    func stepHop(_ dt: Float, _ land: () -> Void) {
        ht += dt
        let k = min(1, ht / hd)
        x = x0 + (x1 - x0) * k
        y = sin(.pi * k) * hh
        sq = k < 0.2 ? 0.88 : 1.08
        if k >= 1 {
            hop = false; y = 0; sq = 0.7
            f.shake = 0.25
            Synth.shared.play(.thud)
            land()
        }
    }

    func arms(_ parent: SCNNode, shoulder: Float, at y: Float, len: Float, r: CGFloat) -> (SCNNode, SCNNode) {
        let l = SCNNode(), rr = SCNNode()
        l.position = v3(-shoulder, y, 0.1)
        rr.position = v3(shoulder, y, 0.1)
        for (n, d) in [(l, Float(-1)), (rr, Float(1))] {
            parent.addChildNode(n)
            limb(n, v3(0, 0, 0), v3(d * len * 0.45, -len * 0.8, 0.1), r: r)
            glove(n, v3(d * len * 0.5, -len * 0.9, 0.12), r * 1.6)
        }
        return (l, rr)
    }
}

// MARK: - Radier-Rudi: a hopping eraser brute

final class Rudi: Boss {
    let bodyN = SCNNode()
    var armL = SCNNode(), armR = SCNNode()
    var sc: Float = 1, tsc: Float = 1, w: Float = 1.6, rain: Float = 2.5

    override init(info: BossInfo, f: Fight) {
        super.init(info: info, f: f)
        x = 4.7
        root.addChildNode(bodyN)
        for d in [Float(-1), Float(1)] {
            limb(bodyN, v3(d * 0.6, 0.6, 0), v3(d * 0.75, 0.12, 0), r: 0.13)
            add(bodyN, sph(0.24), Pal.shoe, v3(d * 0.8, 0.12, 0.15), scale: v3(1.2, 0.62, 1.5))
        }
        add(bodyN, bx(2.5, 2.05, 1.5, 0.3), col(0xe7929c), v3(0, 1.6, 0))
        add(bodyN, bx(2.58, 0.8, 1.58, 0.22), col(0x5f86c2), v3(0, 2.25, 0))
        add(bodyN, bx(1.6, 0.09, 0.02), Pal.cream, v3(0, 2.25, 0.8), flat: true, name: "noline")
        addEye(bodyN, v3(-0.45, 1.65, 0.76), 0.3)
        addEye(bodyN, v3(0.45, 1.65, 0.76), 0.3)
        add(bodyN, bx(0.55, 0.11, 0.12), Pal.ink, v3(-0.45, 2.03, 0.8), rot: v3(0, 0, -0.3), flat: true)
        add(bodyN, bx(0.55, 0.11, 0.12), Pal.ink, v3(0.45, 2.03, 0.8), rot: v3(0, 0, 0.3), flat: true)
        add(bodyN, bx(0.95, 0.32, 0.1, 0.06), .white, v3(0, 1.02, 0.76))
        for i in 0..<4 { add(bodyN, bx(0.03, 0.32, 0.12), Pal.ink, v3(-0.3 + Float(i) * 0.2, 1.02, 0.77), flat: true, name: "noline") }
        (armL, armR) = arms(bodyN, shoulder: 1.3, at: 1.6, len: 1.0, r: 0.12)
        addOutline(bodyN, width: 0.05)
    }

    override func onPhase(_ n: Int) {
        tsc = [1, 0.82, 0.66][min(n, 2)]
        f.burst(x, y + 1.5, 20, col(0xe7929c), 5, 0.14)
    }

    override func update(_ dt: Float) {
        sc += (tsc - sc) * dt * 3
        arm -= dt
        if hop { stepHop(dt) { land() }; return }
        sq += (1 - sq) * dt * 8
        w -= dt
        if w <= 0 { startHop(0.95 - 0.1 * Float(phase), 3.8, -5.7, 5.7) }
        if phase > 0 {
            rain -= dt
            if rain <= 0 {
                rain = 3.4 - Float(phase) * 0.7
                let pk = Int.random(in: 0..<5)
                for i in 0..<5 {
                    f.shoot(.shave, rnd(-7.3, 7.3), rnd(8.5, 11), 0, -1, r: 0.17, g: 4, pink: i == pk, spin: rnd(-5, 5))
                }
            }
        }
    }

    private func land() {
        let sp = 4.3 + 1.2 * Float(phase)
        for d in [Float(-1), Float(1)] { f.shoot(.crumb, x + d * sc, 0.19, d * sp, 0, r: 0.19, spin: -d * 8) }
        f.later(0.45) { [weak self] in
            guard let self = self, self.alive else { return }
            let n = 2 + self.phase
            let pk = Int.random(in: 0..<n)
            let pinkOn = Float.random(in: 0...1) < 0.75
            for i in 0..<n {
                let tx = clampf(self.f.px + (Float(i) - Float(n - 1) / 2) * 1.5, -7.5, 7.5)
                self.f.lob(.crumb, self.x, self.y + 2 * self.sc, tx, 1.05, r: 0.2, pink: i == pk && pinkOn, spin: 7)
            }
            self.arm = 0.4
            Synth.shared.play(.throwIt)
        }
        w = [1.3, 1.0, 0.75][min(phase, 2)]
    }

    override func hits() -> [Circle] { [Circle(x: x, y: y + 1.42 * sc, r: 1.13 * sc)] }

    override func sync(_ dt: Float) {
        root.position = v3(x, y, 0)
        bodyN.scale = v3(sc * (2 - sq), sc * sq, sc)
        armL.eulerAngles.z = arm > 0 ? -2.4 : sin(f.t * 10) * 0.25
        armR.eulerAngles.z = -sin(f.t * 10) * 0.25
    }
}

// MARK: - Madame Krake: an octopus lady in the ink pond

final class Krake: Boss {
    let head = SCNNode()
    var tents: [[SCNNode]] = []
    var lips = SCNNode(), open = SCNNode()
    var v: Float = 1.6, tn: Float = 3.6, n = 0, rn: Float = 0

    override init(info: BossInfo, f: Fight) {
        super.init(info: info, f: f)
        x = 5.3; y = 2.53
        root.addChildNode(head)
        for _ in 0..<5 {
            var seg: [SCNNode] = []
            for j in 0..<8 {
                let s = add(root, sph(CGFloat(0.42 - Float(j) * 0.03)), col(0x5a4290), v3(0, 0, 0))
                addOutline(s, width: 0.04)
                seg.append(s)
            }
            tents.append(seg)
        }
        add(head, sph(1.75), Pal.purple, v3(0, 0, 0), scale: v3(1, 1.15, 0.95))
        for (sx, sy, sz) in [(Float(0.7), Float(-0.8), Float(1.3)), (0.9, 0.5, 1.2), (-1.2, 0.2, 1.0)] {
            add(head, sph(0.18), col(0x8a6dc0), v3(sx, sy, sz), scale: v3(1, 1, 0.4), flat: true, name: "noline")
        }
        addEye(head, v3(-0.8, 0.15, 1.42), 0.38)
        addEye(head, v3(0.15, 0.15, 1.55), 0.38)
        for ex in [Float(-0.8), Float(0.15)] {
            for k in -1...1 { add(head, bx(0.05, 0.22, 0.05), Pal.ink, v3(ex + Float(k) * 0.15, 0.62, 1.5), rot: v3(0, 0, Float(k) * -0.3), flat: true, name: "noline") }
        }
        add(head, sph(0.26), col(0xff8ca0), v3(-1.2, -0.4, 1.2), scale: v3(1, 0.6, 0.4), flat: true, name: "noline")
        add(head, sph(0.26), col(0xff8ca0), v3(0.55, -0.4, 1.45), scale: v3(1, 0.6, 0.4), flat: true, name: "noline")
        lips = add(head, sph(0.3), Pal.red, v3(-0.5, -0.82, 1.42), scale: v3(1.3, 0.45, 0.6))
        open = add(head, sph(0.32), col(0x3a0a12), v3(-0.5, -0.85, 1.45), scale: v3(1.1, 0.9, 0.5))
        open.isHidden = true
        let hat = SCNNode()
        hat.position = v3(0.2, 1.85, 0)
        hat.eulerAngles.z = -0.15
        head.addChildNode(hat)
        add(hat, cyl(1.65, 0.12), col(0x2b2240), v3(0, 0, 0))
        add(hat, cyl(0.85, 0.95), col(0x3b2f5a), v3(0, 0.5, 0))
        add(hat, cyl(0.87, 0.22), Pal.pink, v3(0, 0.2, 0))
        add(hat, sph(0.26), Pal.pink, v3(0.7, 0.3, 0.55))
        add(hat, sph(0.1), col(0xffd84a), v3(0.75, 0.32, 0.78))
        add(hat, sph(0.6), Pal.cream, v3(-0.6, 1.25, 0), scale: v3(0.25, 1, 0.08), rot: v3(0, 0, 0.5))
        addOutline(head, width: 0.05)
    }

    override func onPhase(_ n: Int) { f.shake = 0.17 }

    override func update(_ dt: Float) {
        y = 2.53 + sin(f.t * (1.4 + Float(phase) * 0.5)) * (0.2 + Float(phase) * 0.37)
        mouth -= dt
        v -= dt
        if v <= 0 {
            n += 1
            if phase == 1 {
                let cnt = 10, o = rnd(0, TAU), pk = Int.random(in: 0..<cnt)
                for i in 0..<cnt {
                    let a = o + Float(i) / Float(cnt) * TAU
                    f.shoot(.ink, x - 0.33, y - 0.5, cos(a) * 3.8, sin(a) * 3.8, r: 0.2, pink: i == pk)
                }
                mouth = 0.35
                Synth.shared.play(.spit)
                v = 2.1
            } else {
                let pk = n % 3 == 0
                for i in 0..<3 {
                    f.later(Float(i) * 0.2) { [weak self] in
                        guard let self = self, self.alive else { return }
                        let a = self.f.angleTo(self.x - 0.83, self.y - 0.75) + rnd(-0.08, 0.08)
                        self.f.shoot(.ink, self.x - 0.83, self.y - 0.75, cos(a) * 6.2, sin(a) * 6.2, r: 0.2, pink: pk && i == 2)
                        self.mouth = 0.22
                        Synth.shared.play(.spit)
                    }
                }
                v = phase == 2 ? 2.3 : 1.8
            }
        }
        tn -= dt
        if tn <= 0 && phase < 2 {
            tn = phase > 0 ? 3.4 : 4.4
            slam(f.px)
            if phase == 1 { slam(rnd(-7, 2.3)) }
        }
        if phase == 2 {
            rn -= dt
            if rn <= 0 {
                rn = 0.3
                f.shoot(.ink, rnd(-7.5, 3.3), 8.8, 0, -2.3, r: 0.17, g: 8.3, pink: Float.random(in: 0...1) < 0.08)
            }
        }
    }

    private func slam(_ px: Float) {
        let cx = clampf(px, -7.3, 7.3)
        f.warnGround(cx, 1.33, 0.8) { [weak self] in
            guard let self = self else { return }
            self.f.hazard(.tent, x: cx - 0.57, y: 0, w: 1.13, h: 4.33, t: 0.75)
            self.f.shake = 0.1
            Synth.shared.play(.thud)
        }
    }

    override func hits() -> [Circle] { [Circle(x: x, y: y, r: 1.6), Circle(x: x - 0.33, y: 0.92, r: 1.0)] }

    override func sync(_ dt: Float) {
        root.position = v3(x, 0, -0.6)
        head.position = v3(0, y, 0)
        lips.isHidden = mouth > 0
        open.isHidden = mouth <= 0
        for (i, seg) in tents.enumerated() {
            let fi = Float(i)
            for (j, s) in seg.enumerated() {
                let k = Float(j) / 7
                let bx0 = -1.1 + fi * 0.55, bx1 = -2.4 + fi * 1.0
                let wig = sin(f.t * 3 + fi + k * 3) * 0.45 * k
                s.position = v3(bx0 + (bx1 - bx0) * k + wig, (y - 1.4) * (1 - k) + 0.2 * k, 0.3 + k * 0.6)
            }
        }
    }
}

// MARK: - Barista Bohne: a coffee bean that throws cups

final class Bohne: Boss {
    let bodyN = SCNNode()
    var armL = SCNNode(), armR = SCNNode()
    var cupInHand = SCNNode()
    var c: Float = 1.3, v: Float = 3.5, n = 0, w: Float = 1.5, e: Float = 2

    override init(info: BossInfo, f: Fight) {
        super.init(info: info, f: f)
        x = 5.3
        root.addChildNode(bodyN)
        for d in [Float(-1), Float(1)] {
            limb(bodyN, v3(d * 0.5, 0.9, 0), v3(d * 0.65, 0.12, 0), r: 0.13)
            add(bodyN, sph(0.24), Pal.shoe, v3(d * 0.68, 0.12, 0.15), scale: v3(1.2, 0.62, 1.5))
        }
        add(bodyN, sph(1), col(0x6b4226), v3(0, 2.5, 0), scale: v3(1.3, 1.8, 1.05))
        add(bodyN, cap(0.07, 2.8), col(0x4a2c18), v3(0.05, 2.6, 1.0), rot: v3(-0.1, 0, 0.18), flat: true, name: "noline")
        add(bodyN, bx(1.8, 1.0, 0.1, 0.05), .white, v3(0, 1.5, 0.82), rot: v3(-0.35, 0, 0))
        addEye(bodyN, v3(-0.42, 3.25, 0.82), 0.3)
        addEye(bodyN, v3(0.42, 3.25, 0.82), 0.3)
        add(bodyN, cap(0.12, 0.9), Pal.ink, v3(-0.4, 2.78, 0.98), rot: v3(0, 0, 1.2), flat: true)
        add(bodyN, cap(0.12, 0.9), Pal.ink, v3(0.4, 2.78, 0.98), rot: v3(0, 0, -1.2), flat: true)
        add(bodyN, cyl(0.62, 0.42), Pal.red, v3(0, 4.35, 0))
        add(bodyN, cyl(0.8, 0.08), Pal.red, v3(0, 4.15, 0.1))
        (armL, armR) = arms(bodyN, shoulder: 1.2, at: 2.6, len: 1.0, r: 0.12)
        cupInHand = add(armL, cyl(0.25, 0.4), .white, v3(-0.55, -1.15, 0.2))
        addOutline(bodyN, width: 0.05)
    }

    override func onPhase(_ n: Int) { f.shake = 0.17; f.burst(x, 2.5, 16, col(0x7a4a2a), 4.5, 0.12) }

    override func update(_ dt: Float) {
        arm -= dt
        c -= dt
        if c <= 0 {
            n += 1
            c = [1.5, 1.8, 1.7][min(phase, 2)]
            arm = 0.35
            Synth.shared.play(.throwIt)
            let pk = n % 4 == 0
            var splash: ((EShot) -> Void)? = nil
            if !pk {
                splash = { [weak self] s in
                    guard let self = self else { return }
                    Synth.shared.play(.splash)
                    for vx in [Float(-2.8), 0, 2.8] { self.f.shoot(.drop, s.x, 0.25, vx, 8, r: 0.12, g: 21.7, ground: true) }
                }
            }
            f.lob(.cup, x - 1, y + 4, clampf(f.px + rnd(-0.7, 0.7), -7.5, 3.6), 1, r: 0.27, pink: pk, spin: 6, land: splash)
        }
        v -= dt
        if v <= 0 && phase < 2 {
            v = 4.2
            for cx in [clampf(f.px, -7.3, 3.6), rnd(-7.3, 3.6)] {
                f.warnGround(cx, 1.17, 0.9) { [weak self] in
                    self?.f.hazard(.steam, x: cx - 0.5, y: 0, w: 1, h: 5.5, t: 0.85)
                    Synth.shared.play(.splash)
                }
            }
        }
        if phase >= 1 {
            e -= dt
            if e <= 0 {
                e = 2.6
                let a0 = f.angleTo(x - 0.67, y + 2.5)
                for i in 0..<5 {
                    f.later(Float(i) * 0.09) { [weak self] in
                        guard let self = self, self.alive else { return }
                        let a = a0 + Float(i - 2) * 0.12
                        self.f.shoot(.bean, self.x - 0.67, self.y + 2.5, cos(a) * 8.3, sin(a) * 8.3, r: 0.15, spin: 9)
                    }
                }
                Synth.shared.play(.spit)
            }
        }
        if phase == 2 {
            w -= dt
            if w <= 0 {
                w = 2.3
                f.hazard(.wave, x: x - 1.8, y: 0, w: 0.83, h: 0.97, t: 5, vx: -7.2)
                Synth.shared.play(.splash)
            }
        }
    }

    override func hits() -> [Circle] { [Circle(x: x, y: 2.5, r: 1.43), Circle(x: x, y: 0.92, r: 0.87)] }

    override func sync(_ dt: Float) {
        let jit: Float = phase >= 1 ? rnd(-0.03, 0.03) : 0
        root.position = v3(x + jit, y, 0)
        armL.eulerAngles.z = arm > 0 ? -2.5 : sin(f.t * 6) * 0.15
        cupInHand.isHidden = arm > 0
        armR.eulerAngles.z = -sin(f.t * 6) * 0.15
    }
}

// MARK: - The sugar twins: two bouncing cubes that merge into one

final class Zucker: Boss {
    struct Cube { var x: Float; var y: Float; var vx: Float; var vy: Float; var fire: Float; let node: SCNNode }
    var cubes: [Cube] = []
    let bigN = SCNNode()
    let bigCube = SCNNode()
    var big = false, merge: Float = 0, w: Float = 1, rain: Float = 0

    static func cubeNode(_ side: Float, bow: Bool, crackable: Bool) -> SCNNode {
        let n = SCNNode()
        add(n, bx(CGFloat(side), CGFloat(side), CGFloat(side), CGFloat(side) * 0.08), Pal.white, v3(0, 0, 0))
        for i in 0..<6 { add(n, sph(CGFloat(side) * 0.03), col(0xd8d2c4), v3(side * (Float(i * 37 % 10) / 10 - 0.5) * 0.8, side * (Float(i * 53 % 10) / 10 - 0.5) * 0.8, side / 2 + 0.01), flat: true, name: "noline") }
        add(n, crescent(CGFloat(side) * 0.16, thick: CGFloat(side) * 0.05), Pal.ink, v3(0, -side * 0.12, side / 2 + 0.02), flat: true, name: "noline")
        if bow {
            add(n, SCNCone(topRadius: 0, bottomRadius: CGFloat(side) * 0.16, height: CGFloat(side) * 0.3), Pal.pink, v3(side * 0.1, side * 0.55, 0.1), rot: v3(0, 0, .pi / 2))
            add(n, SCNCone(topRadius: 0, bottomRadius: CGFloat(side) * 0.16, height: CGFloat(side) * 0.3), Pal.pink, v3(side * 0.4, side * 0.55, 0.1), rot: v3(0, 0, -.pi / 2))
        }
        return n
    }

    override init(info: BossInfo, f: Fight) {
        super.init(info: info, f: f)
        let a = Zucker.cubeNode(1.33, bow: true, crackable: false)
        let b = Zucker.cubeNode(1.33, bow: false, crackable: false)
        for (node, side) in [(a, Float(1.33)), (b, Float(1.33))] {
            addEye(node, v3(-side * 0.18, side * 0.08, side / 2), side * 0.13)
            addEye(node, v3(side * 0.18, side * 0.08, side / 2), side * 0.13)
            addOutline(node, width: 0.04)
            f.scene.rootNode.addChildNode(node)
        }
        cubes = [Cube(x: -3, y: 4.2, vx: 3.8, vy: 3.2, fire: 2, node: a), Cube(x: 3.7, y: 2.03, vx: -3.6, vy: -3.8, fire: 1.2, node: b)]
        let bc = Zucker.cubeNode(2.75, bow: true, crackable: true)
        bigCube.addChildNode(bc)
        bigCube.position = v3(0, 1.42, 0)
        addEye(bc, v3(-0.5, 0.22, 1.38), 0.36)
        addEye(bc, v3(0.5, 0.22, 1.38), 0.36)
        bigN.addChildNode(bigCube)
        for d in [Float(-1), Float(1)] {
            limb(bigN, v3(d * 0.6, 0.2, 0), v3(d * 0.75, 0.05, 0), r: 0.14)
            add(bigN, sph(0.24), Pal.shoe, v3(d * 0.8, 0.08, 0.2), scale: v3(1.2, 0.6, 1.5))
        }
        addOutline(bigN, width: 0.05)
        root.addChildNode(bigN)
        bigN.isHidden = true
    }

    override func onPhase(_ n: Int) {
        if n == 1 { merge = 1.3 } else { f.shake = 0.2; f.burst(x, 1.5, 20, .white, 5, 0.12) }
    }

    override func update(_ dt: Float) {
        if merge > 0 {
            merge -= dt
            for i in cubes.indices {
                cubes[i].x += (0 - cubes[i].x) * dt * 3
                cubes[i].y += (1.83 - cubes[i].y) * dt * 3
            }
            if merge <= 0 {
                big = true; x = 0; y = 0; sq = 0.6; w = 1
                f.shake = 0.25
                Synth.shared.play(.thud)
                f.burst(0, 1.5, 24, .white, 5.3, 0.13)
            }
            return
        }
        if !big {
            for i in cubes.indices {
                cubes[i].x += cubes[i].vx * dt
                cubes[i].y += cubes[i].vy * dt
                if (cubes[i].x < -7.25 && cubes[i].vx < 0) || (cubes[i].x > 7.25 && cubes[i].vx > 0) { cubes[i].vx *= -1 }
                if (cubes[i].y < 0.7 && cubes[i].vy < 0) || (cubes[i].y > 6.3 && cubes[i].vy > 0) { cubes[i].vy *= -1 }
                cubes[i].fire -= dt
                if cubes[i].fire <= 0 {
                    cubes[i].fire = 2.4
                    let o: Float = Float.random(in: 0...1) < 0.5 ? 0 : .pi / 4
                    let pk = Float.random(in: 0...1) < 0.4 ? Int.random(in: 0..<4) : -1
                    for k in 0..<4 {
                        let a = o + Float(k) * .pi / 2
                        f.shoot(.sugar, cubes[i].x, cubes[i].y, cos(a) * 5, sin(a) * 5, r: 0.17, pink: k == pk, spin: 5)
                    }
                    Synth.shared.play(.ding)
                }
            }
            return
        }
        if hop {
            stepHop(dt) {
                for d in [Float(-1), Float(1)] {
                    f.hazard(.sugarwave, x: x + d * 1.5 - (d < 0 ? 0.67 : 0), y: 0, w: 0.67, h: 0.67, t: 4, vx: d * (6.3 + 0.67 * Float(phase)))
                }
                let pk = Float.random(in: 0...1) < 0.6
                for i in 0..<5 {
                    f.shoot(.sugar, x, 2.83, rnd(-5, 5), rnd(8.7, 12), r: 0.17, g: 18.3, pink: pk && i == 0, spin: 6, ground: true)
                }
                w = phase == 2 ? 0.8 : 1.2
            }
            return
        }
        sq += (1 - sq) * dt * 8
        w -= dt
        if w <= 0 { startHop(phase == 2 ? 0.8 : 0.95, 4.2, -6, 6) }
        if phase == 2 {
            rain -= dt
            if rain <= 0 {
                rain = 0.45
                f.shoot(.sugar, rnd(-7.5, 7.5), 8.8, 0, -1.7, r: 0.15, g: 7, pink: Float.random(in: 0...1) < 0.08, spin: 4)
            }
        }
    }

    override func hits() -> [Circle] {
        big ? [Circle(x: x, y: y + 1.42 * sq, r: 1.37)] : cubes.map { Circle(x: $0.x, y: $0.y, r: 0.67) }
    }

    override func sync(_ dt: Float) {
        for c in cubes {
            c.node.isHidden = big
            c.node.position = v3(c.x, c.y, 0)
            c.node.eulerAngles = v3(0.15, sin(f.t * 2 + c.x) * 0.4, sin(f.t * 4 + c.x) * 0.12)
        }
        bigN.isHidden = !big
        root.position = v3(x, y, 0)
        bigN.scale = v3(2 - sq, sq, 1)
        bigCube.eulerAngles.y = sin(f.t * 1.5) * 0.25
    }
}

// MARK: - Bleistift-Baron: a pencil general

final class Baron: Boss {
    let pen = SCNNode()
    var armL = SCNNode(), armR = SCNNode()
    var legs: [SCNNode] = []
    var v: Float = 1.6, n = 0, dr: Float = 1.5, sp: Float = 2.5, d: Float = 2, dive: Float = 0, horiz = false

    override init(info: BossInfo, f: Fight) {
        super.init(info: info, f: f)
        x = 5.5
        root.addChildNode(pen)
        pen.scale = v3(0.85, 0.85, 0.85)
        for dd in [Float(-1), Float(1)] {
            let l = SCNNode()
            l.position = v3(dd * 0.27, 0.85, 0)
            pen.addChildNode(l)
            limb(l, v3(0, 0, 0), v3(dd * 0.1, -0.72, 0), r: 0.12)
            add(l, sph(0.22), Pal.shoe, v3(dd * 0.12, -0.75, 0.14), scale: v3(1.2, 0.6, 1.5))
            legs.append(l)
        }
        add(pen, cyl(0.55, 0.7), col(0xe88a9a), v3(0, 1.2, 0))
        add(pen, cyl(0.6, 0.3), col(0xb8b8b8), v3(0, 1.7, 0))
        add(pen, cyl(0.58, 2.5, seg: 6), col(0xe8b93a), v3(0, 3.1, 0))
        add(pen, SCNCone(topRadius: 0.12, bottomRadius: 0.58, height: 0.85), col(0xe9c79a), v3(0, 4.77, 0))
        add(pen, SCNCone(topRadius: 0, bottomRadius: 0.13, height: 0.3), col(0x444444), v3(0, 5.33, 0))
        addEye(pen, v3(-0.22, 3.75, 0.5), 0.22)
        addEye(pen, v3(0.24, 3.75, 0.5), 0.24)
        add(pen, SCNTorus(ringRadius: 0.27, pipeRadius: 0.04), Pal.gold, v3(0.24, 3.75, 0.62), rot: v3(.pi / 2, 0, 0))
        limb(pen, v3(0.5, 3.6, 0.6), v3(0.55, 3.0, 0.62), r: 0.015, c: Pal.gold)
        add(pen, cap(0.1, 0.75), Pal.ink, v3(-0.3, 3.35, 0.6), rot: v3(0, 0, 1.25), flat: true)
        add(pen, cap(0.1, 0.75), Pal.ink, v3(0.3, 3.35, 0.6), rot: v3(0, 0, -1.25), flat: true)
        for i in 0..<3 { add(pen, sph(0.08), Pal.gold, v3(0, 2.8 - Float(i) * 0.35, 0.58)) }
        (armL, armR) = arms(pen, shoulder: 0.62, at: 3.0, len: 1.0, r: 0.11)
        addOutline(pen, width: 0.05)
    }

    override func onPhase(_ n: Int) { f.shake = 0.17; if n == 2 { d = 1.2 } }

    override func update(_ dt: Float) {
        arm -= dt
        if phase == 0 {
            v -= dt
            if v <= 0 {
                v = 2.2; n += 1
                let pk = n % 3 == 0
                for i in 0..<3 {
                    let h = Int.random(in: 0..<3)
                    f.later(Float(i) * 0.45) { [weak self] in
                        guard let self = self, self.alive, self.phase == 0 else { return }
                        self.f.shoot(.pencil, self.x - 0.83, [0.3, 0.87, 1.87][h], -9.3, 0, r: 0.18, pink: pk && i == 2)
                        self.arm = 0.3
                        Synth.shared.play(.throwIt)
                    }
                }
            }
            return
        }
        if dive != 0 {
            x += dive * 16.3 * dt
            if (dive < 0 && x < -11.7) || (dive > 0 && x > 11.7) {
                horiz = false
                x = dive < 0 ? -9.3 : 9.3
                y = 2.2
                dive = 0
            }
            return
        }
        let tx = sin(f.t * 0.7) * 4.8, ty = 2.2 + sin(f.t * 1.6) * 0.4
        x += (tx - x) * dt * 2
        y += (ty - y) * dt * 2
        dr -= dt
        if dr <= 0 {
            dr = phase == 2 ? 2.2 : 1.7
            for o in [Float(-2.17), 0, 2.17] {
                let cx = clampf(f.px + o, -7.5, 7.5)
                f.warnGround(cx, 0.73, 0.75) { [weak self] in
                    self?.f.shoot(.pdown, cx, 9.5, 0, -15.8, r: 0.2, ground: true)
                }
            }
        }
        sp -= dt
        if sp <= 0 {
            sp = 3.4
            for i in 0..<10 {
                f.later(Float(i) * 0.12) { [weak self] in
                    guard let self = self, self.alive, !self.horiz else { return }
                    let a = self.f.t * 3 + Float(i) * 0.6
                    self.f.shoot(.shave, self.x, self.y + 2.4, cos(a) * 3.3, sin(a) * 3.3, r: 0.15, pink: i == 5, spin: 6)
                }
            }
        }
        if phase == 2 {
            d -= dt
            if d <= 0 {
                d = 5
                let dir: Float = Float.random(in: 0...1) < 0.5 ? -1 : 1
                f.warnBand(0.73, 0.8, 0.95) { [weak self] in
                    guard let self = self, self.alive else { return }
                    self.horiz = true
                    self.dive = dir
                    self.x = dir < 0 ? 11.3 : -11.3
                    self.y = 1.17
                    Synth.shared.play(.dash)
                }
            }
        }
    }

    override func hits() -> [Circle] {
        if horiz { return (-4...4).map { Circle(x: x + Float($0) * 0.5, y: y, r: 0.33) } }
        return [(Float(3.6), Float(0.45)), (2.7, 0.53), (1.77, 0.53), (1.0, 0.42)].map { Circle(x: x, y: y + $0.0, r: $0.1) }
    }

    override func sync(_ dt: Float) {
        root.position = v3(x, y, 0)
        if horiz {
            pen.eulerAngles.z = dive < 0 ? .pi / 2 : -.pi / 2
            pen.position = v3(-dive * 2.1, 0, 0)
        } else {
            pen.eulerAngles.z = 0
            pen.position = v3(0, 0, 0)
        }
        let flying = phase > 0 && !horiz
        let st: Float = flying ? sin(f.t * 12) * 0.5 : 0
        if legs.count == 2 { legs[0].eulerAngles.z = st; legs[1].eulerAngles.z = -st }
        armL.eulerAngles.z = arm > 0 ? -2.4 : sin(f.t * 5) * 0.2
        armR.eulerAngles.z = -sin(f.t * 5) * 0.2
    }
}

// MARK: - König Klecks: the ink blot king

final class Klecks: Boss {
    let blob = SCNNode()
    var lumps: [SCNNode] = []
    var drips: [SCNNode] = []
    var grin = SCNNode(), open = SCNNode()
    var R: Float = 1.92, tx: Float = 5.3, ty: Float = 2.33
    var m: Float = 2, a: Float = 1.3, n = 0, rb: Float = 1, wv: Float = 2, bm: Float = 2, rn: Float = 0, side = false

    override init(info: BossInfo, f: Fight) {
        super.init(info: info, f: f)
        x = 5.3; y = 2.33
        root.addChildNode(blob)
        add(blob, sph(1.92), Pal.blot, v3(0, 0, 0), scale: v3(1, 0.92, 0.85))
        for i in 0..<7 {
            let an = Float(i) / 7 * TAU
            let l = add(blob, sph(0.85), Pal.blot, v3(cos(an) * 1.45, sin(an) * 1.3, -0.2))
            lumps.append(l)
        }
        for i in 0..<4 {
            let d = add(blob, sph(0.18), Pal.blot, v3(-1.1 + Float(i) * 0.75, -1.8, 0.4), scale: v3(1, 1.4, 1))
            drips.append(d)
        }
        add(blob, sph(0.3), UIColor(white: 1, alpha: 1), v3(-0.9, 0.9, 1.3), scale: v3(1, 0.5, 0.3), flat: true, name: "noline")
        addEye(blob, v3(-0.62, 0.3, 1.55), 0.42)
        addEye(blob, v3(0.3, 0.3, 1.6), 0.42)
        add(blob, bx(0.6, 0.12, 0.1), Pal.ink, v3(-0.62, 0.85, 1.6), rot: v3(0, 0, -0.35), flat: true)
        add(blob, bx(0.6, 0.12, 0.1), Pal.ink, v3(0.3, 0.85, 1.65), rot: v3(0, 0, 0.35), flat: true)
        grin = add(blob, bx(1.3, 0.4, 0.15, 0.12), .white, v3(-0.15, -0.55, 1.58))
        for i in 0..<4 { add(grin, bx(0.03, 0.4, 0.17), Pal.ink, v3(-0.45 + Float(i) * 0.3, 0, 0), flat: true, name: "noline") }
        open = add(blob, sph(0.55), col(0x7a1020), v3(-0.15, -0.6, 1.45), scale: v3(1.3, 0.9, 0.4))
        open.isHidden = true
        let crown = SCNNode()
        crown.position = v3(0.2, 1.85, 0)
        crown.eulerAngles.z = -0.18
        blob.addChildNode(crown)
        add(crown, cyl(0.75, 0.4), Pal.gold, v3(0, 0, 0))
        for i in 0..<5 {
            let an = Float(i) / 5 * TAU
            add(crown, SCNCone(topRadius: 0, bottomRadius: 0.2, height: 0.55), Pal.gold, v3(cos(an) * 0.6, 0.45, sin(an) * 0.6))
        }
        add(crown, sph(0.12), Pal.red, v3(-0.35, 0, 0.66))
        add(crown, sph(0.12), Pal.green, v3(0, 0, 0.75))
        add(crown, sph(0.12), col(0x5f86c2), v3(0.35, 0, 0.66))
        addOutline(blob, width: 0.05)
    }

    override func onPhase(_ n: Int) {
        f.shake = 0.25
        f.burst(x, y, 30, Pal.blot, 6, 0.16)
        if n == 1 { tx = 0; ty = 4.6 }
        if n == 2 { tx = 5.5; ty = 2.75; R = 2.33 }
    }

    override func update(_ dt: Float) {
        x += (tx - x) * dt * 2
        y += (ty + sin(f.t * 2) * 0.17 - y) * dt * 2
        mouth -= dt
        if phase != 1 {
            m -= dt
            if m <= 0 {
                m = phase > 0 ? 4 : 2.6
                f.addMob(x: x - 1.5, vx: -(2.5 + 0.5 * Float(phase)))
                Synth.shared.play(.blob)
            }
        }
        if phase == 0 {
            a -= dt
            if a <= 0 {
                a = 1.1; n += 1
                let an = f.angleTo(x - 1, y - 0.33)
                f.shoot(.ink, x - 1, y - 0.33, cos(an) * 6.3, sin(an) * 6.3, r: 0.22, pink: n % 4 == 0)
                mouth = 0.25
                Synth.shared.play(.spit)
            }
        }
        if phase == 1 {
            rb -= dt
            if rb <= 0 {
                rb = 1.9
                let cnt = 16, o = rnd(0, TAU), g = Int.random(in: 0..<cnt), pk = (g + 8) % cnt
                for i in 0..<cnt where i != g && i != (g + 1) % cnt && i != (g + 2) % cnt {
                    let an = o + Float(i) / Float(cnt) * TAU
                    f.shoot(.ink, x, y, cos(an) * 3.7, sin(an) * 3.7, r: 0.2, pink: i == pk)
                }
                mouth = 0.3
                Synth.shared.play(.spit)
            }
            wv -= dt
            if wv <= 0 {
                wv = 3
                side.toggle()
                let dd: Float = side ? 1 : -1
                f.hazard(.inkwave, x: dd > 0 ? -8.8 : 8.1, y: 0, w: 0.73, h: 0.77, t: 4, vx: dd * 6.7)
                Synth.shared.play(.splash)
            }
        }
        if phase == 2 {
            bm -= dt
            if bm <= 0 {
                bm = 3.3
                let low = Float.random(in: 0...1) < 0.5
                let yb: Float = low ? 0 : 0.8, h: Float = low ? 0.77 : 1.7
                f.warnBand(yb, h, 1) { [weak self] in
                    guard let self = self, self.alive else { return }
                    self.f.hazard(.beam, x: -9, y: yb, w: self.x - 1.2 + 9, h: h, t: 0.5)
                    self.f.shake = 0.17
                    self.mouth = 0.6
                    Synth.shared.play(.beam)
                }
            }
            rn -= dt
            if rn <= 0 {
                rn = 0.42
                f.shoot(.ink, rnd(-7.5, 2.7), 8.8, 0, -2, r: 0.17, g: 8.7, pink: Float.random(in: 0...1) < 0.07)
            }
        }
    }

    override func hits() -> [Circle] {
        var r = [Circle(x: x, y: y, r: R * 0.85)]
        if phase != 1 { r.append(Circle(x: x - 0.33, y: 0.67, r: 0.83)) }
        return r
    }

    override func sync(_ dt: Float) {
        root.position = v3(x, y, -0.3)
        let s = R / 1.92
        blob.scale = v3(s, s, s)
        for (i, l) in lumps.enumerated() {
            let k = 1 + 0.12 * sin(f.t * 3 + Float(i) * 1.7)
            l.scale = v3(k, k, k)
        }
        for (i, d) in drips.enumerated() {
            d.position.y = -1.8 - (sin(f.t * 2 + Float(i)) + 1) * 0.25
        }
        grin.isHidden = mouth > 0
        open.isHidden = mouth <= 0
    }
}
