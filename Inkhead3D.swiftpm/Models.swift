import SceneKit
import UIKit

// MARK: - Small helpers

@inline(__always) func v3(_ x: Float, _ y: Float, _ z: Float = 0) -> SCNVector3 { SCNVector3(x, y, z) }
@inline(__always) func rnd(_ a: Float, _ b: Float) -> Float { a < b ? Float.random(in: a...b) : a }
@inline(__always) func clampf(_ v: Float, _ a: Float, _ b: Float) -> Float { max(a, min(b, v)) }
let TAU: Float = .pi * 2

func col(_ hex: UInt32, _ a: CGFloat = 1) -> UIColor {
    UIColor(red: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: a)
}

enum Pal {
    static let ink = col(0x1d1712)
    static let cream = col(0xf3e8cf)
    static let red = col(0xc8362b)
    static let pink = col(0xff5fa8)
    static let gold = col(0xe0b13b)
    static let jarInk = col(0x1c1a36)
    static let glass = col(0xcfe6e2)
    static let green = col(0x3f7a45)
    static let shoe = col(0x7a3b22)
    static let white = col(0xfbf8f1)
    static let purple = col(0x6a4fa0)
    static let blot = col(0x2a2246)
}

// MARK: - Toon materials and ink outlines

private let toonShader = """
#pragma body
float ndl = max(0.0, dot(_surface.normal, _light.direction));
float band = ndl > 0.5 ? 1.0 : (ndl > 0.18 ? 0.62 : 0.32);
_lightingContribution.diffuse += (_light.intensity.rgb * band);
"""

private var matCache: [String: SCNMaterial] = [:]

func mat(_ c: UIColor, flat: Bool = false) -> SCNMaterial {
    let key = "\(c.description)|\(flat)"
    if let m = matCache[key] { return m }
    let m = SCNMaterial()
    m.diffuse.contents = c
    if flat {
        m.lightingModel = .constant
    } else {
        m.lightingModel = .lambert
        m.shaderModifiers = [.lightingModel: toonShader]
    }
    matCache[key] = m
    return m
}

func clearMat(_ c: UIColor, _ alpha: CGFloat) -> SCNMaterial {
    let m = SCNMaterial()
    m.diffuse.contents = c
    m.lightingModel = .constant
    m.transparency = alpha
    m.writesToDepthBuffer = false
    return m
}

let hullMat: SCNMaterial = {
    let m = SCNMaterial()
    m.diffuse.contents = Pal.ink
    m.lightingModel = .constant
    m.cullMode = .front
    return m
}()

/// Classic "inverted hull" cartoon outline: a slightly larger black copy drawn from the inside.
func addOutline(_ n: SCNNode, width: Float = 0.045) {
    for c in n.childNodes where c.name != "hull" { addOutline(c, width: width) }
    guard let g = n.geometry, n.name != "hull", n.name != "noline" else { return }
    let (mn, mx) = g.boundingBox
    let s = n.scale
    let sx = max((mx.x - mn.x) * abs(s.x), 0.01)
    let sy = max((mx.y - mn.y) * abs(s.y), 0.01)
    let sz = max((mx.z - mn.z) * abs(s.z), 0.01)
    guard let h = g.copy() as? SCNGeometry else { return }
    h.materials = [hullMat]
    let hn = SCNNode(geometry: h)
    hn.name = "hull"
    let cx = (mn.x + mx.x) / 2, cy = (mn.y + mx.y) / 2, cz = (mn.z + mx.z) / 2
    hn.pivot = SCNMatrix4MakeTranslation(cx, cy, cz)
    hn.position = v3(cx, cy, cz)
    hn.scale = v3(1 + 2 * width / sx, 1 + 2 * width / sy, 1 + 2 * width / sz)
    n.addChildNode(hn)
}

// MARK: - Geometry builders

func sph(_ r: CGFloat) -> SCNSphere { let s = SCNSphere(radius: r); s.segmentCount = 22; return s }
func cyl(_ r: CGFloat, _ h: CGFloat, seg: Int = 26) -> SCNCylinder { let c = SCNCylinder(radius: r, height: h); c.radialSegmentCount = seg; return c }
func cap(_ r: CGFloat, _ h: CGFloat) -> SCNCapsule { SCNCapsule(capRadius: r, height: max(h, r * 2)) }
func bx(_ w: CGFloat, _ h: CGFloat, _ l: CGFloat, _ ch: CGFloat = 0) -> SCNBox { SCNBox(width: w, height: h, length: l, chamferRadius: ch) }

@discardableResult
func add(_ parent: SCNNode, _ g: SCNGeometry, _ c: UIColor, _ p: SCNVector3, scale: SCNVector3? = nil, rot: SCNVector3? = nil, flat: Bool = false, name: String? = nil) -> SCNNode {
    g.materials = [mat(c, flat: flat)]
    let n = SCNNode(geometry: g)
    n.position = p
    if let s = scale { n.scale = s }
    if let r = rot { n.eulerAngles = r }
    n.name = name
    parent.addChildNode(n)
    return n
}

/// A rubber-hose limb between two points in the x-y plane.
@discardableResult
func limb(_ parent: SCNNode, _ a: SCNVector3, _ b: SCNVector3, r: CGFloat, c: UIColor = Pal.ink) -> SCNNode {
    let dx = b.x - a.x, dy = b.y - a.y, dz = b.z - a.z
    let len = sqrt(dx * dx + dy * dy + dz * dz)
    let n = add(parent, cap(r, CGFloat(len) + r * 2), c, v3((a.x + b.x) / 2, (a.y + b.y) / 2, (a.z + b.z) / 2))
    n.eulerAngles.z = -atan2(dx, dy)
    return n
}

func glove(_ parent: SCNNode, _ p: SCNVector3, _ r: CGFloat) {
    add(parent, sph(r), .white, p)
}

/// A cartoon eye. Returns the holder and the pupil so bosses can look at the player.
@discardableResult
func eye(_ parent: SCNNode, _ p: SCNVector3, _ r: Float) -> (SCNNode, SCNNode) {
    let holder = SCNNode()
    holder.position = p
    parent.addChildNode(holder)
    add(holder, sph(CGFloat(r)), .white, v3(0, 0, 0), scale: v3(0.78, 1, 0.5))
    let pupil = SCNNode()
    pupil.position = v3(0, 0, r * 0.42)
    holder.addChildNode(pupil)
    add(pupil, sph(CGFloat(r) * 0.42), Pal.ink, v3(0, 0, 0), scale: v3(1, 1.25, 0.5), flat: true, name: "noline")
    add(pupil, sph(CGFloat(r) * 0.12), .white, v3(-r * 0.1, r * 0.18, r * 0.12), flat: true, name: "noline")
    return (holder, pupil)
}

func crescent(_ r: CGFloat, thick: CGFloat) -> SCNShape {
    let p = UIBezierPath()
    p.addArc(withCenter: .zero, radius: r, startAngle: .pi * 1.12, endAngle: .pi * 1.88, clockwise: true)
    p.addArc(withCenter: .zero, radius: r - thick, startAngle: .pi * 1.88, endAngle: .pi * 1.12, clockwise: false)
    p.close()
    let s = SCNShape(path: p, extrusionDepth: 0.02)
    return s
}

func label3D(_ s: String, size: CGFloat, color: UIColor = Pal.cream) -> SCNNode {
    let t = SCNText(string: s, extrusionDepth: size * 0.25)
    t.font = UIFont(name: "Georgia-Bold", size: size) ?? .boldSystemFont(ofSize: size)
    t.flatness = 0.004
    t.materials = [mat(color)]
    let n = SCNNode(geometry: t)
    let (mn, mx) = t.boundingBox
    n.pivot = SCNMatrix4MakeTranslation((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, 0)
    addOutline(n, width: Float(size) * 0.05)
    return n
}

func checker(_ a: UIColor, _ b: UIColor, cells: Int = 2) -> UIImage {
    let s: CGFloat = 64
    let r = UIGraphicsImageRenderer(size: CGSize(width: s * CGFloat(cells), height: s * CGFloat(cells)))
    return r.image { ctx in
        for i in 0..<cells { for j in 0..<cells {
            ((i + j) % 2 == 0 ? a : b).setFill()
            ctx.fill(CGRect(x: CGFloat(i) * s, y: CGFloat(j) * s, width: s, height: s))
        } }
    }
}

func texturedMat(_ img: UIImage, repeatX: Float, repeatY: Float) -> SCNMaterial {
    let m = SCNMaterial()
    m.diffuse.contents = img
    m.diffuse.wrapS = .repeat
    m.diffuse.wrapT = .repeat
    m.diffuse.contentsTransform = SCNMatrix4MakeScale(repeatX, repeatY, 1)
    m.lightingModel = .lambert
    m.shaderModifiers = [.lightingModel: toonShader]
    return m
}

// MARK: - The hero: Inkhead, a living ink jar

final class HeroModel {
    let root = SCNNode()
    let body = SCNNode()
    let legL = SCNNode(), legR = SCNNode()
    let arm = SCNNode()
    let idleArm = SCNNode()
    let head = SCNNode()
    var pupils: [SCNNode] = []

    init() {
        root.addChildNode(body)
        for (leg, x) in [(legL, Float(-0.12)), (legR, Float(0.12))] {
            leg.position = v3(x, 0.52, 0)
            body.addChildNode(leg)
            add(leg, cap(0.07, 0.52), Pal.ink, v3(0, -0.25, 0))
            add(leg, sph(0.12), Pal.shoe, v3(0, -0.5, 0.07), scale: v3(1.05, 0.62, 1.55))
        }
        add(body, cyl(0.22, 0.24), Pal.green, v3(0, 0.56, 0))
        add(body, cap(0.17, 0.5), col(0x2a2320), v3(0, 0.82, 0))
        limb(body, v3(-0.17, 0.98, 0), v3(-0.3, 0.68, 0.05), r: 0.06)
        glove(body, v3(-0.31, 0.62, 0.06), 0.1)

        head.position = v3(0, 1.02, 0)
        body.addChildNode(head)
        add(head, cyl(0.36, 0.62), Pal.glass, v3(0, 0.33, 0))
        add(head, cyl(0.365, 0.4), Pal.jarInk, v3(0, 0.2, 0))
        add(head, cap(0.035, 0.36), .white, v3(-0.22, 0.4, 0.27), flat: true, name: "noline")
        add(head, SCNTube(innerRadius: 0.3, outerRadius: 0.4, height: 0.1), Pal.gold, v3(0, 0.68, 0))
        add(head, cyl(0.25, 0.18), col(0xa8743f), v3(0, 0.82, 0))
        add(head, sph(0.5), col(0xf6efe0), v3(-0.18, 1.28, 0), scale: v3(0.2, 1, 0.07), rot: v3(0, 0, 0.45))
        limb(head, v3(-0.02, 0.9, 0.04), v3(-0.4, 1.7, 0.04), r: 0.018)
        for x in [Float(-0.12), Float(0.12)] {
            let (_, p) = eye(head, v3(x, 0.3, 0.35), 0.11)
            pupils.append(p)
        }
        add(head, crescent(0.11, thick: 0.035), .white, v3(0, 0.14, 0.36), flat: true, name: "noline")

        arm.position = v3(0, 0.85, 0.3)
        root.addChildNode(arm)
        add(arm, cap(0.065, 0.46), Pal.ink, v3(0.21, 0, 0), rot: v3(0, 0, -.pi / 2))
        glove(arm, v3(0.45, 0, 0), 0.11)

        body.addChildNode(idleArm)
        limb(idleArm, v3(0.17, 0.98, 0), v3(0.3, 0.68, 0.05), r: 0.06)
        glove(idleArm, v3(0.31, 0.62, 0.06), 0.1)
        idleArm.isHidden = true

        addOutline(root, width: 0.035)
    }

    /// Fight pose: side view, turned three-quarters toward the facing side.
    func pose(face: Float, run: Float, duck: Bool, air: Bool, ax: Float, ay: Float, t: Float, dash: Bool) {
        arm.isHidden = false
        idleArm.isHidden = true
        body.eulerAngles.y = face * 0.75
        let stride: Float = sin(run * 15) * 0.7
        legL.eulerAngles.x = air ? 0.6 : stride
        legR.eulerAngles.x = air ? -0.4 : -stride
        if duck { body.scale = v3(1.1, 0.62, 1) } else if dash { body.scale = v3(1.18, 0.86, 1) } else { body.scale = v3(1, 1, 1) }
        arm.position = v3(face * 0.06, duck ? 0.5 : 0.85, 0.3)
        arm.eulerAngles.z = atan2(ay, ax)
        head.position.y = 1.02 + sin(t * 8) * 0.02
        for p in pupils { p.position = v3(0.025, ay * 0.035, 0.046) }
    }

    /// Map pose: walking on the x-z plane, turned toward the walking direction.
    func walk(angle: Float, run: Float, moving: Bool) {
        arm.isHidden = true
        idleArm.isHidden = false
        body.eulerAngles.y = angle
        let stride: Float = moving ? sin(run * 14) * 0.7 : 0
        legL.eulerAngles.x = stride
        legR.eulerAngles.x = -stride
        body.scale = v3(1, 1, 1)
    }
}

// MARK: - Projectiles, hazards and helpers

enum EKind { case ink, crumb, shave, cup, drop, bean, sugar, pencil, pdown }
enum HKind { case tent, steam, wave, sugarwave, inkwave, beam }

enum Props {
    static func eshot(_ k: EKind, pink: Bool) -> SCNNode {
        let n = SCNNode()
        let main: UIColor
        switch k {
        case .ink:
            main = pink ? Pal.pink : col(0x3b3270)
            add(n, sph(0.2), main, v3(0, 0, 0))
            add(n, sph(0.06), .white, v3(-0.07, 0.07, 0.15), flat: true, name: "noline")
        case .crumb:
            main = pink ? Pal.pink : col(0xe7929c)
            add(n, bx(0.34, 0.3, 0.3, 0.06), main, v3(0, 0, 0), rot: v3(0.3, 0.2, 0.4))
        case .shave:
            main = pink ? Pal.pink : col(0xe9c79a)
            add(n, SCNTorus(ringRadius: 0.13, pipeRadius: 0.045), main, v3(0, 0, 0), rot: v3(.pi / 2, 0, 0))
        case .cup:
            main = pink ? Pal.pink : .white
            add(n, cyl(0.2, 0.32), main, v3(0, 0, 0))
            add(n, cyl(0.17, 0.02), col(0x4a2c18), v3(0, 0.16, 0), flat: true)
            add(n, SCNTorus(ringRadius: 0.09, pipeRadius: 0.03), main, v3(0.22, 0, 0), rot: v3(.pi / 2, 0, 0))
        case .drop:
            main = pink ? Pal.pink : col(0x6b4226)
            add(n, sph(0.12), main, v3(0, 0, 0), scale: v3(1, 1.3, 1))
        case .bean:
            main = pink ? Pal.pink : col(0x4a2c18)
            add(n, sph(0.15), main, v3(0, 0, 0), scale: v3(1.35, 0.9, 0.9))
        case .sugar:
            main = pink ? Pal.pink : .white
            add(n, bx(0.24, 0.24, 0.24, 0.02), main, v3(0, 0, 0), rot: v3(0.6, 0.6, 0.78))
        case .pencil, .pdown:
            main = pink ? Pal.pink : col(0xe8b93a)
            add(n, cyl(0.11, 0.62, seg: 6), main, v3(-0.15, 0, 0), rot: v3(0, 0, .pi / 2))
            add(n, SCNCone(topRadius: 0, bottomRadius: 0.11, height: 0.3), col(0xe9c79a), v3(0.31, 0, 0), rot: v3(0, 0, -.pi / 2))
            add(n, cyl(0.11, 0.14), col(0xe88a9a), v3(-0.52, 0, 0), rot: v3(0, 0, .pi / 2))
            if k == .pdown { n.eulerAngles.z = -.pi / 2 }
        }
        addOutline(n, width: 0.03)
        return n
    }

    static func pshot(ex: Bool) -> SCNNode {
        let n = SCNNode()
        let r: CGFloat = ex ? 0.37 : 0.13
        add(n, sph(r), Pal.jarInk, v3(0, 0, 0), scale: ex ? nil : v3(1.6, 1, 1))
        add(n, sph(r * 0.3), .white, v3(Float(-r) * 0.3, Float(r) * 0.4, Float(r) * 0.7), flat: true, name: "noline")
        addOutline(n, width: 0.025)
        return n
    }

    /// Hazard rectangles: x,y is the bottom-left corner. Returns a container placed at (x + w/2, y).
    static func hazard(_ k: HKind, w: Float, h: Float) -> SCNNode {
        let n = SCNNode()
        switch k {
        case .tent:
            add(n, SCNCone(topRadius: 0.12, bottomRadius: CGFloat(w) / 2, height: CGFloat(h)), col(0x5a4290), v3(0, h / 2, 0))
            var y: Float = 0.5
            while y < h - 0.4 {
                add(n, sph(0.1), col(0xb8a0e0), v3(0, y, w / 2 * (1 - y / h) * 0.9 + 0.05), scale: v3(1, 1, 0.5))
                y += 0.7
            }
            addOutline(n, width: 0.05)
        case .steam:
            var y: Float = 0.4
            var i = 0
            while y < h {
                let s = SCNNode(geometry: sph(CGFloat(w) / 2 + 0.15))
                s.geometry?.materials = [clearMat(Pal.white, 0.82)]
                s.position = v3(i % 2 == 0 ? -0.1 : 0.1, y, 0)
                s.scale = v3(1, 0.75, 0.7)
                n.addChildNode(s)
                y += 0.75
                i += 1
            }
        case .wave, .sugarwave, .inkwave:
            let c: UIColor = k == .wave ? col(0x6b4226) : (k == .sugarwave ? .white : Pal.blot)
            add(n, sph(1), c, v3(0, 0, 0), scale: v3(w / 2 + 0.1, h, 0.55))
            addOutline(n, width: 0.04)
        case .beam:
            add(n, bx(CGFloat(w), CGFloat(h), 0.7), Pal.blot, v3(0, h / 2, 0), flat: true)
            add(n, bx(CGFloat(w), 0.06, 0.72), col(0x8a70d0), v3(0, h, 0), flat: true)
            add(n, bx(CGFloat(w), 0.06, 0.72), col(0x8a70d0), v3(0, 0.03, 0), flat: true)
        }
        return n
    }

    static func groundWarn(w: Float) -> SCNNode {
        let n = SCNNode(geometry: cyl(CGFloat(w) / 2, 0.04))
        n.geometry?.materials = [clearMat(Pal.red, 0.7)]
        return n
    }

    static func bandWarn(h: Float) -> SCNNode {
        let n = SCNNode(geometry: bx(22, CGFloat(h), 0.05))
        n.geometry?.materials = [clearMat(Pal.red, 0.35)]
        return n
    }

    static func mob() -> SCNNode {
        let n = SCNNode()
        add(n, sph(0.37), Pal.blot, v3(0, 0.37, 0), scale: v3(1, 0.9, 0.9))
        eye(n, v3(-0.13, 0.45, 0.28), 0.12)
        eye(n, v3(0.08, 0.45, 0.3), 0.12)
        limb(n, v3(-0.12, 0.1, 0), v3(-0.18, -0.02, 0), r: 0.05)
        limb(n, v3(0.12, 0.1, 0), v3(0.18, -0.02, 0), r: 0.05)
        addOutline(n, width: 0.03)
        return n
    }

    static func inkFlood() -> SCNNode {
        let n = SCNNode()
        add(n, bx(1.4, 9, 2.2, 0.65), Pal.jarInk, v3(0, 4.5, 0))
        for i in 0..<6 {
            add(n, sph(0.45), Pal.jarInk, v3(Float(i % 2) * 0.5 - 0.25, 8.8 - Float(i) * 0.15, Float(i) * 0.3 - 0.8))
        }
        add(n, sph(0.3), .white, v3(0.4, 8.9, 0.9), flat: true)
        addOutline(n, width: 0.05)
        return n
    }

    static func particle(_ c: UIColor, r: Float) -> SCNNode {
        SCNNode(geometry: { let s = sph(CGFloat(r)); s.segmentCount = 8; s.materials = [mat(c, flat: true)]; return s }())
    }
}

// MARK: - Arenas

enum Arena {
    /// Builds the arena scenery into root and returns the sky colour.
    static func build(_ a: String, _ root: SCNNode) -> UIColor {
        func ground(_ m: SCNMaterial) {
            let g = bx(34, 1, 10)
            g.materials = [m]
            let n = SCNNode(geometry: g)
            n.position = v3(0, -0.5, -2)
            root.addChildNode(n)
        }
        func cloud(_ x: Float, _ y: Float, _ z: Float, _ s: Float) {
            let c = SCNNode()
            c.position = v3(x, y, z)
            for (dx, dy, r) in [(Float(0), Float(0), CGFloat(0.9)), (0.9, 0.35, 1.1), (1.9, 0, 0.85), (1, -0.3, 0.9)] {
                add(c, sph(r), Pal.white, v3(dx * s, dy * s, 0), scale: v3(s, s * 0.8, s * 0.6))
            }
            addOutline(c, width: 0.06)
            root.addChildNode(c)
        }
        switch a {
        case "wiese":
            ground(mat(col(0x8a6a3e)))
            add(root, bx(34, 0.3, 0.6), col(0x6f8f45), v3(0, 0.02, 1.2))
            for (x, z, r, c) in [(Float(-9), Float(-14), CGFloat(7), col(0xb9c48a)), (8, -16, 8, col(0xb9c48a)), (-2, -10, 5, col(0x93a56b)), (11, -9, 4, col(0x93a56b))] {
                let h = add(root, sph(r), c, v3(x, -Float(r) * 0.55, z), scale: v3(1.5, 1, 0.6))
                addOutline(h, width: 0.08)
            }
            cloud(-6, 7.5, -9, 1)
            cloud(3, 8.5, -12, 1.2)
            cloud(9, 6.8, -10, 0.8)
            for i in 0..<16 {
                let x = Float(i) * 1.6 - 12
                let f = SCNNode()
                f.position = v3(x, 0, -2.2 - Float(i % 3) * 0.6)
                add(f, cyl(0.04, 0.5), col(0x3f5a2a), v3(0, 0.25, 0))
                add(f, sph(0.16), [Pal.white, col(0xffd84a), Pal.pink][i % 3], v3(0, 0.55, 0))
                addOutline(f, width: 0.03)
                root.addChildNode(f)
            }
            return col(0xf4e7c4)
        case "teich":
            ground(mat(col(0x9b7448)))
            for i in 0..<18 { add(root, bx(0.04, 0.02, 3), col(0x5c4425), v3(Float(i) * 1.6 - 14, 0.01, -0.2), flat: true) }
            add(root, bx(60, 0.3, 30), col(0x4a3e6e), v3(0, -0.6, -22))
            add(root, sph(1.3), col(0xf6e6b8), v3(-6, 8, -18), flat: true)
            for i in 0..<10 {
                let r = SCNNode()
                r.position = v3(Float(i) * 1.9 - 9, 0, -4.5 - Float(i % 2))
                add(r, cyl(0.05, 2.6), col(0x3f5a2a), v3(0, 1.3, 0))
                add(r, cap(0.13, 0.7), col(0x7a4a2a), v3(0, 2.7, 0))
                addOutline(r, width: 0.03)
                root.addChildNode(r)
            }
            return col(0xd9c4d8)
        case "cafe":
            let floor = texturedMat(checker(Pal.cream, Pal.ink), repeatX: 17, repeatY: 5)
            ground(floor)
            add(root, bx(40, 16, 0.5), col(0xe8d2a8), v3(0, 7, -6))
            for i in 0..<20 { add(root, bx(0.6, 16, 0.1), col(0xd4b98a), v3(Float(i) * 2 - 19, 7, -5.7)) }
            let win = add(root, bx(4, 3, 0.2), col(0xcfe0e4), v3(-5, 5, -5.5))
            addOutline(win, width: 0.08)
            add(root, bx(0.12, 3, 0.3), Pal.ink, v3(-5, 5, -5.4), flat: true)
            add(root, bx(4, 0.12, 0.3), Pal.ink, v3(-5, 5, -5.4), flat: true)
            let shelf = add(root, bx(5, 0.2, 0.8), col(0x7a4a2a), v3(3, 4.6, -5.3))
            addOutline(shelf, width: 0.04)
            for i in 0..<5 {
                let c = add(root, cyl(0.28, 0.6), [Pal.white, Pal.red, Pal.white, col(0x5f86c2), Pal.white][i], v3(1.2 + Float(i) * 0.9, 5.0, -5.2))
                addOutline(c, width: 0.03)
            }
            let counter = add(root, bx(40, 1.3, 1.5), col(0x6b4226), v3(0, 0.65, -4.2))
            addOutline(counter, width: 0.06)
            return col(0xe8d2a8)
        case "kueche":
            let cloth = texturedMat(checker(Pal.white, Pal.red), repeatX: 17, repeatY: 5)
            ground(cloth)
            add(root, bx(40, 16, 0.5), col(0xf1dfc0), v3(0, 7, -8))
            let pot = SCNNode()
            pot.position = v3(6, 2.4, -5.5)
            add(pot, sph(2.3), col(0x5f86c2), v3(0, 0, 0), scale: v3(1.2, 1, 1))
            add(pot, cyl(0.9, 0.6), col(0x5f86c2), v3(0, 2.4, 0))
            add(pot, sph(0.3), Pal.gold, v3(0, 2.8, 0))
            add(pot, cap(0.3, 2.4), col(0x5f86c2), v3(-3, 0.6, 0), rot: v3(0, 0, 0.9))
            addOutline(pot, width: 0.07)
            root.addChildNode(pot)
            let bowl = add(root, cyl(1.4, 1.8), Pal.white, v3(-5.5, 0.9, -4.5))
            addOutline(bowl, width: 0.06)
            return col(0xf1dfc0)
        case "schreibtisch":
            ground(mat(col(0x7b5332)))
            add(root, bx(60, 20, 0.5), col(0x4a3426), v3(0, 8, -9))
            let lamp = SCNNode()
            lamp.position = v3(-4.5, 7.4, -3.5)
            add(lamp, SCNCone(topRadius: 0.4, bottomRadius: 1.3, height: 1), Pal.green, v3(0, 0, 0))
            add(lamp, cyl(0.06, 3), Pal.ink, v3(0, 2, 0))
            add(lamp, sph(0.35), col(0xffe9a8), v3(0, -0.45, 0), flat: true)
            addOutline(lamp, width: 0.05)
            root.addChildNode(lamp)
            let spot = SCNLight()
            spot.type = .omni
            spot.color = col(0xffe2a0)
            spot.intensity = 600
            spot.attenuationEndDistance = 14
            let sn = SCNNode()
            sn.light = spot
            sn.position = v3(-4.5, 6, -1)
            root.addChildNode(sn)
            let colors = [col(0x7a1f20), col(0x2d4a6e), col(0x3f6a3a), col(0x8a6a2a), col(0x5a3a6e)]
            var x: Float = 0.5
            for i in 0..<12 {
                let w = 0.6 + Float(i * 13 % 20) / 50, h = 2.8 + Float(i * 37 % 90) / 60
                let b = add(root, bx(CGFloat(w), CGFloat(h), 1.6), colors[i % 5], v3(x, h / 2, -4.5))
                add(b, bx(CGFloat(w) * 0.8, 0.08, 0.02), Pal.gold, v3(0, h / 2 - 0.4, 0.81), flat: true, name: "noline")
                addOutline(b, width: 0.05)
                x += w + 0.05
            }
            let ruler = add(root, bx(6, 0.12, 0.6), col(0xe9d27a), v3(-4, 0.06, 1.8))
            addOutline(ruler, width: 0.03)
            return col(0x3c2c22)
        default: // thron
            ground(mat(col(0x150f22)))
            add(root, bx(60, 20, 0.5), col(0x2a2140), v3(0, 8, -9))
            for px in [Float(-6), -1.5, 3] {
                let p = add(root, cyl(0.5, 9), col(0x4a3c66), v3(px, 4.5, -5))
                addOutline(p, width: 0.06)
            }
            let throne = SCNNode()
            throne.position = v3(5.8, 0, -4)
            add(throne, bx(3, 7, 1, 0.4), col(0x6a1f2e), v3(0, 3.5, 0))
            add(throne, sph(0.4), Pal.gold, v3(-1.3, 7.1, 0))
            add(throne, sph(0.4), Pal.gold, v3(1.3, 7.1, 0))
            addOutline(throne, width: 0.06)
            root.addChildNode(throne)
            for i in 0..<16 {
                let l = 0.8 + Float(i * 29 % 60) / 40
                add(root, cap(0.18, CGFloat(l)), col(0x120d1c), v3(Float(i) * 1.3 - 10, 9.5 - l / 2, -3), flat: true)
            }
            return col(0x2a2140)
        }
    }

    static func lights(_ root: SCNNode, dark: Bool) {
        let amb = SCNLight()
        amb.type = .ambient
        amb.color = dark ? col(0x9a8cc0) : col(0xd8c8a8)
        amb.intensity = dark ? 380 : 520
        let an = SCNNode()
        an.light = amb
        root.addChildNode(an)
        let sun = SCNLight()
        sun.type = .directional
        sun.color = col(0xfff2dc)
        sun.intensity = dark ? 650 : 900
        sun.castsShadow = true
        sun.shadowMode = .deferred
        sun.shadowColor = UIColor(white: 0, alpha: 0.35)
        sun.shadowSampleCount = 4
        sun.shadowRadius = 2
        sun.orthographicScale = 14
        sun.shadowMapSize = CGSize(width: 1024, height: 1024)
        let sn = SCNNode()
        sn.light = sun
        sn.eulerAngles = v3(-0.95, 0.45, 0)
        root.addChildNode(sn)
    }
}
