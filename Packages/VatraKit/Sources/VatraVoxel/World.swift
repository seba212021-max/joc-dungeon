import Foundation
import VatraCore

/// Identitatea vizuală a unei zone.
public struct Theme: Sendable {
    public var floor: F3, floorAlt: F3, wall: F3, wallTop: F3, accent: F3, light: F3, liquid: F3, fog: F3, sun: F3, sky: F3, ground: F3
    public var floorLayer: Layer, altLayer: Layer, wallLayer: Layer, liquidLayer: Layer
    public var sunPower: Float, fogDensity: Float, liquidGlow: Float, wallHeight: Float
    public static func of(_ zone: String) -> Theme {
        switch zone {
        case "galerii": Theme(floor: hex(0x86765C), floorAlt: hex(0x5C8456), wall: hex(0x74807A), wallTop: hex(0x567E5C), accent: hex(0x7AF0C8), light: hex(0x6FF2C0), liquid: hex(0x2C8A78), fog: hex(0x10251F), sun: hex(0xFFF0C4), sky: hex(0x6E9C94), ground: hex(0x3C4A2C), floorLayer: .dirt, altLayer: .moss, wallLayer: .stone, liquidLayer: .liquid, sunPower: 1.15, fogDensity: 0.9, liquidGlow: 0.25, wallHeight: 2.6)
        case "cisterne": Theme(floor: hex(0x72909C), floorAlt: hex(0x587E92), wall: hex(0x5A7688), wallTop: hex(0x86AAB6), accent: hex(0x5CE0FF), light: hex(0x55CFFF), liquid: hex(0x1FA8E0), fog: hex(0x07202F), sun: hex(0xCFEBFF), sky: hex(0x5C8FB4), ground: hex(0x24485C), floorLayer: .tiles, altLayer: .tiles, wallLayer: .brick, liquidLayer: .liquid, sunPower: 0.95, fogDensity: 1.0, liquidGlow: 0.55, wallHeight: 2.8)
        case "ocna": Theme(floor: hex(0xB08C90), floorAlt: hex(0xC6A8A6), wall: hex(0xB48890), wallTop: hex(0xD8C4C2), accent: hex(0xFFB05A), light: hex(0xFFAE5C), liquid: hex(0x4FC9C0), fog: hex(0x3E2234), sun: hex(0xFFDCC0), sky: hex(0xB48CA4), ground: hex(0x7A5058), floorLayer: .salt, altLayer: .salt, wallLayer: .salt, liquidLayer: .liquid, sunPower: 1.1, fogDensity: 0.85, liquidGlow: 0.35, wallHeight: 3.0)
        case "forja": Theme(floor: hex(0x645862), floorAlt: hex(0x524A56), wall: hex(0x564A56), wallTop: hex(0x746470), accent: hex(0xFF7A2A), light: hex(0xFF8A34), liquid: hex(0xFF6A1E), fog: hex(0x260C08), sun: hex(0xFFD8BE), sky: hex(0x6E6478), ground: hex(0x5A2E22), floorLayer: .basalt, altLayer: .metal, wallLayer: .basalt, liquidLayer: .lava, sunPower: 0.85, fogDensity: 1.0, liquidGlow: 1, wallHeight: 2.8)
        case "bolta": Theme(floor: hex(0x5C587E), floorAlt: hex(0x716A98), wall: hex(0x504A74), wallTop: hex(0x7C72A8), accent: hex(0xD68AFF), light: hex(0xC070FF), liquid: hex(0x7A3AF0), fog: hex(0x100824), sun: hex(0xD0C4FF), sky: hex(0x6A5CB0), ground: hex(0x2C2056), floorLayer: .rune, altLayer: .stone, wallLayer: .brick, liquidLayer: .liquid, sunPower: 0.9, fogDensity: 1.05, liquidGlow: 0.8, wallHeight: 3.0)
        default: Theme(floor: hex(0x8A7660), floorAlt: hex(0x5F8258), wall: hex(0x767C88), wallTop: hex(0x5A7C62), accent: hex(0xFFC46B), light: hex(0xFFB862), liquid: hex(0x2F8AC0), fog: hex(0x152238), sun: hex(0xFFE2B8), sky: hex(0x6480B0), ground: hex(0x3A4A38), floorLayer: .grass, altLayer: .grass, wallLayer: .stone, liquidLayer: .liquid, sunPower: 1.05, fogDensity: 0.7, liquidGlow: 0.3, wallHeight: 1.6)
        }
    }
}

public struct WorldChunk: Sendable { public var mesh: Mesh, x: Int, y: Int, revision = 0 }

/// Transformă grila nivelului în mesh-uri statice, cu ocluzie și lumină pre-calculate.
public struct WorldMesher {
    public static let chunk = 12
    let g: Dungeon, th: Theme
    var lamps: [(p: F3, c: F3, r: Float)] = []
    var lampsAt: [Int: [Int]] = [:]
    public private(set) var emitters: [(pos: F3, color: F3)] = [] // pentru particule ambientale

    public init(_ d: Dungeon) {
        g = d; th = Theme.of(d.zone)
        for y in 0..<g.height { for x in 0..<g.width {
            let t = g[x, y], c = F3(Float(x) + 0.5, 0.7, Float(y) + 0.5)
            if t == .light { lamps.append((c, th.light * 1.5, 5.5)); emitters.append((c, th.light)) }
            else if t == .liquid && th.liquidGlow > 0.5 && (x + y * 2) % 3 == 0 { lamps.append((F3(c.x, 0.1, c.z), th.liquid * (0.75 * th.liquidGlow), 3.2)); if hash(x, y) > 0.5 { emitters.append((F3(c.x, -0.2, c.z), th.liquid)) } }
        } }
        // lumina se răspândește doar prin tile-uri deschise: nu trece prin pereți
        for (k, l) in lamps.enumerated() {
            let s = IPoint(Int(l.p.x), Int(l.p.z)), lim = Int(l.r) + 1
            var seen: [IPoint: Int] = [s: 0], q = [s], i = 0
            while i < q.count {
                let c = q[i]; i += 1; let d = seen[c]!
                lampsAt[c.y * g.width + c.x, default: []].append(k)
                if d >= lim || (g[c].blocksShots && c != s) || g[c] == .void { continue }
                for v in [IPoint(1, 0), IPoint(-1, 0), IPoint(0, 1), IPoint(0, -1)] { let n = IPoint(c.x + v.x, c.y + v.y); if seen[n] == nil, n.x >= 0, n.y >= 0, n.x < g.width, n.y < g.height { seen[n] = d + 1; q.append(n) } }
            }
        }
    }

    func solid(_ x: Int, _ y: Int) -> Bool { switch g[x, y] { case .wall, .cracked, .pillar: true; default: false } }
    /// Pereții dinspre cameră rămân joși, ca să nu acopere jocul.
    public func height(_ x: Int, _ y: Int) -> Float {
        switch g[x, y] {
        case .wall, .cracked:
            func open(_ a: Int, _ b: Int) -> Bool { let t = g[a, b]; return t != .void && t != .wall && t != .cracked }
            if open(x - 1, y - 1) || open(x - 1, y) || open(x, y - 1) || open(x - 2, y - 2) || open(x - 1, y - 2) || open(x - 2, y - 1) { return g[x, y] == .cracked ? 0.75 : 0.45 }
            let n = hash(x, y, 7)
            return (g[x, y] == .cracked ? 1.9 : th.wallHeight - 0.5 + (n > 0.7 ? 0.5 : n > 0.4 ? 0.25 : 0))
        case .pillar: return th.wallHeight * 0.62
        default: return 0
        }
    }
    func light(_ x: Int, _ y: Int, _ p: F3, _ n: F3) -> F3 {
        var s = F3.zero
        for k in lampsAt[y * g.width + x] ?? [] {
            let l = lamps[k], d = l.p - p, len = length(d)
            if len < l.r { let a = 1 - len / l.r; s += l.c * (a * a * (0.35 + 0.65 * max(0, dot(n, d / max(len, 0.01))))) }
        }
        return pointwiseMin(s, F3(repeating: 2))
    }

    public func build() -> [WorldChunk] {
        let c = Self.chunk
        var out: [WorldChunk] = []
        for cy in 0...((g.height - 1) / c) { for cx in 0...((g.width - 1) / c) { if let w = chunk(cx, cy) { out.append(w) } } }
        return out
    }
    public func chunk(_ cx: Int, _ cy: Int) -> WorldChunk? {
        var m = Mesh()
        for y in (cy * Self.chunk)..<min(g.height, (cy + 1) * Self.chunk) { for x in (cx * Self.chunk)..<min(g.width, (cx + 1) * Self.chunk) where g[x, y] != .void { tile(x, y, &m) } }
        return m.vertices.isEmpty ? nil : WorldChunk(mesh: m, x: cx, y: cy)
    }

    private func tile(_ x: Int, _ y: Int, _ m: inout Mesh) {
        let t = g[x, y], fx = Float(x), fz = Float(y), n = hash(x, y)
        func lit(_ p: F3, _ nn: F3) -> F3 { light(x, y, p, nn) }
        switch t {
        case .floor, .decor, .plank, .light, .pillar, .gate:
            let alt = t == .decor || hash(x / 2, y / 2, 3) > 0.72
            let col = t == .plank ? hex(0x9A6F42) : (alt ? th.floorAlt : th.floor) * (0.86 + 0.24 * n)
            let layer: Layer = t == .plank ? .planks : alt ? th.altLayer : th.floorLayer
            // ocluzie din pereții vecini
            func corner(_ dx: Int, _ dy: Int) -> Float { let k = (solid(x + dx, y) ? 1 : 0) + (solid(x, y + dy) ? 1 : 0) + (solid(x + dx, y + dy) ? 1 : 0); return [1, 0.74, 0.56, 0.45][k] }
            let p = Mesh.corners(F3(fx, -1, fz), F3(fx + 1, 0, fz + 1), 2)
            m.quad(p, normal: 2, color: col, layer: layer, ao: [corner(-1, 1), corner(1, 1), corner(1, -1), corner(-1, -1)], uv: flip(n), light: p.map { lit($0, F3(0, 1, 0)) })
            // laturile platformei, spre lichid sau gol
            for (f, dx, dy) in [(0, 1, 0), (1, -1, 0), (4, 0, 1), (5, 0, -1)] { let q = g[x + dx, y + dy]; if q == .liquid || q == .void { side(x, y, f, 0, q == .liquid ? -0.7 : -3, col * 0.72, th.wallLayer, &m) } }
            if t == .decor { decor(x, y, &m) }
            if t == .light { lamp(x, y, &m) }
            if t == .pillar { pillar(x, y, &m) }
        case .liquid:
            let p = Mesh.corners(F3(fx, -1, fz), F3(fx + 1, -0.28, fz + 1), 2)
            m.quad(p, normal: 2, color: th.liquid * (0.85 + 0.2 * n), layer: th.liquidLayer, emissive: th.liquidGlow, uv: [(0, 0), (1, 0), (1, 1), (0, 1)], light: p.map { lit($0, F3(0, 1, 0)) })
        case .wall, .cracked:
            let h = height(x, y), base = th.wall * (0.84 + 0.28 * n), layer: Layer = t == .cracked ? .cracked : th.wallLayer
            let top = Mesh.corners(F3(fx, 0, fz), F3(fx + 1, h, fz + 1), 2)
            m.quad(top, normal: 2, color: (hash(x / 2, y / 2, 9) > 0.55 ? th.wallTop : th.wall) * (0.85 + 0.25 * n), layer: hash(x / 2, y / 2, 9) > 0.55 ? th.altLayer : th.wallLayer, uv: flip(n), light: top.map { lit($0, F3(0, 1, 0)) })
            for (f, dx, dy) in [(0, 1, 0), (1, -1, 0), (4, 0, 1), (5, 0, -1)] {
                let q = g[x + dx, y + dy], hn = height(x + dx, y + dy)
                let lowest: Float = q == .void ? -3 : q == .liquid ? -0.7 : hn
                if h > lowest { side(x, y, f, h, lowest, t == .cracked ? base * 1.25 : base, layer, &m, lightFrom: q == .void ? nil : IPoint(x + dx, y + dy)) }
            }
            if h > 1, hash(x, y, 21) > 0.82, g[x, y + 1].walkable { hanging(x, y, &m) }
        case .void: break
        }
    }
    /// Orientare aleatorie a texturii, ca podeaua să nu se repete vizibil.
    private func flip(_ n: Float) -> [(Float, Float)] {
        let u: [(Float, Float)] = [(0, 0), (1, 0), (1, 1), (0, 1)], k = Int(n * 3.99)
        return (0..<4).map { u[($0 + k) % 4] }
    }
    private func side(_ x: Int, _ y: Int, _ f: Int, _ h: Float, _ lo: Float, _ col: F3, _ layer: Layer, _ m: inout Mesh, lightFrom: IPoint? = nil) {
        var top = h
        while top > lo + 0.001 {
            let b = max(lo, top == h && h != h.rounded(.down) && h > 0 ? h.rounded(.down) : top - 1)
            let p = Mesh.corners(F3(Float(x), b, Float(y)), F3(Float(x + 1), top, Float(y + 1)), f), nn = faceNormals[f]
            func shade(_ yy: Float) -> Float { yy >= 0 ? (yy < 0.05 ? 0.55 : 1) : max(0.06, 0.6 + yy * 0.22) }
            let l = lightFrom ?? IPoint(x, y)
            m.quad(p, normal: f, color: col, layer: layer, ao: p.map { shade($0.y) }, uv: [(0, 0), (1, 0), (1, top - b), (0, top - b)], light: p.map { light(l.x, l.y, $0, nn) })
            top = b
        }
    }
    private func pillar(_ x: Int, _ y: Int, _ m: inout Mesh) {
        let c = F3(Float(x) + 0.5, 0, Float(y) + 0.5), h = height(x, y)
        let l: (F3, F3) -> F3 = { light(x, y, $0, $1) }
        m.box(c + F3(-0.44, 0, -0.44), c + F3(0.44, 0.22, 0.44), color: th.wall * 0.9, layer: th.wallLayer, faces: 55, light: l, bottomAO: 0.6)
        var b: Float = 0.22
        while b < h - 0.3 { let t = min(b + 0.7, h - 0.2); m.box(c + F3(-0.33, b, -0.33), c + F3(0.33, t, 0.33), color: th.wall * (0.95 + 0.15 * hash(x, y, Int(b * 10))), layer: th.wallLayer, faces: 51, light: l); b = t }
        m.box(c + F3(-0.44, h - 0.2, -0.44), c + F3(0.44, h, 0.44), color: th.wallTop, layer: th.wallLayer, light: l)
    }
    /// Sursa de lumină a zonei: ciuperci, cristale, felinare sau crăpături de lavă.
    private func lamp(_ x: Int, _ y: Int, _ m: inout Mesh) {
        let c = F3(Float(x) + 0.5, 0, Float(y) + 0.5)
        func b(_ o: F3, _ r: F3, _ col: F3, _ e: Float, _ layer: Layer = .plain) { m.box(c + o - F3(r.x, 0, r.z), c + o + F3(r.x, r.y, r.z), color: col, layer: layer, emissive: e, faces: 55, light: { light(x, y, $0, $1) }) }
        switch g.zone {
        case "galerii":
            for k in 0..<4 { let a = Float(k) * 1.7 + hash(x, y) * 6, r: Float = k == 0 ? 0 : 0.27, h: Float = k == 0 ? 0.62 : 0.2 + 0.2 * hash(x, y, k); let o = F3(cos(a) * r, 0, sin(a) * r)
                b(o, F3(0.05, h, 0.05), hex(0xE8DDB8), 0.15); b(o + F3(0, h, 0), F3(k == 0 ? 0.24 : 0.13, 0.1, k == 0 ? 0.24 : 0.13), th.accent, 0.95); b(o + F3(0, h + 0.1, 0), F3(k == 0 ? 0.15 : 0.07, 0.07, k == 0 ? 0.15 : 0.07), th.accent, 1) }
        case "ocna", "tabara", "tutorial":
            b(.zero, F3(0.1, 0.12, 0.1), hex(0x5A3A30), 0); b(F3(0, 0.12, 0), F3(0.045, 0.85, 0.045), hex(0x7A5236), 0, .planks); b(F3(0, 0.95, 0), F3(0.15, 0.05, 0.15), hex(0x4A3A34), 0); b(F3(0, 1.0, 0), F3(0.11, 0.22, 0.11), th.light, 1); b(F3(0, 1.22, 0), F3(0.16, 0.06, 0.16), hex(0x4A3A34), 0)
        case "forja":
            b(.zero, F3(0.3, 0.3, 0.3), hex(0x3A2F36), 0, .metal); b(F3(0, 0.3, 0), F3(0.36, 0.12, 0.36), hex(0x5A4A50), 0, .metal); b(F3(0, 0.42, 0), F3(0.24, 0.1, 0.24), hex(0xFF7A1E), 1); b(F3(0.04, 0.52, -0.02), F3(0.12, 0.14, 0.12), hex(0xFFC04A), 1)
        default:
            for k in 0..<5 { let a = Float(k) * 1.3 + hash(x, y) * 6, r: Float = k == 0 ? 0 : 0.24, h: Float = k == 0 ? 1.05 : 0.35 + 0.35 * hash(x, y, k), w: Float = k == 0 ? 0.13 : 0.08; b(F3(cos(a) * r, 0, sin(a) * r), F3(w, h, w), th.accent * (0.8 + 0.2 * hash(k, x)), 0.85, .crystal); b(F3(cos(a) * r, h, sin(a) * r), F3(w * 0.55, 0.1, w * 0.55), mix(th.accent, F3(1, 1, 1), 0.4), 1) }
        }
    }
    private func hanging(_ x: Int, _ y: Int, _ m: inout Mesh) {
        // plante, stalactite sau țevi pe fața peretelui
        let h = height(x, y), z = Float(y) + 1
        for k in 0..<4 { let o = 0.12 + Float(k) * 0.22, l = 0.3 + 0.8 * hash(x, y, k + 30); m.box(F3(Float(x) + o, h - l, z), F3(Float(x) + o + 0.09, h, z + 0.05), color: g.zone == "galerii" || g.zone == "tabara" ? hex(0x5E8A50) : th.wallTop, emissive: g.zone == "bolta" ? 0.2 : 0, faces: 61, light: { light(x, y + 1, $0, $1) }) }
    }
    private func decor(_ x: Int, _ y: Int, _ m: inout Mesh) {
        let l: (F3, F3) -> F3 = { light(x, y, $0, $1) }
        for k in 0..<5 {
            let r1 = hash(x, y, k + 40), r2 = hash(x, y, k + 50), r3 = hash(x, y, k + 60)
            let p = F3(Float(x) + 0.1 + 0.8 * r1, 0, Float(y) + 0.1 + 0.8 * r2)
            switch g.zone {
            case "galerii", "tabara": let h = 0.08 + 0.2 * r3; m.box(p, p + F3(0.05, h, 0.05), color: hex(r3 > 0.85 ? 0xF2D45A : 0x7AA45C), faces: 55, light: l)
            case "cisterne": if r3 > 0.5 { m.box(p, p + F3(0.12, 0.06 + 0.1 * r3, 0.12), color: hex(0x4FA08A), layer: .moss, faces: 55, light: l) }
            case "ocna": if r3 > 0.4 { m.box(p, p + F3(0.1 + 0.1 * r3, 0.08 + 0.22 * r3, 0.1 + 0.08 * r3), color: hex(0xFFF0EA), layer: .salt, faces: 55, light: l) }
            case "forja": if r3 > 0.45 { m.box(p, p + F3(0.14, 0.05 + 0.08 * r3, 0.12), color: hex(r3 > 0.85 ? 0xFF7A2A : 0x3A2E34), layer: .basalt, emissive: r3 > 0.85 ? 0.9 : 0, faces: 55, light: l) }
            default: if r3 > 0.4 { m.box(p, p + F3(0.07, 0.1 + 0.28 * r3, 0.07), color: th.accent * 0.8, layer: .crystal, emissive: 0.4, faces: 55, light: l) }
            }
        }
    }
}
