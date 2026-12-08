import SceneKit
import UIKit

struct Input {
    var left = false, right = false, up = false, down = false
    var jump = false, shoot = false, dash = false, ex = false, lock = false, act = false, pause = false
}

final class Later {
    var t: Float
    let f: () -> Void
    init(_ t: Float, _ f: @escaping () -> Void) { self.t = t; self.f = f }
}

final class Warn {
    var t: Float
    let mx: Float
    let node: SCNNode
    let then: () -> Void
    init(t: Float, node: SCNNode, then: @escaping () -> Void) { self.t = t; self.mx = t; self.node = node; self.then = then }
}

struct PShot { var node: SCNNode; var x: Float; var y: Float; var vx: Float; var vy: Float; var dmg: Float; var life: Float; var r: Float; var ex: Bool; var home: Bool }
struct EShot { var node: SCNNode; var kind: EKind; var x: Float; var y: Float; var vx: Float; var vy: Float; var g: Float; var r: Float; var life: Float; var spin: Float; var rot: Float; var pink: Bool; var ground: Bool; var land: ((EShot) -> Void)?; var dead: Bool }
struct Hazard { var node: SCNNode; var kind: HKind; var x: Float; var y: Float; var w: Float; var h: Float; var vx: Float; var t: Float; var mx: Float }
struct Mob { var node: SCNNode; var x: Float; var vx: Float; var hp: Float; var r: Float; var t: Float }
struct Particle { var node: SCNNode; var x: Float; var y: Float; var vx: Float; var vy: Float; var life: Float; var mx: Float }
struct Flood { var node: SCNNode; var x: Float; var dir: Float; var hit: Bool }

enum Outcome { case none, win, lose }

/// One boss fight, side view in a 3D arena. Units: 1 unit ≈ 60 px of the 2D version, ground at y = 0.
final class Fight {
    let info: BossInfo
    let scene = SCNScene()
    let cam = SCNNode()
    let hero = HeroModel()
    let parryRing: SCNNode
    var boss: Boss!
    let weapon: String
    let heart: Bool
    var autoFire = true

    // player
    var px: Float = -5.5, py: Float = 0, pvx: Float = 0, pvy: Float = 0, face: Float = 1
    var grounded = true, duck = false, airDash = true, parryUsed = false
    var dashT: Float = 0, dashCD: Float = 0, inv: Float = 0, cd: Float = 0, parryT: Float = 0, superT: Float = 0, run: Float = 0
    var ax: Float = 1, ay: Float = 0, cards: Float = 0
    var hp = 3

    // fight state
    var t: Float = 0, intro: Float = 2.4, koT: Float = 0, dead: Float = -1, shake: Float = 0, stop: Float = 0, time: Float = 0
    var ko = false
    var parries = 0, exUsed = 0
    var outcome: Outcome = .none

    var shots: [PShot] = []
    var es: [EShot] = []
    var rects: [Hazard] = []
    var warns: [Warn] = []
    var timers: [Later] = []
    var mobs: [Mob] = []
    var fx: [Particle] = []
    var flood: Flood?
    private var prefab: [String: SCNNode] = [:]

    init(info: BossInfo, weapon: String, heart: Bool) {
        self.info = info
        self.weapon = weapon
        self.heart = heart
        let ring = SCNNode(geometry: SCNTorus(ringRadius: 0.8, pipeRadius: 0.05))
        ring.geometry?.materials = [mat(Pal.pink, flat: true)]
        ring.eulerAngles.x = .pi / 2
        parryRing = ring
        hp = heart ? 4 : 3

        let sky = Arena.build(info.arena, scene.rootNode)
        scene.background.contents = sky
        Arena.lights(scene.rootNode, dark: info.arena == "thron" || info.arena == "schreibtisch")
        let camera = SCNCamera()
        camera.projectionDirection = .horizontal
        camera.fieldOfView = 60
        camera.zNear = 0.1
        camera.zFar = 200
        cam.camera = camera
        cam.position = v3(0, 3.5, 14.5)
        cam.eulerAngles.x = -0.03
        scene.rootNode.addChildNode(cam)
        scene.rootNode.addChildNode(hero.root)
        scene.rootNode.addChildNode(parryRing)
        parryRing.isHidden = true
        boss = makeBoss(info, self)
        scene.rootNode.addChildNode(boss.root)
        sync(0)
    }

    // MARK: spawning helpers used by the bosses

    private func node(_ key: String, _ build: () -> SCNNode) -> SCNNode {
        if let p = prefab[key] { return p.clone() }
        let n = build()
        prefab[key] = n
        return n.clone()
    }

    func shoot(_ k: EKind, _ x: Float, _ y: Float, _ vx: Float, _ vy: Float, r: Float = 0.2, g: Float = 0, pink: Bool = false, spin: Float = 0, ground: Bool = false, land: ((EShot) -> Void)? = nil) {
        let n = node("e\(k)\(pink)") { Props.eshot(k, pink: pink) }
        n.position = v3(x, y, 0)
        scene.rootNode.addChildNode(n)
        es.append(EShot(node: n, kind: k, x: x, y: y, vx: vx, vy: vy, g: g, r: r, life: 9, spin: spin, rot: 0, pink: pink, ground: ground, land: land, dead: false))
    }

    func lob(_ k: EKind, _ x: Float, _ y: Float, _ tx: Float, _ T: Float, r: Float, pink: Bool = false, spin: Float = 0, g: Float = 21.7, land: ((EShot) -> Void)? = nil) {
        let vx = (tx - x) / T
        let vy = (r - y + 0.5 * g * T * T) / T
        shoot(k, x, y, vx, vy, r: r, g: g, pink: pink, spin: spin, ground: true, land: land)
    }

    func angleTo(_ x: Float, _ y: Float) -> Float { atan2(py + 0.6 - y, px - x) }

    func hazard(_ k: HKind, x: Float, y: Float, w: Float, h: Float, t: Float, vx: Float = 0) {
        let n = Props.hazard(k, w: w, h: h)
        n.position = v3(x + w / 2, y, 0)
        scene.rootNode.addChildNode(n)
        rects.append(Hazard(node: n, kind: k, x: x, y: y, w: w, h: h, vx: vx, t: t, mx: t))
    }

    func warnGround(_ cx: Float, _ w: Float, _ t: Float, _ then: @escaping () -> Void) {
        let n = Props.groundWarn(w: w)
        n.position = v3(cx, 0.03, 0.2)
        scene.rootNode.addChildNode(n)
        warns.append(Warn(t: t, node: n, then: then))
    }

    func warnBand(_ y: Float, _ h: Float, _ t: Float, _ then: @escaping () -> Void) {
        let n = Props.bandWarn(h: h)
        n.position = v3(0, y + h / 2, 0.4)
        scene.rootNode.addChildNode(n)
        warns.append(Warn(t: t, node: n, then: then))
    }

    func later(_ t: Float, _ f: @escaping () -> Void) { timers.append(Later(t, f)) }

    func addMob(x: Float, vx: Float) {
        let n = node("mob") { Props.mob() }
        n.position = v3(x, 0, 0.2)
        scene.rootNode.addChildNode(n)
        mobs.append(Mob(node: n, x: x, vx: vx, hp: 12, r: 0.37, t: 0))
    }

    func burst(_ x: Float, _ y: Float, _ n: Int, _ c: UIColor, _ speed: Float, _ r: Float) {
        for _ in 0..<n where fx.count < 160 {
            let p = node("p\(c.description)\(r)") { Props.particle(c, r: r) }
            let a = rnd(0, TAU), v = rnd(0.3, 1) * speed
            let s = rnd(0.5, 1)
            p.scale = v3(s, s, s)
            p.position = v3(x, y, 0.3)
            scene.rootNode.addChildNode(p)
            let life = rnd(0.3, 0.6)
            fx.append(Particle(node: p, x: x, y: y, vx: cos(a) * v, vy: sin(a) * v + 1, life: life, mx: life))
        }
    }

    // MARK: combat

    func playerBox() -> (x: Float, y: Float, w: Float, h: Float) {
        let h: Float = duck ? 0.6 : 1.1
        return (px - 0.25, py, 0.5, h)
    }

    private func circleHits(_ cx: Float, _ cy: Float, _ r: Float, _ b: (x: Float, y: Float, w: Float, h: Float)) -> Bool {
        let nx = clampf(cx, b.x, b.x + b.w), ny = clampf(cy, b.y, b.y + b.h)
        return (cx - nx) * (cx - nx) + (cy - ny) * (cy - ny) < r * r
    }

    private func rectHits(_ a: (x: Float, y: Float, w: Float, h: Float), _ b: (x: Float, y: Float, w: Float, h: Float)) -> Bool {
        a.x < b.x + b.w && a.x + a.w > b.x && a.y < b.y + b.h && a.y + a.h > b.y
    }

    func hurt() {
        if inv > 0 || superT > 0 || hp <= 0 || ko { return }
        hp -= 1
        inv = 1.7
        pvy = 7
        grounded = false
        dashT = 0
        shake = 0.2
        stop = 0.09
        Synth.shared.play(.hurt)
        if hp <= 0 {
            dead = 0
            Synth.shared.play(.die)
        }
    }

    func damageBoss(_ d: Float) {
        guard boss.hp > 0, intro <= 0 else { return }
        boss.hp -= d
        boss.flash = 0.06
        cards = min(5, cards + d / 110)
        let th = info.ph
        while boss.phase < th.count && boss.hp / boss.maxHP < th[boss.phase] {
            boss.phase += 1
            boss.onPhase(boss.phase)
        }
        if boss.hp <= 0 && !ko {
            ko = true
            koT = 0
            for e in es { e.node.removeFromParentNode() }
            for r in rects { r.node.removeFromParentNode() }
            for w in warns { w.node.removeFromParentNode() }
            for m in mobs { m.node.removeFromParentNode() }
            es.removeAll(); rects.removeAll(); warns.removeAll(); timers.removeAll(); mobs.removeAll()
            Synth.shared.play(.ko)
            shake = 0.3
        }
    }

    private func addShot(_ x: Float, _ y: Float, _ vx: Float, _ vy: Float, dmg: Float, life: Float, r: Float, ex: Bool = false, home: Bool = false) {
        let n = node(ex ? "pex" : "pshot") { Props.pshot(ex: ex) }
        n.position = v3(x, y, 0.1)
        scene.rootNode.addChildNode(n)
        shots.append(PShot(node: n, x: x, y: y, vx: vx, vy: vy, dmg: dmg, life: life, r: r, ex: ex, home: home))
    }

    private func fire() {
        let ox = px + ax * 0.5, oy = py + (duck ? 0.4 : 0.85) + ay * 0.45
        let m: Float = heart ? 0.85 : 1
        switch weapon {
        case "streu":
            for i in -1...1 {
                let a = atan2(ay, ax) + Float(i) * 0.22
                addShot(ox, oy, cos(a) * 13, sin(a) * 13, dmg: 3.2 * m, life: 0.34, r: 0.15)
            }
            cd = 0.16
        case "such":
            addShot(ox, oy, ax * 10.3, ay * 10.3, dmg: 3 * m, life: 1.6, r: 0.13, home: true)
            cd = 0.11
        default:
            addShot(ox, oy + rnd(-0.07, 0.07), ax * 15.8, ay * 15.8, dmg: 4 * m, life: 1.2, r: 0.13)
            cd = 0.1
        }
        if Float.random(in: 0...1) < 0.35 { Synth.shared.play(.shot) }
    }

    private func updatePlayer(_ dt: Float, _ k: Input, _ e: Input) {
        if hp <= 0 { return }
        if superT > 0 { superT -= dt; return }
        inv -= dt; cd -= dt; dashCD -= dt; parryT -= dt
        if dashT > 0 {
            dashT -= dt
            px += face * 12.7 * dt
            pvy = 0
        } else {
            let mv: Float = (k.right ? 1 : 0) - (k.left ? 1 : 0)
            if mv != 0 { face = mv }
            duck = grounded && k.down && !k.lock && !k.up
            pvx = (k.lock || duck) ? 0 : mv * 5.2
            if e.jump {
                if grounded {
                    pvy = 14.7
                    grounded = false
                    Synth.shared.play(.jump)
                } else if !parryUsed {
                    parryT = 0.24
                    parryUsed = true
                }
            }
            if !k.jump && pvy > 5.3 { pvy = 5.3 }
            if e.dash && dashCD <= 0 && (grounded || airDash) {
                dashT = 0.26
                dashCD = 0.5
                if !grounded { airDash = false }
                Synth.shared.play(.dash)
                burst(px, py + 0.5, 6, Pal.glass, 2, 0.1)
            }
            pvy -= 40 * dt
            px += pvx * dt
            py += pvy * dt
            if pvx != 0 { run += dt }
        }
        if py <= 0 {
            py = 0
            pvy = 0
            if !grounded { grounded = true; airDash = true; parryUsed = false }
        }
        px = clampf(px, -7.6, 7.6)
        var axv: Float = (k.right ? 1 : 0) - (k.left ? 1 : 0)
        var ayv: Float = k.up ? 1 : ((k.down && (!grounded || k.lock)) ? -1 : 0)
        if duck { axv = face; ayv = 0 }
        if axv == 0 && ayv == 0 { axv = face }
        let m = sqrt(axv * axv + ayv * ayv)
        ax = axv / m
        ay = ayv / m
        if intro > 0 || ko { return }
        if (k.shoot || autoFire) && cd <= 0 && dashT <= 0 { fire() }
        if e.ex {
            if cards >= 5 {
                cards = 0
                superT = 1.1
                exUsed += 2
                let n = node("flood") { Props.inkFlood() }
                n.position = v3(px, 0, 0.5)
                scene.rootNode.addChildNode(n)
                flood = Flood(node: n, x: px, dir: face, hit: false)
                shake = 0.2
                Synth.shared.play(.beam)
            } else if cards >= 1 {
                cards -= 1
                exUsed += 1
                let a = atan2(ay, ax)
                addShot(px + ax * 0.5, py + 0.85 + ay * 0.45, cos(a) * 11.7, sin(a) * 11.7, dmg: 32, life: 1.5, r: 0.37, ex: true)
                Synth.shared.play(.ex)
            }
        }
    }

    // MARK: frame

    func update(_ dtIn: Float, _ k: Input, _ e: Input) {
        var dt = dtIn
        t += dt
        if stop > 0 { stop -= dt; sync(0); return }
        if ko {
            koT += dt
            dt *= 0.35
            if koT > 2.8 { outcome = .win; return }
        }
        if dead >= 0 {
            dead += dt
            if dead > 2.2 { outcome = .lose; return }
        }
        if intro > 0 { intro -= dt } else if !ko { time += dt }

        updatePlayer(dt, k, e)
        if intro <= 0 && !ko && boss.hp > 0 { boss.update(dt) }
        boss.flash -= dt
        shake = max(0, shake - dt * 0.6)

        for l in timers { l.t -= dt }
        let due = timers.filter { $0.t <= 0 }
        timers.removeAll { $0.t <= 0 }
        for l in due { l.f() }

        for w in warns {
            w.t -= dt
            w.node.opacity = CGFloat(0.5 + 0.5 * sin(t * 30))
        }
        let fired = warns.filter { $0.t <= 0 }
        warns.removeAll { $0.t <= 0 }
        for w in fired { w.node.removeFromParentNode(); w.then() }

        let pb = playerBox()
        let hb = boss.hp > 0 ? boss.hits() : []

        // player shots
        for i in shots.indices {
            if shots[i].home {
                var best: (Float, Float)? = nil
                var bd: Float = 1e9
                for c in hb { let d = hypot(c.x - shots[i].x, c.y - shots[i].y); if d < bd { bd = d; best = (c.x, c.y) } }
                for m in mobs { let d = hypot(m.x - shots[i].x, m.r - shots[i].y); if d < bd { bd = d; best = (m.x, m.r) } }
                if let b = best {
                    let a = atan2(b.1 - shots[i].y, b.0 - shots[i].x), cur = atan2(shots[i].vy, shots[i].vx)
                    var d = a - cur
                    d = atan2(sin(d), cos(d))
                    let nn = cur + clampf(d, -7 * dt, 7 * dt)
                    shots[i].vx = cos(nn) * 10.3
                    shots[i].vy = sin(nn) * 10.3
                }
            }
            shots[i].x += shots[i].vx * dt
            shots[i].y += shots[i].vy * dt
            shots[i].life -= dt
            for c in hb where shots[i].life > 0 {
                let dx = c.x - shots[i].x, dy = c.y - shots[i].y, rr = c.r + shots[i].r
                if dx * dx + dy * dy < rr * rr {
                    damageBoss(shots[i].dmg)
                    shots[i].life = 0
                    burst(shots[i].x, shots[i].y, shots[i].ex ? 14 : 3, Pal.jarInk, shots[i].ex ? 4.5 : 2, shots[i].ex ? 0.14 : 0.08)
                    Synth.shared.play(.hit)
                }
            }
            for j in mobs.indices where shots[i].life > 0 {
                let dx = mobs[j].x - shots[i].x, dy = mobs[j].r - shots[i].y, rr = mobs[j].r + shots[i].r
                if dx * dx + dy * dy < rr * rr {
                    mobs[j].hp -= shots[i].dmg
                    shots[i].life = 0
                    cards = min(5, cards + shots[i].dmg / 200)
                }
            }
        }
        for s in shots where s.life <= 0 || abs(s.x) > 9.5 || s.y > 10 || s.y < -1 { s.node.removeFromParentNode() }
        shots.removeAll { $0.life <= 0 || abs($0.x) > 9.5 || $0.y > 10 || $0.y < -1 }

        // the ink flood (super)
        if var fl = flood {
            fl.x += fl.dir * 16.7 * dt
            for i in es.indices where abs(es[i].x - fl.x) < 1 && !es[i].pink { es[i].dead = true }
            if !fl.hit {
                for c in hb where abs(c.x - fl.x) < c.r + 0.7 {
                    fl.hit = true
                    damageBoss(300)
                    shake = 0.3
                    burst(c.x, c.y, 30, Pal.jarInk, 6.3, 0.16)
                    break
                }
            }
            for j in mobs.indices where abs(mobs[j].x - fl.x) < 0.9 { mobs[j].hp = 0 }
            if abs(fl.x) > 12 {
                fl.node.removeFromParentNode()
                flood = nil
            } else {
                flood = fl
            }
        }

        // enemy shots
        for i in es.indices {
            es[i].vy -= es[i].g * dt
            es[i].x += es[i].vx * dt
            es[i].y += es[i].vy * dt
            es[i].rot += es[i].spin * dt
            es[i].life -= dt
            if es[i].ground && es[i].y - es[i].r <= 0 && !es[i].dead {
                es[i].dead = true
                let s = es[i]
                s.land?(s)
                burst(s.x, 0.08, 5, s.pink ? Pal.pink : (s.kind == .sugar ? .white : col(0x3a2b20)), 2.3, 0.08)
            }
            if es[i].dead || hp <= 0 { continue }
            if es[i].pink && parryT > 0 && circleHits(es[i].x, es[i].y, es[i].r + 0.23, pb) {
                es[i].dead = true
                pvy = 12.7
                parryT = 0
                parryUsed = false
                airDash = true
                cards = min(5, cards + 1)
                parries += 1
                stop = 0.14
                Synth.shared.play(.parry)
                burst(es[i].x, es[i].y, 14, Pal.pink, 4.3, 0.12)
                continue
            }
            if circleHits(es[i].x, es[i].y, es[i].r, pb) { hurt() }
        }
        for s in es where s.dead || s.life <= 0 || abs(s.x) > 10.5 || s.y < -1 { s.node.removeFromParentNode() }
        es.removeAll { $0.dead || $0.life <= 0 || abs($0.x) > 10.5 || $0.y < -1 }

        // hazards
        for i in rects.indices {
            rects[i].t -= dt
            rects[i].x += rects[i].vx * dt
            let r = rects[i]
            let kk: Float = r.kind == .tent ? min(1, (r.mx - r.t) / 0.12) : 1
            if hp > 0 && rectHits(pb, (r.x + 0.07, r.y, r.w - 0.14, r.h * kk - 0.1)) { hurt() }
        }
        for r in rects where r.t <= 0 || abs(r.x) > 12 { r.node.removeFromParentNode() }
        rects.removeAll { $0.t <= 0 || abs($0.x) > 12 }

        // minions
        for i in mobs.indices {
            mobs[i].t += dt
            mobs[i].x += mobs[i].vx * dt
            if mobs[i].hp > 0 && hp > 0 && circleHits(mobs[i].x, mobs[i].r, mobs[i].r - 0.07, pb) { hurt() }
            if mobs[i].hp <= 0 { burst(mobs[i].x, 0.4, 10, Pal.blot, 3.3, 0.12) }
        }
        for m in mobs where m.hp <= 0 || abs(m.x) > 9 { m.node.removeFromParentNode() }
        mobs.removeAll { $0.hp <= 0 || abs($0.x) > 9 }

        // body contact
        if hp > 0 && !ko && intro <= 0 {
            for c in hb where circleHits(c.x, c.y, c.r, pb) { hurt(); break }
        }

        // particles
        for i in fx.indices {
            fx[i].x += fx[i].vx * dt
            fx[i].y += fx[i].vy * dt
            fx[i].vy -= 8 * dt
            fx[i].life -= dt
        }
        for p in fx where p.life <= 0 { p.node.removeFromParentNode() }
        fx.removeAll { $0.life <= 0 }

        sync(dt)
    }

    func sync(_ dt: Float) {
        let lift: Float = dead >= 0 ? dead * 2 : 0
        hero.root.position = v3(px, py + lift, 0)
        hero.pose(face: face, run: run, duck: duck, air: !grounded, ax: ax, ay: ay, t: t, dash: dashT > 0)
        hero.root.isHidden = hp > 0 && inv > 0 && Int(inv * 14) % 2 == 1
        hero.root.opacity = dead >= 0 ? CGFloat(max(0, 1 - dead / 2)) : 1
        parryRing.isHidden = parryT <= 0
        parryRing.position = v3(px, py + 0.7, 0)

        boss.sync(dt)
        boss.look()
        if ko {
            boss.root.opacity = CGFloat(max(0, 1 - koT / 2.4))
            boss.root.position.x += rnd(-0.06, 0.06)
        } else {
            boss.root.opacity = boss.flash > 0 ? 0.72 : 1
        }

        for s in shots {
            s.node.position = v3(s.x, s.y, 0.1)
            s.node.eulerAngles.z = atan2(s.vy, s.vx)
        }
        for s in es {
            s.node.position = v3(s.x, s.y, 0)
            if s.kind == .pencil || s.kind == .pdown {
                s.node.eulerAngles = v3(0, 0, atan2(s.vy, s.vx))
            } else {
                s.node.eulerAngles = v3(s.rot * 0.6, s.rot * 0.3, s.rot)
            }
        }
        for r in rects {
            r.node.position = v3(r.x + r.w / 2, r.y, 0)
            if r.kind == .tent {
                let kk = min(1, (r.mx - r.t) / 0.12)
                r.node.scale = v3(1, max(0.01, kk), 1)
            }
        }
        for m in mobs {
            let hopY = abs(sin(m.t * 10)) * 0.1
            m.node.position = v3(m.x, hopY, 0.2)
        }
        for p in fx {
            p.node.position = v3(p.x, p.y, 0.3)
            p.node.opacity = CGFloat(max(0, p.life / p.mx))
        }
        if let fl = flood {
            fl.node.position = v3(fl.x, 0, 0.5)
            fl.node.eulerAngles.y = fl.dir > 0 ? 0 : .pi
        }
        cam.position = v3(rnd(-1, 1) * shake * 0.5, 3.5 + rnd(-1, 1) * shake * 0.5, 14.5)
    }

    func cleanup() {
        timers.removeAll()
        warns.removeAll()
    }
}
