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
    public static let span: Float = 2.3 // câte unități de lume acoperă un sprite de dușman
    public static let heroSpan: Float = 4.8 // eroul are nevoie de loc pentru arma ridicată

    /// Locul de care are nevoie un model: boșii și dușmanii înalți primesc imagini mai mari. `center` = înălțimea mijlocului imaginii.
    public static func frame(_ id: String) -> (span: Float, center: Float) {
        let m = ModelLibrary.shared.model(id), h = m.height
        if GameData.shared.boss(id) != nil { return (h * 1.7, h * 0.46) }
        return h > 1.6 ? (h * 1.55, h * 0.48) : (span, 0.62)
    }
    public static func enemy(_ id: String, dir: Int, pose: SpritePose, size: Int, elite: Bool = false, phase: Int = 0) -> Bitmap {
        let lib = ModelLibrary.shared, m = lib.model(id), root = Affine.rotY(angle(dir))
        var p = pose.pose; p.style = "sword"
        let s = Animator.solve(m, root: root, p)
        // doar piesele fazei, cu lumina rece a dușmanilor pe margini
        let on = m.parts.indices.filter { m.parts[$0].from <= phase && phase <= m.parts[$0].to }
        var ids = on.map { m.parts[$0].mesh }, l = on.map { Instance(s.parts[$0]) }
        func add(_ n: String, _ t: Affine) { ids.append(lib.mesh(n)); l.append(Instance(t)) }
        switch id {
        case "pandar", "vanatoare": add("w_bow", s.offhand * .rotX(1.4))
        case "scufar": add("scut", root * .move(0.1, 0.72, 0.42)); add("w_spear", s.hand * .rotX(1.5) * .scale(0.85))
        case "cioplitor": add("w_pick", s.hand * .rotX(1.0))
        case "ocnasul": add("w_boss_pick", s.hand * .rotX(0.9))
        case "mesterul": add("w_boss_hammer", s.hand * .rotX(0.9))
        default: break
        }
        let f = frame(id)
        return Icons.outlined(draw(l, ids, size, f.span, f.center), width: max(1, Int(Float(size) / 60 * Self.span / f.span)), color: elite ? (255, 206, 92) : (255, 116, 96))
    }
    public static func hero(_ l: Loadout, dir: Int, pose: SpritePose, size: Int) -> Bitmap {
        let lib = ModelLibrary.shared, m = lib.model("hero_" + l.armor.definition().style)
        var p = pose.pose; p.style = l.melee.definition().style
        let s = Animator.solve(m, root: .rotY(angle(dir)), p)
        func glow(_ r: Rarity) -> F4 { F4(0, 0, 0, charm(r)) }
        var ids = m.parts.map(\.mesh), li = s.parts.map { Instance($0) }
        for (id, t, c) in lib.honors(l.rebirths, s.parts, 0) { ids.append(lib.mesh(id)); li.append(Instance(t, tint: c)) }
        if case .shoot = pose { ids.append(lib.mesh(l.ranged.definition().model)); li.append(Instance(s.offhand * .rotX(1.55), fx: glow(l.ranged.rarity))) } else {
            let a: Float; if case .attack = pose { a = 2.75 } else { a = 1.15 }
            ids.append(lib.mesh(l.melee.definition().model)); li.append(Instance(s.hand * .rotX(a), fx: glow(l.melee.rarity)))
            if p.style == "daggers" { ids.append(lib.mesh(l.melee.definition().model)); li.append(Instance(s.offhand * .rotX(a), fx: glow(l.melee.rarity))) }
        }
        return Icons.outlined(draw(li, ids, size, heroSpan), width: max(1, size / 88), color: (255, 240, 196))
    }
    /// Direcția privirii: 0 = +x în lume, apoi din 45 în 45 de grade.
    public static func direction(_ a: Double) -> Int { ((Int((a / (.pi / 4)).rounded()) % 8) + 8) % 8 }
    static func angle(_ d: Int) -> Float { yaw(Double(d) * .pi / 4) }
    static func draw(_ l: [Instance], _ ids: [Int], _ size: Int, _ span: Float = span, _ mid: Float = 0.62) -> Bitmap { Icons.render(l, meshes: ids, size: size, center: F3(0, mid, 0), span: span, dir: Iso.dir, supersample: 1) }

    /// Fundalul arenei, randat o singură dată. `center` = punctul din lume aflat în mijlocul imaginii.
    public static func arena(_ d: Dungeon, pixelsPerUnit k: Float, margin: Float = 3) -> (image: Bitmap, center: Vec2) {
        let c = Vec2(Double(d.width) / 2, Double(d.height) / 2), w = (Float(d.width + d.height) * 0.7071 + margin * 2) * k, h = (Float(d.width + d.height) * abs(Iso.up.x) + margin * 2 + 2) * k
        let W = Int(w) / 4 * 4, H = Int(h) / 4 * 4, ctr = F3(Float(c.x), 0, Float(c.y)), chunks = WorldMesher(d).build(), th = Theme.of(d.zone)
        let vp = Mat4.ortho(Float(W) / k, Float(H) / k, near: 1, far: 80) * Mat4.look(from: ctr + Iso.dir * 40, to: ctr)
        let sun = normalize(F3(0.30, 1, 0.62)), sm = Mat4.ortho(34, 34, near: 1, far: 60) * Mat4.look(from: ctr + sun * 30, to: ctr)
        let e = ctr + Iso.dir * 40
        let u = Uniforms(viewProj: vp, shadow: sm, eye: F4(e.x, e.y, e.z, 0), sun: F4(sun.x, sun.y, sun.z, th.sunPower), sunColor: F4(th.sun.x, th.sun.y, th.sun.z, 0), sky: F4(th.sky.x, th.sky.y, th.sky.z, 1024), ground: F4(th.ground.x, th.ground.y, th.ground.z, 0), fog: F4(th.fog.x, th.fog.y, th.fog.z, 0), focus: F4(ctr.x, 0, ctr.z, 0), params: F4(1, 0.95, 0, 1.05))
        var f = RenderFrame(uniforms: u); f.chunks = Array(chunks.indices)
        var img = SoftwareRenderer.render(f, chunks: chunks, width: W, height: H)
        // podeaua se liniștește: contrast mai mic și ton mai închis, ca personajele să iasă în față
        var sum = [0, 0, 0], n = 0
        for i in stride(from: 0, to: img.data.count, by: 64) { for q in 0..<3 { sum[q] += Int(img.data[i + q]) }; n += 1 }
        let mean = sum.map { $0 / max(1, n) }
        for i in stride(from: 0, to: img.data.count, by: 4) { let l = (Int(img.data[i]) * 3 + Int(img.data[i + 1]) * 6 + Int(img.data[i + 2])) / 10; for q in 0..<3 { let v = (Int(img.data[i + q]) * 3 + l) / 4; img.data[i + q] = UInt8((v * 62 + mean[q] * 38) * 84 / 10000) } }
        return (img, c)
    }

    /// Semnul de avertizare al telefonului, desenat în planul podelei. Imaginea are centrul în punctul lovit.
    /// `style`: 0 pericol, 1 efectul eroului, 2 pericol care vine după semn (șarjă, proiectil).
    public static func telegraph(_ s: TelegraphShape, angle: Double, fill: Float, style: Int, pixelsPerUnit k: Float) -> Bitmap {
        let R: Float; switch s { case .circle(let r): R = Float(r); case .cone(let r, _): R = Float(r); case .rect(let l, let w): R = Float((l * l + w * w / 4).squareRoot()) }
        let W = Int(R * k) * 2 + 2, H = Int(R * abs(Iso.up.x) * 1.41421356 * k) * 2 + 2, u = Vec2.fromAngle(angle), v = u.perpendicular
        let base = [F3(1, 0.24, 0.16), F3(0.36, 0.86, 1), F3(1, 0.36, 0.08)][min(2, max(0, style))], c = F4(base.x, base.y, base.z, 0.95)
        var o = Bitmap(W, H)
        for y in 0..<H { for x in 0..<W {
            let p = Iso.unproject(Double((Float(x) + 0.5 - Float(W) / 2) / k), Double((Float(H) / 2 - Float(y) - 0.5) / k)), a = Float(p.dot(u)), b = Float(p.dot(v)), f: F4
            switch s {
            case .circle(let r): f = Shade.fx(c, F4(a / Float(r), b / Float(r), fill, Float(r)), kind: 4, time: 0)
            case .cone(let r, let an): f = Shade.fx(c, F4(a / Float(r), b / Float(r), fill, (Float(an) * 50).rounded() * 32 + min(31, Float(r))), kind: 5, time: 0)
            case .rect(let l, let w): if a < 0 || a > Float(l) || abs(b) > Float(w) / 2 { continue }; f = Shade.fx(c, F4(a / Float(l), b / Float(w) * 2, fill, (Float(l) * 10).rounded() * 64 + min(63, Float(w) * 10)), kind: 6, time: 0)
            }
            let i = (y * W + x) * 4, al = min(1, max(0, f.w)); if al <= 0 { continue }
            o.data[i] = UInt8(min(1, f.x) * 255); o.data[i + 1] = UInt8(min(1, f.y) * 255); o.data[i + 2] = UInt8(min(1, f.z) * 255); o.data[i + 3] = UInt8(al * 255)
        } }
        return o
    }
}
