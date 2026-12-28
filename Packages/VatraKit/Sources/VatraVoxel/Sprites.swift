import Foundation
import VatraCore

/// Proiecția izometrică a ceasului: aceeași direcție de privire ca pe telefon, dar ortografică.
public enum Iso {
    static let dir = normalize(F3(1, 1.28, 1)), right = normalize(F3(1, 0, -1)), up = cross(right, -dir)
    /// Punct din lume → plan, în unități de lume.
    public static func project(_ p: Vec2, _ h: Double = 0) -> (x: Double, y: Double) { let q = F3(Float(p.x), Float(h), Float(p.y)); return (Double(dot(q, right)), Double(dot(q, up))) }
    public static func unproject(_ x: Double, _ y: Double) -> Vec2 { let k = 0.70710678, g = y / Double(up.x * 1.41421356); return Vec2(k * x + k * g, -k * x + k * g) }
    public static func depth(_ p: Vec2) -> Double { p.x + p.y }
}

/// Cadrele animate pe care le poate cere ceasul.
public enum SpritePose: Hashable, Sendable {
    case idle, walk(Int), windup, strike, attack(combo: Int, frame: Int), roll(Int), shoot
    public static let walkFrames = 4, attackFrames = 3, rollFrames = 4
    var pose: Pose {
        var p = Pose(); p.time = 0.3
        switch self {
        case .idle: break
        case .walk(let k): p.speed = 1; p.walk = (Float(k) + 0.5) / Float(Self.walkFrames)
        case .windup: p.windup = 1
        case .strike: p.strike = 1
        case .attack(let c, let f): p.combo = c; p.attack = [0.18, 0.36, 0.6][min(f, 2)]
        case .roll(let k): p.roll = (Float(k) + 0.5) / Float(Self.rollFrames)
        case .shoot: p.draw = 1
        }
        return p
    }
}

/// Sprite-uri randate din modelele voxel, pentru SpriteKit.
public enum Sprites {
    public static let span: Float = 2.3 // câte unități de lume acoperă un sprite

    public static func enemy(_ id: String, dir: Int, pose: SpritePose, size: Int) -> Bitmap {
        let lib = ModelLibrary.shared, m = lib.model(id), root = Affine.rotY(angle(dir))
        var p = pose.pose; p.style = "sword"
        let s = Animator.solve(m, root: root, p)
        var ids = m.parts.map(\.mesh), l = s.parts.map { Instance($0) }
        func add(_ n: String, _ t: Affine) { ids.append(lib.mesh(n)); l.append(Instance(t)) }
        switch id {
        case "pandar": add("w_bow", s.offhand * .rotX(1.4))
        case "scufar": add("scut", root * .move(0.1, 0.72, 0.42)); add("w_spear", s.hand * .rotX(1.5) * .scale(0.85))
        case "cioplitor": add("w_pick", s.hand * .rotX(1.0))
        default: break
        }
        return draw(l, ids, size)
    }
    public static func hero(_ l: Loadout, dir: Int, pose: SpritePose, size: Int) -> Bitmap {
        let lib = ModelLibrary.shared, m = lib.model("hero_" + l.armor.definition().style)
        var p = pose.pose; p.style = l.melee.definition().style
        let s = Animator.solve(m, root: .rotY(angle(dir)), p)
        var ids = m.parts.map(\.mesh), li = s.parts.map { Instance($0) }
        if case .shoot = pose { ids.append(lib.mesh("w_" + l.ranged.definition().style)); li.append(Instance(s.offhand * .rotX(1.55))) } else {
            let a: Float; if case .attack = pose { a = 2.75 } else { a = 1.15 }
            ids.append(lib.mesh("w_" + p.style)); li.append(Instance(s.hand * .rotX(a)))
            if p.style == "daggers" { ids.append(lib.mesh("w_daggers")); li.append(Instance(s.offhand * .rotX(a))) }
        }
        return draw(li, ids, size)
    }
    /// Direcția privirii: 0 = +x în lume, apoi din 45 în 45 de grade.
    public static func direction(_ a: Double) -> Int { ((Int((a / (.pi / 4)).rounded()) % 8) + 8) % 8 }
    static func angle(_ d: Int) -> Float { yaw(Double(d) * .pi / 4) }
    static func draw(_ l: [Instance], _ ids: [Int], _ size: Int) -> Bitmap { Icons.render(l, meshes: ids, size: size, center: F3(0, 0.62, 0), span: span, dir: Iso.dir, supersample: 1) }

    /// Fundalul arenei, randat o singură dată. `center` = punctul din lume aflat în mijlocul imaginii.
    public static func arena(_ d: Dungeon, pixelsPerUnit k: Float, margin: Float = 1.5) -> (image: Bitmap, center: Vec2) {
        let c = Vec2(Double(d.width) / 2, Double(d.height) / 2), w = (Float(d.width + d.height) * 0.7071 + margin * 2) * k, h = (Float(d.width + d.height) * 0.7071 * Iso.up.x * -1.41421356 * -1 + margin * 2 + 2) * k
        let W = Int(w) / 4 * 4, H = Int(abs(h)) / 4 * 4, ctr = F3(Float(c.x), 0, Float(c.y)), chunks = WorldMesher(d).build(), th = Theme.of(d.zone)
        let vp = Mat4.ortho(Float(W) / k, Float(H) / k, near: 1, far: 80) * Mat4.look(from: ctr + Iso.dir * 40, to: ctr)
        let sun = normalize(F3(0.30, 1, 0.62)), sm = Mat4.ortho(34, 34, near: 1, far: 60) * Mat4.look(from: ctr + sun * 30, to: ctr)
        let e = ctr + Iso.dir * 40
        let u = Uniforms(viewProj: vp, shadow: sm, eye: F4(e.x, e.y, e.z, 0), sun: F4(sun.x, sun.y, sun.z, th.sunPower), sunColor: F4(th.sun.x, th.sun.y, th.sun.z, 0), sky: F4(th.sky.x, th.sky.y, th.sky.z, 1024), ground: F4(th.ground.x, th.ground.y, th.ground.z, 0), fog: F4(th.fog.x, th.fog.y, th.fog.z, 0), focus: F4(ctr.x, 0, ctr.z, 0), params: F4(1, 0.95, 0, 1.05))
        var f = RenderFrame(uniforms: u); f.chunks = Array(chunks.indices)
        return (SoftwareRenderer.render(f, chunks: chunks, width: W, height: H), c)
    }
}
public extension Theme { static func fogColor(_ zone: String) -> (Double, Double, Double) { let f = of(zone).fog; return (Double(f.x.squareRoot()), Double(f.y.squareRoot()), Double(f.z.squareRoot())) } }
