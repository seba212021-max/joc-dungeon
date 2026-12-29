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
    case idle(Int), walk(Int), windup(Int), strike(Int), attack(combo: Int, frame: Int), roll(Int), shoot(Int), cast(Int), die(Int)
    public static let idleFrames = 4, walkFrames = 8, windupFrames = 2, strikeFrames = 2, attackFrames = 6, rollFrames = 6, castFrames = 3, dieFrames = 3
    /// Cadrele unui dușman și ale eroului.
    public static let enemy: [SpritePose] = {
        var l: [SpritePose] = []
        for k in 0..<idleFrames { l.append(.idle(k)) }
        for k in 0..<walkFrames { l.append(.walk(k)) }
        for k in 0..<windupFrames { l.append(.windup(k)) }
        for k in 0..<strikeFrames { l.append(.strike(k)) }
        for k in 0..<dieFrames { l.append(.die(k)) }
        return l
    }()
    public static let hero: [SpritePose] = {
        var l: [SpritePose] = []
        for k in 0..<idleFrames { l.append(.idle(k)) }
        for k in 0..<walkFrames { l.append(.walk(k)) }
        for c in 0..<3 { for k in 0..<attackFrames { l.append(.attack(combo: c, frame: k)) } }
        for k in 0..<rollFrames { l.append(.roll(k)) }
        for k in 0..<2 { l.append(.shoot(k)) }
        for k in 0..<castFrames { l.append(.cast(k)) }
        for k in 0..<dieFrames { l.append(.die(k)) }
        return l
    }()
    /// Numărul cadrului în foaie.
    public var code: Int {
        switch self {
        case .idle(let k): k; case .walk(let k): 4 + k; case .windup(let k): 12 + k; case .strike(let k): 15 + k
        case .attack(let c, let f): 18 + c * 6 + f; case .roll(let k): 36 + k; case .shoot(let k): 42 + k; case .cast(let k): 44 + k; case .die(let k): 48 + k
        }
    }
    /// Cadrele aceleiași mișcări, după numărul unuia dintre ele.
    public static func group(_ c: Int) -> [Int] {
        switch c { case 0..<4: Array(0..<4); case 4..<12: Array(4..<12); case 12..<18: [12, 13, 15, 16]; case 18..<36: Array((18 + (c - 18) / 6 * 6)..<(24 + (c - 18) / 6 * 6)); case 36..<42: Array(36..<42); case 42..<44: [42, 43]; case 44..<48: [44, 45, 46]; default: [48, 49, 50] }
    }
    func pose(_ g: Gait) -> Pose {
        var p = Pose(); p.time = 0.3
        // o buclă de respirație pentru fiecare fel de trup
        let loop: Float = switch g { case .blob, .flyer: 1.2566; case .floaty: 2.856; case .crystal: 3.1416; default: 2.618 }
        switch self {
        case .idle(let k): p.time = loop * Float(k) / Float(Self.idleFrames)
        case .walk(let k): p.speed = 1; p.walk = Float(k) / Float(Self.walkFrames); p.time = loop * p.walk + (k % 2 == 0 ? 0 : 0.037)
        case .windup(let k): p.windup = [0.55, 1][min(k, 1)]
        case .strike(let k): p.strike = [1, 0.45][min(k, 1)]
        case .attack(let c, let f): p.combo = c; p.attack = [0.08, 0.22, 0.31, 0.4, 0.55, 0.8][min(f, 5)]
        case .roll(let k): p.roll = (Float(k) + 0.5) / Float(Self.rollFrames)
        case .shoot(let k): p.draw = k == 0 ? 0.55 : 1
        case .cast(let k): p.cast = [0.18, 0.5, 0.82][min(k, 2)]
        case .die(let k): p.squash = k == 0 ? 0.3 : 0
        }
        return p
    }
    /// Cum cade trupul: fiecare fel altfel, ca pe telefon.
    func root(_ g: Gait, _ r: Affine) -> Affine {
        guard case .die(let i) = self else { return r }
        let k = Float(i + 1) / Float(Self.dieFrames)
        switch g {
        case .biped, .still: return r * .rotX(-1.45 * smooth(0, 0.8, k)) * .move(0, 0.12 * k, 0)
        case .blob: return r * .scale(1 + 0.9 * k, max(0.1, 1 - k), 1 + 0.9 * k)
        case .flyer: return r * .move(0, -0.5 * k * k, 0) * .rotZ(k * 2.6)
        case .floaty: return r * .move(0, 0.5 * k, 0) * .scale(1 - 0.35 * k, 1 + 0.45 * k, 1 - 0.35 * k)
        case .crystal: return r * .rotY(k * 2.4) * .scale(1 + 0.3 * k)
        case .crawler: return r * .move(0, 0.4 * sin(k * .pi), 0) * .rotZ(3.1 * smooth(0, 0.9, k)) * .move(0, -0.4 * k, 0)
        }
    }
}

/// O imagine decupată și locul ei: mijlocul față de punctul de pe podea de sub personaj, în pixeli, cu y în sus.
public struct Cel: Sendable {
    public var image: Bitmap, x: Float, y: Float
    /// Fără marginile goale: locul pe ecran rămâne același, memoria scade mult.
    func trimmed() -> Cel {
        let w = image.width, h = image.height; var x0 = w, x1 = -1, y0 = h, y1 = -1
        for j in 0..<h { for i in 0..<w where image.data[(j * w + i) * 4 + 3] > 0 { x0 = min(x0, i); x1 = max(x1, i); y0 = min(y0, j); y1 = max(y1, j) } }
        guard x1 >= x0 else { return Cel(image: Bitmap(1, 1), x: x, y: y) }
        x0 = max(0, x0 - 1); y0 = max(0, y0 - 1); x1 = min(w - 1, x1 + 1); y1 = min(h - 1, y1 + 1)
        var o = Bitmap(x1 - x0 + 1, y1 - y0 + 1); if o.width == w, o.height == h { return self }
        for j in 0..<o.height { let s = ((y0 + j) * w + x0) * 4, d = j * o.width * 4; o.data.replaceSubrange(d..<(d + o.width * 4), with: image.data[s..<(s + o.width * 4)]) }
        return Cel(image: o, x: x + Float(x0) + Float(o.width - w) / 2, y: y - Float(y0) - Float(o.height - h) / 2)
    }
}

/// Sprite-uri randate din modelele voxel, pentru SpriteKit.
public enum Sprites {
    public static let scale = Stage.scale
    static let sun = normalize(F3(0.30, 1, 0.62))

    /// Piesele unui dușman într-un cadru.
    static func enemyParts(_ id: String, dir: Int, pose: SpritePose, phase: Int = 0) -> ([Instance], [Int]) {
        let lib = ModelLibrary.shared, m = lib.model(id), root = pose.root(m.gait, .rotY(angle(dir)))
        var p = pose.pose(m.gait); p.style = "sword"
        let s = Animator.solve(m, root: root, p), on = m.parts.indices.filter { m.parts[$0].from <= phase && phase <= m.parts[$0].to }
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
        return (l, ids)
    }
    static func heroParts(_ l: Loadout, dir: Int, pose: SpritePose) -> ([Instance], [Int]) {
        let lib = ModelLibrary.shared, m = lib.model("hero_" + l.armor.definition().style), root = pose.root(m.gait, .rotY(angle(dir)))
        var p = pose.pose(m.gait); p.style = l.melee.definition().style
        let s = Animator.solve(m, root: root, p)
        func glow(_ r: Rarity) -> F4 { F4(0, 0, 0, charm(r)) }
        var ids = m.parts.map(\.mesh), li = s.parts.map { Instance($0) }
        for (id, t, c) in lib.honors(l.rebirths, s.parts, 0) { ids.append(lib.mesh(id)); li.append(Instance(t, tint: c)) }
        if case .shoot = pose { ids.append(lib.mesh(l.ranged.definition().model)); li.append(Instance(s.offhand * .rotX(1.55), fx: glow(l.ranged.rarity))) } else {
            let a: Float; if case .attack = pose { a = 2.75 } else { a = 1.15 }
            ids.append(lib.mesh(l.melee.definition().model)); li.append(Instance(s.hand * .rotX(a), fx: glow(l.melee.rarity)))
            if p.style == "daggers" { ids.append(lib.mesh(l.melee.definition().model)); li.append(Instance(s.offhand * .rotX(a), fx: glow(l.melee.rarity))) }
        }
        return (li, ids)
    }
    public static func enemy(_ id: String, dir: Int, pose: SpritePose, phase: Int = 0, supersample: Int = 2) -> (body: Cel, shadow: Cel) { let (l, ids) = enemyParts(id, dir: dir, pose: pose, phase: phase); return cel(l, ids, rim: (255, 104, 84), ss: supersample) }
    public static func hero(_ l: Loadout, dir: Int, pose: SpritePose, supersample: Int = 1) -> (body: Cel, shadow: Cel) { let (li, ids) = heroParts(l, dir: dir, pose: pose); return cel(li, ids, rim: (255, 238, 190), ss: supersample) }
    /// Un obiect mic (pradă, săgeată), centrat pe mijlocul lui.
    public static func object(_ id: String, turn: Float = 0.5, size: Float = 1, glow: Float = 0, rim: (Int, Int, Int) = (24, 16, 26), tilt: Affine = .identity) -> Cel {
        let lib = ModelLibrary.shared, k = lib.mesh(id), m = lib.meshes[k]
        return cel([Instance(.rotY(turn) * tilt * .scale(size) * .move(-(m.lo + m.hi) / 2), tint: F4(1, 1, 1, glow))], [k], rim: rim, ss: 3).body
    }

    /// Randează strâns în jurul modelului, cu margini netede, contur luminos și umbra adevărată, la jumătate de rezoluție.
    static func cel(_ l0: [Instance], _ ids: [Int], rim: (Int, Int, Int), ss: Int) -> (body: Cel, shadow: Cel) {
        let lib = ModelLibrary.shared, k = scale, l = l0.map { var i = $0; i.fx.z = 0.8; return i }
        var lo = SIMD2<Float>(99, 99), hi = -lo, sl = lo, sh = hi
        for (i, id) in zip(l, ids) { let m = lib.meshes[id]; for c in 0..<8 {
            let p = i.m.apply(F3(c & 1 == 0 ? m.lo.x : m.hi.x, c & 2 == 0 ? m.lo.y : m.hi.y, c & 4 == 0 ? m.lo.z : m.hi.z)), q = SIMD2(dot(p, Iso.right), dot(p, Iso.up)); lo = pointwiseMin(lo, q); hi = pointwiseMax(hi, q)
            var g = p - sun * (max(0, p.y) / sun.y); g.y = 0; let r = SIMD2(dot(g, Iso.right), dot(g, Iso.up)); sl = pointwiseMin(sl, r); sh = pointwiseMax(sh, r)
        } }
        func fit(_ a: SIMD2<Float>, _ b: SIMD2<Float>, _ k: Float, _ pad: Float) -> (Int, Int, F3, Mat4) { // un pixel întreg pentru fiecare margine
            let x0 = (a.x * k).rounded(.down) - pad, y0 = (a.y * k).rounded(.down) - pad, W = Int((b.x * k).rounded(.up) + pad - x0), H = Int((b.y * k).rounded(.up) + pad - y0)
            let c = Iso.right * ((x0 + Float(W) / 2) / k) + Iso.up * ((y0 + Float(H) / 2) / k); return (W, H, c, Mat4.ortho(Float(W) / k, Float(H) / k, near: 0.1, far: 40) * Mat4.look(from: c + Iso.dir * 20, to: c))
        }
        let (W, H, c, vp) = fit(lo, hi, k, 4), d = Iso.dir
        // aceeași lumină ca în lume, puțin mai plină, ca personajele să iasă din fundal
        let u = Uniforms(viewProj: vp, shadow: vp, eye: F4(c.x + d.x * 20, c.y + d.y * 20, c.z + d.z * 20, 0.6), sun: F4(sun.x, sun.y, sun.z, 1.15), sunColor: F4(1, 0.94, 0.84, 0), sky: F4(0.38, 0.42, 0.58, 0), ground: F4(0.26, 0.19, 0.20, 0), fog: .zero, focus: F4(c.x, 0, c.z, 0), params: F4(0, 1.05, 0, 1.14))
        var f = RenderFrame(uniforms: u); f.batches = zip(ids, l).map { Batch(mesh: $0, instances: [$1], castsShadow: false) }
        let big = SoftwareRenderer.render(f, chunks: [], width: W * ss, height: H * ss, transparent: true)
        let body = rimmed(ss == 1 ? big : shrink(big, ss), color: rim)
        let (SW, SH, sc, svp) = fit(sl, sh, k / 2, 2), a = SoftwareRenderer.cast(l, ids, svp, sun: sun, width: SW, height: SH)
        var s = Bitmap(SW, SH)
        for y in 0..<SH { for x in 0..<SW { var q: Float = 0; for j in -1...1 { for i in -1...1 where x + i >= 0 && y + j >= 0 && x + i < SW && y + j < SH { q += a[(y + j) * SW + x + i] } }; s.data[(y * SW + x) * 4 + 3] = UInt8(q / 9 * 255) } }
        return (Cel(image: body, x: dot(c, Iso.right) * k, y: dot(c, Iso.up) * k), Cel(image: s, x: dot(sc, Iso.right) * k / 2, y: dot(sc, Iso.up) * k / 2)) // umbra e la jumătate, deci și locul ei
    }
    static func shrink(_ b: Bitmap, _ ss: Int) -> Bitmap {
        var o = Bitmap(b.width / ss, b.height / ss)
        for y in 0..<o.height { for x in 0..<o.width {
            var s = SIMD4<Int>.zero
            for j in 0..<ss { for i in 0..<ss { let k = ((y * ss + j) * b.width + x * ss + i) * 4, a = Int(b.data[k + 3]); if a > 0 { s &+= SIMD4(Int(b.data[k]) * a, Int(b.data[k + 1]) * a, Int(b.data[k + 2]) * a, a) } } }
            if s.w > 0 { let k = (y * o.width + x) * 4; o.data[k] = UInt8(s.x / s.w); o.data[k + 1] = UInt8(s.y / s.w); o.data[k + 2] = UInt8(s.z / s.w); o.data[k + 3] = UInt8(s.w / (ss * ss)) }
        } }
        return o
    }
    /// Contur de doi pixeli: întâi lumina personajului, apoi o margine închisă și moale care îl desprinde de fundal.
    static func rimmed(_ b: Bitmap, color c: (Int, Int, Int)) -> Bitmap {
        let w = b.width, h = b.height; var d = [Int32](repeating: 99, count: w * h), o = b
        for i in 0..<(w * h) where b.data[i * 4 + 3] > 127 { d[i] = 0 }
        // distanța până la siluetă, în zecimi de pixel, din două treceri
        for y in 0..<h { for x in 0..<w { let i = y * w + x; if d[i] == 0 { continue }; var m = d[i]; if x > 0 { m = min(m, d[i - 1] + 10) }; if y > 0 { m = min(m, d[i - w] + 10); if x > 0 { m = min(m, d[i - w - 1] + 14) }; if x < w - 1 { m = min(m, d[i - w + 1] + 14) } }; d[i] = m } }
        for y in (0..<h).reversed() { for x in (0..<w).reversed() { let i = y * w + x; if d[i] == 0 { continue }; var m = d[i]; if x < w - 1 { m = min(m, d[i + 1] + 10) }; if y < h - 1 { m = min(m, d[i + w] + 10); if x < w - 1 { m = min(m, d[i + w + 1] + 14) }; if x > 0 { m = min(m, d[i + w - 1] + 14) } }; d[i] = m } }
        for i in 0..<(w * h) where d[i] < 40 {
            let own = Int(b.data[i * 4 + 3]); if own == 255 { continue }
            let q = Int(d[i]), a = q <= 14 ? 255 : q <= 22 ? 205 : q <= 30 ? 96 : 40, lit = q <= 14 ? 100 : q <= 22 ? 55 : 0, out = own + a * (255 - own) / 255
            for (e, v) in [c.0, c.1, c.2].enumerated() { let k = (v * lit + 14 * (100 - lit)) / 100; o.data[i * 4 + e] = UInt8((Int(b.data[i * 4 + e]) * own + k * (out - own)) / max(1, out)) }
            o.data[i * 4 + 3] = UInt8(out)
        }
        return o
    }
    /// Direcția privirii: 0 = +x în lume, apoi din 45 în 45 de grade.
    public static func direction(_ a: Double) -> Int { ((Int((a / (.pi / 4)).rounded()) % 8) + 8) % 8 }
    static func angle(_ d: Int) -> Float { yaw(Double(d) * .pi / 4) }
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
