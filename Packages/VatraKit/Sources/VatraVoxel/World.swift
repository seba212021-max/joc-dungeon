import Foundation
import VatraCore

public struct WorldChunk: Sendable { public var mesh: Mesh, x: Int, y: Int, revision = 0 }

/// Decor care se mișcă: îl desenează compozitorul, cadru cu cadru.
public struct Feature: Sendable {
    public enum Kind: Sendable { case shaft, fogBank, gear, mushroom, rune, shard, crystal, spray, embers, smoke, ice, comb, book, dial, rib, tree }
    public var kind: Kind, p: F3, angle: Float = 0, scale: Float = 1, seed: Float = 0
}

/// Transformă grila nivelului în mesh-uri statice, cu ocluzie și lumină pre-calculate.
public struct WorldMesher {
    public static let chunk = 12, border = 9 // câte tile-uri de prăpastie se desenează în jurul hărții
    static let sides: [(f: Int, dx: Int, dy: Int)] = [(0, 1, 0), (1, -1, 0), (4, 0, 1), (5, 0, -1)]
    let g: Dungeon, th: Theme, stage: Int, mech: ZoneMechanic.Kind
    var lamps: [(p: F3, c: F3, r: Float)] = []
    var lampsAt: [Int: [Int]] = [:]
    var trail: Set<Int> = [], far: [Int] = [] // cărarea; distanța fiecărui gol până la nivel
    public private(set) var emitters: [(pos: F3, color: F3)] = [] // pentru particule ambientale
    public private(set) var features: [Feature] = []
    private let W: Int, H: Int

    /// `stage` = câte zone au fost terminate; schimbă doar tabăra.
    public init(_ d: Dungeon, stage: Int = 0, trail old: Set<Int>? = nil) {
        g = d; th = Theme.of(d.zone); mech = d.cover.isEmpty ? .spori : GameData.shared.zone(d.zone).mechanic.kind; self.stage = stage; W = d.width + Self.border * 2; H = d.height + Self.border * 2
        trail = old ?? Self.trails(d)
        // distanța până la nivel, pentru relieful prăpastiei
        far = Array(repeating: 99, count: W * H); var q: [(Int, Int)] = []
        for y in 0..<g.height { for x in 0..<g.width where g[x, y] != .void { far[(y + Self.border) * W + x + Self.border] = 0; q.append((x + Self.border, y + Self.border)) } }
        var i = 0; while i < q.count { let (x, y) = q[i]; i += 1; let k = far[y * W + x]; for (a, b) in [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)] where a >= 0 && b >= 0 && a < W && b < H && far[b * W + a] == 99 { far[b * W + a] = k + 1; q.append((a, b)) } }
        for y in 0..<g.height { for x in 0..<g.width {
            let t = g[x, y], c = F3(Float(x) + 0.5, 0.7, Float(y) + 0.5)
            if t == .light { lamps.append((c, th.light * 1.5, 5.5)); emitters.append((c, th.light)) }
            else if t == .liquid && th.liquidGlow > 0.5 && (x + y * 2) % 3 == 0 { lamps.append((F3(c.x, 0.1, c.z), th.liquid * (0.8 * th.liquidGlow), 3.4)); if hash(x, y) > 0.5 { emitters.append((F3(c.x, -0.2, c.z), th.liquid)) } }
        } }
        survey()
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
    /// Cărarea bătătorită care leagă camerele (în tabără: vatra de fiecare loc util).
    static func trails(_ d: Dungeon) -> Set<Int> {
        var out: Set<Int> = []
        let camp = d.zone == "tabara", from = camp ? (d.objects.first { $0.kind == .hearth }?.pos ?? d.start) : d.start
        let field = d.flood(from: from, openGate: true)
        let goals: [Vec2] = camp ? d.objects.filter { [.blacksmith, .merchant, .map, .dummy, .start, .campChest].contains($0.kind) }.map(\.pos) : d.rooms.map { Vec2(Double($0.x) + Double($0.w) / 2, Double($0.y) + Double($0.h) / 2) }
        for t in goals {
            var best: IPoint?, bd = Double.infinity
            let c = t.tile
            for y in (c.y - 2)...(c.y + 2) { for x in (c.x - 2)...(c.x + 2) where x >= 0 && y >= 0 && x < d.width && y < d.height && field[y * d.width + x] >= 0 { let q = Vec2(Double(x) + 0.5, Double(y) + 0.5).distance(t); if q < bd { bd = q; best = IPoint(x, y) } } }
            guard var p = best else { continue }
            var guardN = 0
            while field[p.y * d.width + p.x] > 0, guardN < 400 {
                guardN += 1; out.insert(p.y * d.width + p.x); let k = field[p.y * d.width + p.x]
                // alternează direcția preferată, ca drumul să șerpuiască
                let dirs = guardN % 5 < 3 ? [(1, 0), (0, 1), (-1, 0), (0, -1)] : [(0, 1), (1, 0), (0, -1), (-1, 0)]
                guard let n = dirs.map({ IPoint(p.x + $0.0, p.y + $0.1) }).first(where: { $0.x >= 0 && $0.y >= 0 && $0.x < d.width && $0.y < d.height && field[$0.y * d.width + $0.x] == k - 1 }) else { break }
                p = n
            }
        }
        return out
    }

    func solid(_ x: Int, _ y: Int) -> Bool { switch g[x, y] { case .wall, .cracked, .pillar: true; default: false } }
    private func open(_ a: Int, _ b: Int) -> Bool { let t = g[a, b]; return t != .void && t != .wall && t != .cracked }
    private func onTrail(_ x: Int, _ y: Int) -> Bool { x >= 0 && y >= 0 && x < g.width && y < g.height && trail.contains(y * g.width + x) }
    /// Pereții dinspre cameră rămân joși, ca să nu acopere jocul.
    public func height(_ x: Int, _ y: Int) -> Float {
        switch g[x, y] {
        case .wall, .cracked:
            if open(x - 1, y - 1) || open(x - 1, y) || open(x, y - 1) || open(x - 2, y - 2) || open(x - 1, y - 2) || open(x - 2, y - 1) { return g[x, y] == .cracked ? 0.75 : 0.45 }
            let n = hash(x / 2, y / 2, 7)
            return (g[x, y] == .cracked ? 1.9 : th.wallHeight - 0.5 + (n > 0.7 ? 0.5 : n > 0.4 ? 0.25 : 0))
        case .pillar: return th.wallHeight * 0.66
        default: return 0
        }
    }
    /// Cât de jos e stânca din prăpastie.
    private func cliff(_ x: Int, _ y: Int) -> Float {
        let a = x + Self.border, b = y + Self.border
        guard a >= 0, b >= 0, a < W, b < H else { return -8.5 }
        let d = Float(far[b * W + a]), n = Shade.vn(Float(x) * 0.31 + 7, Float(y) * 0.31), m = hash(x, y, 77)
        var h = -0.9 - 6.6 * smooth(0.5, 7, d + n * 3 - 1) + 1.4 * m * smooth(0, 3, d)
        if d == 1, n > 0.45 { h = -0.55 - 0.7 * m }
        return (h * 4).rounded() / 4
    }
    /// Un obiect înalt nu are voie să acopere locuri de joc.
    private func hides(_ x: Int, _ y: Int, _ height: Float) -> Bool { for k in 1...max(1, Int(height / 1.2) + 1) { for (a, b) in [(0, 0), (1, 0), (0, 1)] where open(x - k + a, y - k + b) { return true } }; return false }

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
        for cy in -1...((g.height + Self.border - 1) / c) { for cx in -1...((g.width + Self.border - 1) / c) { if let w = chunk(cx, cy) { out.append(w) } } }
        return out
    }
    public func chunk(_ cx: Int, _ cy: Int) -> WorldChunk? {
        var m = Mesh()
        for y in max(-Self.border, cy * Self.chunk)..<min(g.height + Self.border, (cy + 1) * Self.chunk) { for x in max(-Self.border, cx * Self.chunk)..<min(g.width + Self.border, (cx + 1) * Self.chunk) { if g[x, y] == .void { abyss(x, y, &m) } else { tile(x, y, &m) } } }
        return m.vertices.isEmpty ? nil : WorldChunk(mesh: m, x: cx, y: cy)
    }

    // MARK: Fațadele pereților înalți
    enum Module { case plain, pilaster, niche, banner, chains, vines, pipe, beam, window, bricks, rune, falls, gear, arch, icicles, comb, shelf, dial, ribs }
    /// Fațetele înalte, vizibile: fața +x (0) și +z (4) cu loc deschis în față.
    private func facade(_ x: Int, _ y: Int, _ f: Int) -> Module? {
        guard g[x, y] == .wall, height(x, y) > 1 else { return nil }
        let q = f == 0 ? g[x + 1, y] : g[x, y + 1]
        if q == .void || q == .wall || q == .cracked || q == .pillar { return nil }
        let i = f == 0 ? y : x, n = hash(x, y, 61 + f), z = g.zone
        if q == .liquid { return ["cisterne", "forja", "stup", "arhiva"].contains(z) ? (i % 2 == 0 ? .falls : .plain) : z == "ghetar" ? .icicles : z == "orologiu" ? (n > 0.5 ? .pipe : .dial) : z == "inima" ? .ribs : (n > 0.6 ? .vines : .bricks) }
        if q == .gate { return .plain }
        if i % 4 == 0 { return .pilaster }
        let l: [Module] = switch z {
        case "galerii": [.arch, .vines, .window, .bricks, .niche, .vines, .banner, .rune, .bricks]
        case "cisterne": [.falls, .pipe, .arch, .bricks, .niche, .falls, .window, .banner]
        case "ocna": [.beam, .bricks, .beam, .niche, .chains, .rune, .banner, .bricks]
        case "forja": [.gear, .pipe, .chains, .falls, .bricks, .gear, .banner, .window]
        case "bolta": [.arch, .rune, .banner, .niche, .window, .chains, .rune]
        case "ghetar": [.icicles, .window, .icicles, .niche, .bricks, .icicles, .banner, .arch]
        case "stup": [.comb, .falls, .comb, .niche, .comb, .banner, .window, .falls]
        case "arhiva": [.shelf, .window, .shelf, .falls, .niche, .shelf, .banner, .arch]
        case "orologiu": [.dial, .gear, .pipe, .dial, .banner, .gear, .niche, .window]
        case "inima": [.ribs, .rune, .ribs, .chains, .ribs, .banner, .niche]
        case "gradina": [.vines, .plain, .window, .vines, .niche, .vines, .plain, .banner]
        default: [.vines, .bricks, .plain, .banner, .vines, .niche]
        }
        return l[min(l.count - 1, Int(n * Float(l.count)))]
    }
    /// Găsește dinainte luminile și decorul mișcător, ca lumina statică să țină cont de ele.
    private mutating func survey() {
        for y in 0..<g.height { for x in 0..<g.width where g[x, y] == .wall { for f in [0, 4] {
            guard let k = facade(x, y, f) else { continue }
            func at(_ t: Float, _ h: Float, _ d: Float) -> F3 { f == 0 ? F3(Float(x + 1) + d, h, Float(y + 1) - t) : F3(Float(x) + t, h, Float(y + 1) + d) }
            let ang: Float = f == 0 ? .pi / 2 : 0
            switch k {
            case .window: lamps.append((at(0.5, 1.5, 0.5), mix(th.sun, th.accent, 0.35) * 0.9, 4)); features.append(Feature(kind: .shaft, p: at(0.5, 1.75, 0.06), angle: ang, scale: 1, seed: hash(x, y)))
            case .niche: lamps.append((at(0.5, 1.2, 0.35), F3(1, 0.62, 0.28) * 0.9, 3)); emitters.append((at(0.5, 1.25, 0.1), F3(1, 0.6, 0.2)))
            case .rune: lamps.append((at(0.5, 1.2, 0.4), th.accent * 0.7, 2.8))
            case .icicles: if hash(x, y, 62) > 0.5 { features.append(Feature(kind: .spray, p: at(0.5, 1.3, 0.2), seed: hash(x, y))) }
            case .comb: lamps.append((at(0.5, 1.1, 0.35), th.accent * 0.75, 3))
            case .shelf: if hash(x, y, 63) > 0.55 { features.append(Feature(kind: .book, p: at(0.5, 1.75, 0.5), angle: ang, scale: 0.55, seed: hash(x, y) * 40)) }
            case .dial: features.append(Feature(kind: .dial, p: at(0.5, 1.35, 0.1), angle: ang, scale: 0.36, seed: hash(x, y) * 9)); lamps.append((at(0.5, 1.35, 0.6), F3(1, 0.82, 0.5) * 0.6, 2.8))
            case .ribs: lamps.append((at(0.5, 1.0, 0.4), th.accent * 0.55, 2.8))
            case .falls: features.append(Feature(kind: g.zone == "forja" ? .embers : .spray, p: at(0.5, 0.05, 0.3), seed: hash(x, y))); if g.zone == "forja" { lamps.append((at(0.5, 0.8, 0.5), F3(1, 0.42, 0.1) * 1.3, 4)) }
            case .gear: features.append(Feature(kind: .gear, p: at(0.35, 1.35, 0.1), angle: ang, scale: 1, seed: hash(x, y))); features.append(Feature(kind: .gear, p: at(0.98, 0.86, 0.1), angle: ang, scale: 0.62, seed: -1 - hash(x, y)))
            default: break
            }
        } } }
        let b = Self.border
        for y in -b..<(g.height + b) { for x in -b..<(g.width + b) where g[x, y] == .void {
            let d = far[(y + b) * W + x + b], n = hash(x, y, 91), c = F3(Float(x) + 0.5, 0, Float(y) + 0.5)
            if (x + b) % 5 == 2, (y + b) % 5 == 2, d < 8 { features.append(Feature(kind: .fogBank, p: F3(c.x, -1.5 - 1.8 * n, c.z), scale: 3.2 + 1.6 * n, seed: n * 20)) }
            guard n > 0.9, d >= 1 else { continue }
            let h = cliff(x, y)
            switch g.zone {
            case "galerii", "tabara": if n > (g.zone == "tabara" ? 0.965 : 0.93), !hides(x, y, h + 4) { features.append(Feature(kind: .mushroom, p: F3(c.x, h, c.z), angle: n * 60, scale: 0.9 + 0.9 * hash(x, y, 5), seed: n)) }
            case "gradina": if n > 0.92, !hides(x, y, h + 4) || h < -2.5 { features.append(Feature(kind: .tree, p: F3(c.x, h - 0.1, c.z), angle: n * 60, scale: 0.9 + 0.7 * hash(x, y, 5), seed: n)) }
            case "bolta": if d < 7 { features.append(Feature(kind: n > 0.95 ? .shard : .rune, p: F3(c.x, -0.2 - 2.2 * hash(x, y, 6) + (hides(x, y, 2) ? -0.6 : 1.6), c.z), angle: n * 90, scale: 0.7 + 0.9 * hash(x, y, 8), seed: n * 50)) }
            case "ocna": if !hides(x, y, h + 3) || h < -2.5 { features.append(Feature(kind: .crystal, p: F3(c.x, h - 0.2, c.z), angle: n * 70, scale: 1.1 + 1.3 * hash(x, y, 5), seed: n)) }
            case "forja": if n > 0.95, !hides(x, y, h + 3) { features.append(Feature(kind: .gear, p: F3(c.x, h + 1.4, c.z), angle: n > 0.975 ? 0 : .pi / 2, scale: 2 + n, seed: n)) }
            case "ghetar": if !hides(x, y, h + 3.5) || h < -2.5 { features.append(Feature(kind: .ice, p: F3(c.x, h - 0.3, c.z), angle: n * 70, scale: 1.1 + 1.4 * hash(x, y, 5), seed: n)) }
            case "stup": if !hides(x, y, h + 3) || h < -2.5 { features.append(Feature(kind: .comb, p: F3(c.x, h - 0.2, c.z), angle: n > 0.95 ? 0 : .pi / 2, scale: 1.1 + 1.1 * hash(x, y, 5), seed: n)) }
            case "arhiva": if d < 7 { features.append(Feature(kind: .book, p: F3(c.x, -0.4 - 2 * hash(x, y, 6) + (hides(x, y, 2) ? -1.2 : 1.6), c.z), angle: n * 90, scale: 0.55 + 0.5 * hash(x, y, 8), seed: n * 50)) }
            case "orologiu": if n > 0.93, !hides(x, y, h + 3) || h < -2.5 { features.append(Feature(kind: n > 0.965 ? .dial : .gear, p: F3(c.x, h + 1.5, c.z), angle: hash(x, y, 6) > 0.5 ? 0 : .pi / 2, scale: n > 0.965 ? 0.9 + n : 1.8 + n, seed: n * 7)) }
            case "inima": if n > 0.92, !hides(x, y, h + 3.6) || h < -2.5 { features.append(Feature(kind: .rib, p: F3(c.x, h - 0.2, c.z), angle: hash(x, y, 6) > 0.5 ? 0 : .pi / 2, scale: 0.9 + 0.5 * hash(x, y, 5), seed: n)) }
            default: break
            }
        } }
        // elementul unic apare și pe zidurile din spate, nu doar în prăpastie
        for y in 0..<g.height { for x in 0..<g.width where g[x, y] == .wall && height(x, y) > 1 && g[x + 1, y] == .wall && g[x, y + 1] == .wall {
            let n = hash(x, y, 93), top = F3(Float(x) + 0.5, height(x, y), Float(y) + 0.5)
            if n > 0.86 { switch g.zone {
            case "galerii": features.append(Feature(kind: .mushroom, p: top, angle: n * 50, scale: 0.55 + 0.5 * hash(x, y, 5), seed: n))
            case "ocna": features.append(Feature(kind: .crystal, p: top - F3(0, 0.1, 0), angle: n * 50, scale: 0.7 + 0.5 * hash(x, y, 5), seed: n))
            case "gradina": if n > 0.93 { features.append(Feature(kind: .tree, p: top - F3(0, 0.1, 0), angle: n * 50, scale: 0.5 + 0.25 * hash(x, y, 5), seed: n)) }
            case "bolta": features.append(Feature(kind: .shard, p: top + F3(0, 0.9 + n, 0), angle: n * 50, scale: 0.8, seed: n * 40))
            case "ghetar": features.append(Feature(kind: .ice, p: top - F3(0, 0.1, 0), angle: n * 50, scale: 0.55 + 0.4 * hash(x, y, 5), seed: n))
            case "stup": features.append(Feature(kind: .comb, p: top - F3(0, 0.08, 0), angle: n > 0.93 ? 0 : .pi / 2, scale: 0.6 + 0.3 * hash(x, y, 5), seed: n))
            case "arhiva": features.append(Feature(kind: .book, p: top + F3(0, 0.7 + n * 0.5, 0), angle: n * 50, scale: 0.8, seed: n * 40))
            case "orologiu": features.append(Feature(kind: n > 0.93 ? .dial : .gear, p: top + F3(0, 0.8, 0), angle: hash(x, y, 6) > 0.5 ? 0 : .pi / 2, scale: n > 0.93 ? 0.6 : 0.95, seed: n * 8))
            case "inima": features.append(Feature(kind: .rib, p: top - F3(0, 0.1, 0), angle: hash(x, y, 6) > 0.5 ? 0 : .pi / 2, scale: 0.42 + 0.16 * hash(x, y, 5), seed: n))
            default: break
            } }
        } }
        for y in 0..<g.height { for x in 0..<g.width where g[x, y] == .decor || g[x, y] == .pillar {
            let n = hash(x, y, 95), c = F3(Float(x) + 0.5, 0, Float(y) + 0.5)
            if g.zone == "bolta", g[x, y] == .pillar { features.append(Feature(kind: .rune, p: c + F3(0, height(x, y) + 0.55, 0), angle: n * 6, scale: 0.8, seed: n * 30)) }
            if g.zone == "ocna", g[x, y] == .decor, solid(x - 1, y) || solid(x, y - 1), n > 0.4 { features.append(Feature(kind: .crystal, p: c + F3(-0.2, 0, -0.2), angle: n * 6, scale: 0.42 + 0.25 * n, seed: n)) }
        } }
    }

    // MARK: Podeaua
    /// Cât din cărare se vede în colțul (x, y) al grilei.
    private func pathAt(_ x: Int, _ y: Int) -> Float { var k: Float = 0; for (a, b) in [(-1, -1), (0, -1), (-1, 0), (0, 0)] where onTrail(x + a, y + b) { k += 1 }; return min(1, k * 0.38) }
    private func pathTile(_ x: Int, _ y: Int) -> Bool { pathAt(x, y) + pathAt(x + 1, y) + pathAt(x, y + 1) + pathAt(x + 1, y + 1) > 0 }
    private func patchAt(_ x: Int, _ y: Int) -> Float {
        for (a, b) in [(-1, -1), (0, -1), (-1, 0), (0, 0)] where pathTile(x + a, y + b) { return 0 }
        var k = smooth(1 - th.patchiness, 1.15 - th.patchiness * 0.8, Shade.vn(Float(x) * 0.43 + 3, Float(y) * 0.43 + 9))
        for (a, b) in [(-1, -1), (0, -1), (-1, 0), (0, 0)] { let t = g[x + a, y + b]; if t == .wall || t == .pillar { k += 0.16 } else if t == .decor { k += 0.22 } }
        return min(0.95, k)
    }
    /// Cât de acoperit e colțul (x, y) de gheață sau miere: 1 = toate cele patru dale.
    private func coverAt(_ x: Int, _ y: Int, _ v: UInt8) -> Float { var k = 0; for (a, b) in [(-1, -1), (0, -1), (-1, 0), (0, 0)] where g.cover(x + a, y + b) == v { k += 1 }; return [0, 0.42, 0.72, 0.9, 1][k] }
    private func tile(_ x: Int, _ y: Int, _ m: inout Mesh) {
        let t = g[x, y], fx = Float(x), fz = Float(y), n = hash(x, y)
        func lit(_ p: F3, _ nn: F3) -> F3 { light(x, y, p, nn) }
        switch t {
        case .floor, .decor, .plank, .light, .pillar, .gate:
            func corner(_ dx: Int, _ dy: Int) -> Float { let k = (solid(x + dx, y) ? 1 : 0) + (solid(x, y + dy) ? 1 : 0) + (solid(x + dx, y + dy) ? 1 : 0); return [1, 0.66, 0.46, 0.36][k] }
            let p = Mesh.corners(F3(fx, -1, fz), F3(fx + 1, 0, fz + 1), 2), l = p.map { lit($0, F3(0, 1, 0)) }, ao = [corner(-1, 1), corner(1, 1), corner(1, -1), corner(-1, -1)]
            if t == .plank {
                for k in 0..<4 { let a = F3(fx, -0.12, fz + Float(k) / 4 + 0.015), d = F3(fx + 1, 0.01 + 0.02 * hash(x, y, k), fz + Float(k + 1) / 4 - 0.015); m.box(a, d, color: F3(repeating: 0.7 + 0.25 * hash(x, y * 4 + k)), layer: .planks, variant: k, faces: 55, light: lit) }
                m.quad(Mesh.corners(F3(fx, -1, fz), F3(fx + 1, -0.13, fz + 1), 2), normal: 2, color: F3(repeating: 0.1), light: l)
            } else {
                // mijlocul dalei e luminat separat, ca lumina lămpilor să fie rotundă
                let v: UInt8 = mech == .gheata ? 1 : mech == .miere ? 2 : 0, slick = v > 0 && [(0, 0), (1, 0), (0, 1), (1, 1)].contains { coverAt(x + $0.0, y + $0.1, v) > 0 }, wetTile = g.cover(x, y) == 3
                let trailHere = pathTile(x, y) && !slick, second = slick ? (v == 1 ? Layer.iceSheet : .honeyPool).slice(Int(hash(x, y, 4) * 3)) : wetTile ? Layer.algae.slice(x + y) : (trailHere ? th.path : th.patch).slice(th.path == .carpet && trailHere ? (g.zone == "arhiva" ? 0 : 1) : Int(hash(x, y, 4) * 3))
                func w(_ a: Int, _ b: Int) -> Float { slick ? coverAt(x + a, y + b, v) : wetTile ? max(0.38, patchAt(x + a, y + b)) : trailHere ? pathAt(x + a, y + b) : patchAt(x + a, y + b) }
                let col = F3(repeating: 0.8) * (0.9 + 0.16 * Shade.vn(fx * 0.6, fz * 0.6))
                m.quad(p, normal: 2, color: col, layer: th.base, variant: n > 0.86 ? 1 : n > 0.5 ? 2 : 0, ao: ao, light: l, second: second, blend: [w(0, 1), w(1, 1), w(1, 0), w(0, 0)])
                if t == .floor { litter(x, y, &m, trail: trailHere) }
            }
            for (f, dx, dy) in Self.sides { let q = g[x + dx, y + dy]; if q == .liquid || q == .void { side(x, y, f, 0, q == .liquid ? -0.7 : cliff(x + dx, y + dy), F3(repeating: 0.72), th.rock, &m); if q == .void { rim(x, y, f, &m) } } }
            if t == .decor { decor(x, y, &m) }
            if t == .light { lamp(x, y, &m) }
            if t == .pillar { pillar(x, y, &m) }
        case .liquid:
            func shore(_ a: Int, _ b: Int) -> Float { var k: Float = 0; for (c, d) in [(-1, -1), (0, -1), (-1, 0), (0, 0)] { let q = g[x + a + c, y + b + d]; if q != .liquid && q != .void && q != .plank { k = 1 } }; return k }
            // patru sferturi, ca spuma să stea doar lângă mal, chiar și în canale de o dală
            func solid(_ a: Int, _ b: Int) -> Bool { let q = g[x + a, y + b]; return q != .liquid && q != .void && q != .plank }
            func at(_ i: Int, _ j: Int) -> Float { i == 1 && j == 1 ? 0 : i == 1 ? (solid(0, j == 0 ? -1 : 1) ? 1 : 0) : j == 1 ? (solid(i == 0 ? -1 : 1, 0) ? 1 : 0) : shore(i / 2, j / 2) }
            for i in 0..<2 { for j in 0..<2 {
                let a = fx + Float(i) * 0.5, b = fz + Float(j) * 0.5, p = Mesh.corners(F3(a, -1, b), F3(a + 0.5, -0.22, b + 0.5), 2)
                m.quad(p, normal: 2, color: th.liquid * (g.zone == "forja" ? 1 : 0.9), layer: th.liquidLayer, variant: 0, emissive: th.liquidGlow * 0.4, light: p.map { lit($0, F3(0, 1, 0)) }, shore: [at(i, j + 1), at(i + 1, j + 1), at(i + 1, j), at(i, j)])
            } }
            for (f, dx, dy) in Self.sides where g[x + dx, y + dy] == .void { // lichidul se revarsă în gol
                let q = Mesh.corners(F3(fx, cliff(x + dx, y + dy) - 1, fz), F3(fx + 1, -0.22, fz + 1), f)
                m.quad(q, normal: f, color: th.liquid, layer: th.liquidLayer, emissive: 0.4, shore: [1, 1, 0.4, 0.4])
            }
        case .wall, .cracked: wall(x, y, t, n, &m)
        case .void: break
        }
    }
    /// Buza platformei: pietre inegale care ies în gol.
    private func rim(_ x: Int, _ y: Int, _ f: Int, _ m: inout Mesh) {
        for k in 0..<3 where hash(x * 3 + k, y, f) > 0.3 { let a = Float(k) / 3 + 0.03, w = 0.2 + 0.12 * hash(x, y, k + f), d = 0.05 + 0.14 * hash(x, y, k * 3 + f), h = 0.12 + 0.2 * hash(x, y, k + 9); face(x, y, f, a, a + w, -h, 0.0, 0, d, F3(repeating: 0.75 + 0.2 * hash(k, x, y)), th.rock, &m, k) }
    }
    /// Cutie lipită de fața `f` a unui tile: t de-a lungul feței, h înălțimea, d cât iese.
    private func face(_ x: Int, _ y: Int, _ f: Int, _ t0: Float, _ t1: Float, _ h0: Float, _ h1: Float, _ d0: Float, _ d1: Float, _ c: F3, _ layer: Layer = .plain, _ m: inout Mesh, _ variant: Int = 0, e: Float = 0, sway: Float = 0) {
        let X = Float(x), Z = Float(y); var a: F3, b: F3, faces: Int, lx = x, ly = y
        switch f {
        case 0: a = F3(X + 1 + d0, h0, Z + 1 - t1); b = F3(X + 1 + d1, h1, Z + 1 - t0); faces = 0b111101; lx += 1
        case 1: a = F3(X - d1, h0, Z + t0); b = F3(X - d0, h1, Z + t1); faces = 0b111110; lx -= 1
        case 4: a = F3(X + t0, h0, Z + 1 + d0); b = F3(X + t1, h1, Z + 1 + d1); faces = 0b011111; ly += 1
        default: a = F3(X + 1 - t1, h0, Z - d1); b = F3(X + 1 - t0, h1, Z - d0); faces = 0b101111; ly -= 1
        }
        faces &= 0b110111 // dedesubtul nu se vede din cameră
        let out = g[lx, ly] == .void || g[lx, ly] == .wall ? (x, y) : (lx, ly)
        m.box(a, b, color: c, layer: layer, variant: variant, emissive: e, faces: faces, light: { light(out.0, out.1, $0, $1) }, bottomAO: 0.7, sway: sway > 0 ? { p in (h1 - p.y) / max(0.01, h1 - h0) * sway } : nil)
    }

    // MARK: Pereți
    private func wall(_ x: Int, _ y: Int, _ t: Tile, _ n: Float, _ m: inout Mesh) {
        let h = height(x, y), fx = Float(x), fz = Float(y), alt = Shade.vn(fx * 0.4 + 40, fz * 0.4) > 0.56, layer: Layer = t == .cracked ? .cracked : alt ? th.wallsAlt : th.walls
        let base = F3(repeating: 0.8) * (0.86 + 0.22 * n), low = h < 1, top = Mesh.corners(F3(fx, 0, fz), F3(fx + 1, h, fz + 1), 2)
        func lit(_ p: F3, _ nn: F3) -> F3 { light(x, y, p, nn) }
        m.quad(top, normal: 2, color: base, layer: th.rock, variant: Int(n * 3), light: top.map { lit($0, F3(0, 1, 0)) }, second: th.top.slice(Int(n * 7)), blend: (0..<4).map { k in let (a, b) = [(0, 1), (1, 1), (1, 0), (0, 0)][k]; return min(1, 0.35 + Shade.vn(Float(x + a) * 0.5, Float(y + b) * 0.5 + 20) * 0.9) })
        for (f, dx, dy) in Self.sides {
            let q = g[x + dx, y + dy], hn = height(x + dx, y + dy), lowest: Float = q == .void ? cliff(x + dx, y + dy) : q == .liquid ? -0.7 : hn
            guard h > lowest else { continue }
            side(x, y, f, h, lowest, t == .cracked ? base * 1.15 : base, layer, &m, lightFrom: q == .void ? nil : IPoint(x + dx, y + dy))
            if q == .wall && hn > 1 { continue }
            // coronament cu pietre inegale
            if t == .wall, q != .cracked {
                let y0 = h - (low ? 0.12 : 0.2), col = th.trimTint * (0.82 + 0.1 * n)
                if low { if !(q == .wall) { face(x, y, f, 0, 1, y0, h + 0.03, 0, 0.05, col, th.trim, &m, x + y) } }
                else { face(x, y, f, 0, 1, y0, h + 0.04, 0, 0.09, col, th.trim, &m, x + y); for k in 0..<3 where hash(x, y, k + f * 7) > 0.35 { face(x, y, f, Float(k) / 3 + 0.05, Float(k) / 3 + 0.26, y0 - 0.1, y0, 0, 0.06, col * 0.85, th.trim, &m, k) } }
            }
            if !low, q != .void, q != .liquid, t == .wall { face(x, y, f, 0, 1, 0, 0.16 + 0.06 * hash(x, y, f), 0, 0.07, base * 0.9, th.rock, &m, x) }
        }
        if low, t == .wall { capstones(x, y, h, &m) }
        for f in [0, 4] { if let k = facade(x, y, f) { module(k, x, y, f, h, &m) } }
    }
    /// Pietre, mușchi sau zăpadă de sare pe zidurile joase din față.
    private func capstones(_ x: Int, _ y: Int, _ h: Float, _ m: inout Mesh) {
        for k in 0..<2 where hash(x, y, 200 + k) > 0.45 {
            let a = 0.08 + 0.5 * hash(x, y, 210 + k), b = 0.08 + 0.5 * hash(x, y, 220 + k), s = 0.16 + 0.2 * hash(x, y, 230 + k)
            m.box(F3(Float(x) + a, h, Float(y) + b), F3(Float(x) + a + s, h + 0.05 + 0.11 * hash(x, y, 240 + k), Float(y) + b + s), color: F3(repeating: 0.72 + 0.2 * hash(k, x)), layer: th.walls == .shelves || th.walls == .iceBrick ? th.top : th.walls, variant: k, faces: 55, light: { light(x, y, $0, $1) }, bottomAO: 0.6)
        }
        if g.zone == "galerii" || g.zone == "tabara" { for k in 0..<4 where hash(x, y, 250 + k) > 0.4 { tuft(F3(Float(x) + 0.1 + 0.8 * hash(x, y, 260 + k), h, Float(y) + 0.1 + 0.8 * hash(x, y, 270 + k)), x, y, k, &m) } }
    }
    private func module(_ k: Module, _ x: Int, _ y: Int, _ f: Int, _ h: Float, _ m: inout Mesh) {
        let stone = th.trimTint * 0.8, n = hash(x, y, f + 300)
        func b(_ t0: Float, _ t1: Float, _ h0: Float, _ h1: Float, _ d0: Float, _ d1: Float, _ c: F3, _ l: Layer = .plain, e: Float = 0, sway: Float = 0, v: Int = 0) { face(x, y, f, t0, t1, h0, h1, d0, d1, c, l, &m, v, e: e, sway: sway) }
        let bronze = hex(0xC98A42) * 1.1, iron = hex(0x6A6470)
        switch k {
        case .plain: break
        case .pilaster:
            b(0.2, 0.8, 0, 0.34, 0, 0.2, stone, th.trim); b(0.27, 0.73, 0.34, h - 0.42, 0, 0.13, stone * 0.95, th.rock, v: x); b(0.34, 0.66, 0.6, h - 0.7, 0.13, 0.16, stone * 0.8, th.rock, v: y)
            b(0.2, 0.8, h - 0.42, h - 0.3, 0, 0.18, stone, th.trim); b(0.14, 0.86, h - 0.3, h + 0.05, 0, 0.23, stone * 1.05, th.trim)
            b(0.44, 0.56, h * 0.5 - 0.12, h * 0.5 + 0.12, 0.16, 0.19, th.accent * 0.8, .plain, e: 0.75); b(0.38, 0.62, h * 0.5 - 0.05, h * 0.5 + 0.05, 0.16, 0.19, th.accent * 0.8, .plain, e: 0.75)
        case .arch, .niche, .window: // arcadă: stâlpi, boltă în trepte, interior întunecat
            let top: Float = min(h - 0.35, 2.0)
            b(0.02, 0.14, 0.2, top - 0.4, 0, 0.12, stone, th.trim); b(0.86, 0.98, 0.2, top - 0.4, 0, 0.12, stone, th.trim)
            b(0.06, 0.26, top - 0.4, top - 0.2, 0, 0.13, stone, th.trim); b(0.74, 0.94, top - 0.4, top - 0.2, 0, 0.13, stone, th.trim); b(0.18, 0.82, top - 0.2, top, 0, 0.14, stone, th.trim); b(0.42, 0.58, top - 0.26, top + 0.08, 0, 0.18, stone * 1.15, th.trim)
            b(0.14, 0.86, 0.2, top - 0.4, 0, 0.012, F3(repeating: k == .window ? 0.2 : 0.16), th.rock); b(0.26, 0.74, top - 0.4, top - 0.2, 0, 0.012, F3(repeating: 0.16), th.rock)
            if k == .niche { b(0.24, 0.76, 0.72, 0.8, 0, 0.16, stone, th.trim); for (t, q) in [(Float(0.34), Float(0.2)), (0.5, 0.3), (0.64, 0.16)] { b(t - 0.035, t + 0.035, 0.8, 0.8 + q, 0.05, 0.12, hex(0xEADFC4), .plain, e: 0.1); b(t - 0.018, t + 0.018, 0.8 + q, 0.87 + q, 0.07, 0.1, F3(1, 0.62, 0.18), .plain, e: 1) } }
            else if k == .window { let c = mix(th.sun, th.accent, 0.4); b(0.2, 0.8, 0.75, top - 0.4, 0.012, 0.03, c, .plain, e: 0.85); b(0.3, 0.7, top - 0.4, top - 0.24, 0.012, 0.03, c, .plain, e: 0.85); for q: Float in [0.36, 0.6] { b(q, q + 0.045, 0.7, top - 0.2, 0.03, 0.06, iron * 0.5) }; b(0.16, 0.84, 1.08, 1.13, 0.03, 0.06, iron * 0.5); b(0.1, 0.9, 0.64, 0.75, 0, 0.17, stone, th.trim) }
            else { glyph(b, Int(n * 5), 0.5, 0.95, 0.062, 0.012, th.accent * 0.75, 0.55) }
        case .bricks:
            for q in 0..<5 { let t = 0.04 + 0.7 * hash(x, y, q + f * 11), a = 0.35 + (h - 0.8) * hash(x, y, q + f * 13), w = 0.16 + 0.12 * hash(q, x, y); b(t, t + w, a, a + 0.12, 0, 0.035 + 0.06 * hash(x, q, y), stone * (0.85 + 0.3 * hash(q, y, x)), th.rock, v: q) }
            rubble(x, y, f, &m)
        case .rune:
            b(0.18, 0.82, 0.62, 1.72, 0, 0.05, stone * 0.9, th.trim); b(0.24, 0.76, 0.68, 1.66, 0.05, 0.062, F3(repeating: 0.3), th.rock); glyph(b, Int(n * 5), 0.5, 1.17, 0.085, 0.062, th.accent, 0.95)
        case .banner:
            b(0.12, 0.88, h - 0.5, h - 0.44, 0.03, 0.1, bronze, .bronze); for q: Float in [0.1, 0.86] { b(q, q + 0.05, h - 0.54, h - 0.4, 0.02, 0.12, bronze * 1.2, .bronze) }
            let c = hex(th.cloth), tr = hex(th.clothTrim), bot: Float = max(0.55, h - 1.75)
            b(0.2, 0.8, bot + 0.2, h - 0.5, 0.05, 0.075, c, .cloth, sway: 0.35); b(0.2, 0.25, bot + 0.2, h - 0.5, 0.05, 0.085, tr, .cloth, sway: 0.35); b(0.75, 0.8, bot + 0.2, h - 0.5, 0.05, 0.085, tr, .cloth, sway: 0.35)
            for (q, l) in [(Float(0.2), Float(0.2)), (0.32, 0.1), (0.44, 0), (0.56, 0.1), (0.68, 0.2)] { b(q, q + 0.12, bot + l, bot + 0.2, 0.05, 0.075, c * 0.9, .cloth, sway: 0.4) }
            glyph(b, 4, 0.5, (bot + h - 0.3) / 2, 0.05, 0.08, tr, 0.25)
        case .chains:
            for (t, len) in [(Float(0.25), 0.6 + 0.5 * n), (0.62, 1.1 - 0.4 * n)] { var a = h - 0.3; var q = 0; while a > h - 0.3 - len { let wide = q % 2 == 0; b(t - (wide ? 0.045 : 0.018), t + (wide ? 0.045 : 0.018), a - 0.1, a, 0.04, wide ? 0.07 : 0.12, iron, .metal, sway: 0.1); a -= 0.085; q += 1 }; b(t - 0.07, t + 0.07, a - 0.12, a + 0.02, 0.03, 0.13, iron * 0.8, .metal) }
        case .vines:
            for q in 0..<6 { let t = 0.06 + Float(q) * 0.155, l = 0.35 + 1.25 * hash(x, y, q + 30), c = hex(hash(x, q, y) > 0.5 ? 0x4F8240 : 0x6FA050); b(t, t + 0.05, h - l, h, 0.0, 0.04, c * 0.8, .plain, sway: 0.25); var a = h - 0.08; var s = 0; while a > h - l { let o: Float = s % 2 == 0 ? -0.06 : 0.04; b(t + o, t + o + 0.08, a - 0.09, a, 0.02, 0.085, c * (0.8 + 0.4 * hash(s, q, x)), .plain, sway: 0.4); a -= 0.15; s += 1 } }
        case .pipe:
            let c = g.zone == "forja" || g.zone == "orologiu" ? iron : hex(0x6FA08C)
            b(0, 1, h - 0.85, h - 0.65, 0.03, 0.22, c, .metal); b(0.3, 0.42, h - 0.9, h - 0.6, 0, 0.26, bronze, .bronze); b(0.62, 0.8, 0.1, h - 0.65, 0.04, 0.2, c, .metal, v: 1); b(0.59, 0.83, 0.9, 1.02, 0.02, 0.23, bronze, .bronze); b(0.64, 0.78, 1.2, 1.32, 0.2, 0.25, g.zone == "forja" ? F3(1, 0.4, 0.1) : th.accent, .plain, e: 0.9)
        case .beam:
            let w = F3(repeating: 0.8); b(0.04, 0.2, 0, h - 0.1, 0, 0.16, w, .planks); b(0.8, 0.96, 0, h - 0.1, 0, 0.16, w, .planks, v: 1); b(0, 1, h - 0.5, h - 0.3, 0, 0.2, w * 1.1, .planks, v: 2); for q in 0..<4 { b(0.2 + Float(q) * 0.06, 0.27 + Float(q) * 0.06, h - 0.86 + Float(q) * 0.09, h - 0.74 + Float(q) * 0.09, 0.02, 0.12, w * 0.8, .planks) }
        case .falls:
            let lava = g.zone == "forja", c = lava ? iron : stone, liq = lava ? th.liquid : g.zone == "cisterne" ? hex(0x2FB4E8) : g.zone == "stup" ? hex(0xFFB22C) : th.liquid * 1.6, low: Float = (f == 0 ? g[x + 1, y] : g[x, y + 1]) == .liquid ? -0.3 : 0.02
            b(0.2, 0.8, h - 0.62, h - 0.28, 0, 0.26, c, lava ? .iron : th.trim); b(0.28, 0.72, h - 0.55, h - 0.36, 0.26, 0.3, F3(repeating: 0.05)); b(0.16, 0.26, h - 0.7, h - 0.2, 0, 0.32, c * 1.1, lava ? .iron : th.trim); b(0.74, 0.84, h - 0.7, h - 0.2, 0, 0.32, c * 1.1, lava ? .iron : th.trim)
            liquidSheet(x, y, f, 0.29, 0.71, low, h - 0.4, 0.31, liq, lava ? .lava : .liquid, &m)
            if low > 0 { let r: Float = 0.42; b(0.1, 0.9, 0, 0.13, 0.12, r, c, lava ? .iron : th.trim); b(0.18, 0.82, 0.13, 0.135, 0.12, r - 0.07, liq, .plain, e: lava ? 1 : 0.35) }
        case .icicles: // țurțuri în trepte, cu un sloi gros la bază
            b(0, 1, h - 0.24, h + 0.05, 0, 0.2, F3(repeating: 0.85), .snow, v: x); for q in 0..<7 { let t = 0.02 + Float(q) * 0.138, l = 0.35 + 1.1 * hash(x, y, q + 30), c = mix(hex(0x7CC0E8), hex(0xD8F4FF), hash(q, x, y)); b(t, t + 0.11, h - 0.24 - l * 0.4, h - 0.24, 0, 0.15, c, .crystal); b(t + 0.02, t + 0.09, h - 0.24 - l * 0.75, h - 0.24 - l * 0.4, 0.02, 0.12, c * 0.95, .crystal); b(t + 0.04, t + 0.07, h - 0.24 - l, h - 0.24 - l * 0.75, 0.04, 0.09, c * 1.1, .crystal, e: 0.12) }
            b(0.1, 0.62, 0, 0.16, 0, 0.3, F3(repeating: 0.85), .snow, v: y); b(0.3, 0.92, 0, 0.09, 0, 0.42, F3(repeating: 0.85), .snow)
        case .comb: // celule adânci, unele pline cu miere care arde ca o lampă
            for (r, c, a) in [(0, 0, 0), (0, 1, 1), (0, 2, 2), (1, 0, 3), (1, 1, 4), (2, 0, 5), (2, 1, 6), (2, 2, 7), (3, 0, 8), (3, 1, 9)] {
                let t = 0.16 + Float(c) * 0.27 + (r % 2 == 1 ? 0.135 : 0), a0 = 0.34 + Float(r) * 0.33; guard a0 + 0.3 < h - 0.2 else { continue }
                let full = hash(x * 3 + a, y, 65) > 0.45, w = hex(0xD8963A)
                b(t - 0.125, t + 0.125, a0, a0 + 0.045, 0, 0.12, w, .wax); b(t - 0.125, t + 0.125, a0 + 0.27, a0 + 0.315, 0, 0.12, w, .wax); b(t - 0.135, t - 0.095, a0 + 0.045, a0 + 0.27, 0, 0.12, w * 0.9, .wax); b(t + 0.095, t + 0.135, a0 + 0.045, a0 + 0.27, 0, 0.12, w * 0.9, .wax)
                b(t - 0.095, t + 0.095, a0 + 0.045, a0 + 0.27, 0, full ? 0.075 : 0.01, full ? mix(hex(0xF08A10), hex(0xFFC63A), hash(a, x)) : hex(0x3A200C), .plain, e: full ? 0.75 : 0); if full, a % 3 == 0 { b(t - 0.03, t + 0.03, a0 - 0.2, a0 + 0.06, 0.09, 0.13, hex(0xF8A820), .plain, e: 0.6) }
            }
        case .shelf: // polițe cu cărți scoase pe jumătate și suluri
            let wood = hex(0x7E5432); b(0, 0.05, 0.1, h - 0.15, 0, 0.17, wood, .bark); b(0.95, 1, 0.1, h - 0.15, 0, 0.17, wood, .bark); let cs: [UInt32] = [0xA0403A, 0x2F7A82, 0xD09A40, 0x5A4696, 0x55844E, 0xE0CCA0]
            for r in 0..<4 { let a0 = 0.16 + Float(r) * 0.52; guard a0 + 0.5 < h else { break }; b(0, 1, a0, a0 + 0.05, 0, 0.19, wood * 1.15, .bark); var t: Float = 0.07; var q = 0
                while t < 0.9 { let w = 0.05 + 0.05 * hash(x + q, r, y), hh = 0.24 + 0.16 * hash(q, x, r + y), out = hash(q + r * 9, x, y); if out > 0.25 { let c = hex(cs[Int(hash(q, r + x, y) * 6) % 6]); b(t, min(0.94, t + w), a0 + 0.05, a0 + 0.05 + hh, 0, 0.07 + 0.09 * out, c, .leather); if w > 0.07 { b(t, min(0.94, t + w), a0 + 0.12, a0 + 0.145, 0, 0.085 + 0.09 * out, bronze, .bronze) } }; t += w + 0.012; q += 1 } }
            b(0, 1, h - 0.2, h + 0.05, 0, 0.22, wood * 1.2, .bark)
        case .dial: b(0.06, 0.94, 0.5, h - 0.3, 0, 0.05, bronze * 0.7, .bronze); b(0.02, 0.14, 0.3, h - 0.2, 0, 0.12, bronze, .bronze); b(0.86, 0.98, 0.3, h - 0.2, 0, 0.12, bronze, .bronze); b(0.3, 0.7, 0.16, 0.5, 0, 0.12, hex(0x6A4030), .bark); b(0.47, 0.53, 0.2, 0.66, 0.12, 0.15, bronze * 1.2, .bronze); b(0.42, 0.58, 0.16, 0.3, 0.12, 0.17, bronze * 1.3, .bronze)
        case .ribs: // coaste care ies din zid, cu o venă vie între ele
            let bone = hex(0xCFC6BE)
            for (q, t) in [Float(0.08), 0.34, 0.6, 0.86].enumerated() { let o = hash(x, q, y) * 0.12; b(t - 0.05, t + 0.05, 0.1, 0.5, 0, 0.13, bone * 0.8, .bone, v: q); b(t - 0.05, t + 0.05, 0.5, h - 0.75 - o, 0, 0.2, bone, .bone, v: q); b(t - 0.05, t + 0.05, h - 0.75 - o, h - 0.4 - o, 0.05, 0.3, bone, .bone, v: q); b(t - 0.04, t + 0.04, h - 0.4 - o, h - 0.18 - o, 0.16, 0.42, bone * 1.05, .bone, v: q) }
            for q in 0..<9 { let a = 0.4 + Float(q) * 0.14, t = 0.21 + 0.5 * hash(x + q / 3, y, 66) + 0.05 * sin(Float(q) * 1.7); b(t, t + 0.045, a, a + 0.15, 0.0, 0.03, th.accent * 0.8, .plain, e: 0.75) }
        case .gear: b(0.1, 0.9, 0.5, h - 0.4, 0, 0.05, iron * 0.7, .iron); b(0.28, 0.42, 1.28, 1.42, 0, 0.24, bronze, .bronze); b(0.02, 0.1, 0.4, h - 0.3, 0, 0.1, iron, .iron)
        }
    }
    private func liquidSheet(_ x: Int, _ y: Int, _ f: Int, _ t0: Float, _ t1: Float, _ h0: Float, _ h1: Float, _ d: Float, _ c: F3, _ layer: Layer, _ m: inout Mesh) {
        let X = Float(x), Z = Float(y), p: [F3] = f == 0 ? [F3(X + 1 + d, h0, Z + 1 - t0), F3(X + 1 + d, h0, Z + 1 - t1), F3(X + 1 + d, h1, Z + 1 - t1), F3(X + 1 + d, h1, Z + 1 - t0)] : [F3(X + t0, h0, Z + 1 + d), F3(X + t1, h0, Z + 1 + d), F3(X + t1, h1, Z + 1 + d), F3(X + t0, h1, Z + 1 + d)]
        let l = p.map { light(f == 0 ? x + 1 : x, f == 0 ? y : y + 1, $0, faceNormals[f]) + F3(repeating: 0.3) }
        m.quad(p, normal: f, color: c, layer: layer, emissive: 0.5, light: l, shore: [1, 1, 0.2, 0.2])
        // lateralele jetului
        for t in [t0, t1] where f == 0 ? t == t0 : t == t1 { // doar partea spre cameră
            let q: [F3] = f == 0 ? [F3(X + 1, h0, Z + 1 - t), F3(X + 1 + d, h0, Z + 1 - t), F3(X + 1 + d, h1, Z + 1 - t), F3(X + 1, h1, Z + 1 - t)] : [F3(X + t, h0, Z + 1 + d), F3(X + t, h0, Z + 1), F3(X + t, h1, Z + 1), F3(X + t, h1, Z + 1 + d)]
            m.quad(q, normal: f == 0 ? 4 : 0, color: c * 0.7, layer: layer, emissive: 0.4, light: l, shore: [1, 1, 0.2, 0.2])
        }
    }
    /// Simboluri originale, 5×7, încastrate în piatră.
    private static let glyphs = ["..#.. .###. #.#.# ..#.. #.#.# .###. ..#..", "#...# .#.#. ..#.. .###. ..#.. .#.#. #...#", "..#.. ..#.. #####  .#.#. .#.#. ##.## ..#..", ".###. #...# #.#.# ..#.. #.#.# #...# .###.", "..#.. ..##. .#.#. .#..# #..## ##.#. .###."].map { $0.split(separator: " ").map(Array.init) }
    private func glyph(_ b: (Float, Float, Float, Float, Float, Float, F3, Layer, Float, Float, Int) -> Void, _ i: Int, _ t: Float, _ h: Float, _ s: Float, _ d: Float, _ c: F3, _ e: Float) {
        for (r, row) in Self.glyphs[min(4, max(0, i))].enumerated() { var k = 0; while k < row.count { if row[k] == "#" { var j = k; while j + 1 < row.count, row[j + 1] == "#" { j += 1 }; let a = t + (Float(k) - 2.5) * s, y = h + (3 - Float(r)) * s; b(a, a + Float(j - k + 1) * s, y, y + s, d, d + 0.012, c, .plain, e, 0, 0); k = j + 1 } else { k += 1 } } }
    }
    private func rubble(_ x: Int, _ y: Int, _ f: Int, _ m: inout Mesh) { for k in 0..<4 where hash(x, y, k + 400) > 0.4 { let t = 0.05 + 0.75 * hash(x, y, k + 410), s = 0.07 + 0.12 * hash(x, y, k + 420); face(x, y, f, t, t + s * 1.3, 0, s, 0.05, 0.08 + s, F3(repeating: 0.7 + 0.2 * hash(k, x)), th.rock, &m, k) } }

    /// Fața unui perete, împărțită pe unități de înălțime; se închide spre adânc.
    private func side(_ x: Int, _ y: Int, _ f: Int, _ h: Float, _ lo: Float, _ col: F3, _ layer: Layer, _ m: inout Mesh, lightFrom: IPoint? = nil) {
        var top = h, k = 0
        while top > lo + 0.001 {
            let b = max(lo, top == h && h != h.rounded(.down) && h > 0 ? h.rounded(.down) : top - 1)
            let p = Mesh.corners(F3(Float(x), b, Float(y)), F3(Float(x + 1), top, Float(y + 1)), f), nn = faceNormals[f]
            func shade(_ yy: Float) -> Float { yy >= 0 ? (yy < 0.05 ? 0.45 : yy < 1.01 ? 0.92 : 1) : max(0.25, 0.85 + yy * 0.1) }
            let l = lightFrom ?? IPoint(x, y)
            m.quad(p, normal: f, color: col, layer: layer, variant: Int(hash(x + k * 3, y, f) * 3), ao: p.map { shade($0.y) }, uv: [(0, 0), (1, 0), (1, top - b), (0, top - b)], light: p.map { light(l.x, l.y, $0, nn) })
            top = b; k += 1
        }
    }
    private func pillar(_ x: Int, _ y: Int, _ m: inout Mesh) {
        let c = F3(Float(x) + 0.5, 0, Float(y) + 0.5), h = height(x, y), n = hash(x, y, 71), broken = n > 0.72 && g.zone != "tabara", col = th.trimTint * 0.8
        let l: (F3, F3) -> F3 = { light(x, y, $0, $1) }
        func b(_ r: Float, _ r2: Float, _ y0: Float, _ y1: Float, _ k: F3, _ layer: Layer, _ v: Int = 0, e: Float = 0) { m.box(c + F3(-r, y0, -r2), c + F3(r, y1, r2), color: k, layer: layer, variant: v, emissive: e, faces: 55, light: l, bottomAO: y0 == 0 ? 0.5 : 0.8) }
        b(0.46, 0.46, 0, 0.14, col, th.trim); b(0.4, 0.4, 0.14, 0.26, col * 1.05, th.trim, 1)
        let top = broken ? h * 0.62 : h - 0.3
        b(0.33, 0.24, 0.26, top, col, th.rock, x); b(0.24, 0.33, 0.26, top, col * 0.95, th.rock, y); b(0.29, 0.29, 0.26, top, col, th.rock, 2)
        b(0.35, 0.35, h * 0.36, h * 0.36 + 0.09, th.zoneMetal, .bronze)
        if broken { b(0.2, 0.26, top, top + 0.16, col, th.rock); b(0.12, 0.1, top + 0.16, top + 0.3, col, th.rock); for k in 0..<4 { let a = Float(k) * 1.7 + n * 9, s = 0.07 + 0.06 * hash(x, k, y); let p = c + F3(cos(a) * 0.52, 0, sin(a) * 0.52); m.box(p - F3(s, 0, s), p + F3(s, s * 1.4, s), color: col, layer: th.rock, variant: k, faces: 55, light: l) } }
        else { b(0.38, 0.38, h - 0.3, h - 0.2, col * 1.1, th.trim); b(0.45, 0.45, h - 0.2, h, col * 1.05, th.trim); for (dx, dz) in [(Float(-1), Float(-1)), (1, -1), (1, 1), (-1, 1)] { let p = c + F3(dx * 0.37, 0, dz * 0.37); m.box(p + F3(-0.08, h, -0.08), p + F3(0.08, h + 0.12, 0.08), color: col, layer: th.trim, faces: 55, light: l) }; b(0.24, 0.24, h, h + 0.08, F3(repeating: 0.8), th.top) }
        let r: Float = 0.3; for s: Float in [0, 1] { let o = F3(s == 0 ? r + 0.005 : 0, 0, s == 0 ? 0 : r + 0.005); for (dy, w) in [(Float(-0.1), Float(0.03)), (0, 0.09), (0.1, 0.03)] { let e = s == 0 ? F3(0.03, 0, w) : F3(w, 0, 0.03); m.box(c + o - e + F3(0, h * 0.56 + dy - 0.05, 0), c + o + e + F3(0, h * 0.56 + dy + 0.05, 0), color: th.accent * 0.8, emissive: 0.7, faces: 55, light: l) } }
        if g.zone == "galerii" || g.zone == "tabara", !broken { for k in 0..<5 { let q = hash(x, y, k + 80), len = 0.3 + 0.8 * hash(x, y, k + 85), o = -0.4 + Float(k) * 0.18; m.box(c + F3(k % 2 == 0 ? 0.45 : o, h - len, k % 2 == 0 ? o : 0.45), c + F3(k % 2 == 0 ? 0.49 : o + 0.07, h, k % 2 == 0 ? o + 0.07 : 0.49), color: mix(hex(0x4F8240), hex(0x7DB050), q), faces: 55, light: l, sway: { ($0.y < h - 0.01 ? 0.5 : 0) }) } }
    }
    /// Sursa de lumină a zonei: ciuperci, cristale, felinare sau căldări cu jar.
    private func lamp(_ x: Int, _ y: Int, _ m: inout Mesh) {
        let c = F3(Float(x) + 0.5, 0, Float(y) + 0.5)
        func b(_ o: F3, _ r: F3, _ col: F3, _ e: Float, _ layer: Layer = .plain, sway: Float = 0) { m.box(c + o - F3(r.x, 0, r.z), c + o + F3(r.x, r.y, r.z), color: col, layer: layer, emissive: e, faces: 55, light: { light(x, y, $0, $1) }, sway: sway > 0 ? { _ in sway } : nil) }
        let bronze = hex(0xC98A42), iron = hex(0x5A5460)
        switch g.zone {
        case "galerii":
            for k in 0..<6 { let a = Float(k) * 1.25 + hash(x, y) * 6, r: Float = k == 0 ? 0 : 0.2 + 0.14 * hash(x, k, y), h: Float = k == 0 ? 0.66 : 0.12 + 0.3 * hash(x, y, k), w: Float = k == 0 ? 0.25 : 0.08 + 0.07 * hash(y, k, x); let o = F3(cos(a) * r, 0, sin(a) * r)
                b(o, F3(w * 0.24, h, w * 0.24), hex(0xE8DDB8), 0.12); b(o + F3(0, h - 0.03, 0), F3(w, 0.05, w), mix(th.accent, F3(1, 1, 1), 0.3), 0.9); b(o + F3(0, h + 0.02, 0), F3(w * 0.92, 0.07, w * 0.92), th.accent * 0.8, 0.75); b(o + F3(0, h + 0.09, 0), F3(w * 0.6, 0.06, w * 0.6), th.accent, 0.9); b(o + F3(w * 0.4, h + 0.09, w * 0.5), F3(w * 0.16, 0.03, w * 0.16), F3(1, 1, 0.9), 1) }
        case "ocna", "tabara", "tutorial", "ghetar", "orologiu", "gradina":
            b(.zero, F3(0.17, 0.08, 0.17), iron, 0, .stone); b(F3(0, 0.08, 0), F3(0.05, 1.12, 0.05), F3(repeating: 0.8), 0, .planks); b(F3(0.12, 1.1, 0), F3(0.18, 0.05, 0.035), F3(repeating: 0.75), 0, .planks); b(F3(0.24, 1.02, 0), F3(0.015, 0.08, 0.015), iron, 0, .metal)
            b(F3(0.24, 0.98, 0), F3(0.1, 0.045, 0.1), bronze, 0, .bronze); b(F3(0.24, 0.76, 0), F3(0.07, 0.22, 0.07), th.light, 1); b(F3(0.24, 0.72, 0), F3(0.1, 0.045, 0.1), bronze, 0, .bronze); for (dx, dz) in [(Float(-1), Float(-1)), (1, 1), (1, -1), (-1, 1)] { b(F3(0.24 + dx * 0.075, 0.76, dz * 0.075), F3(0.014, 0.22, 0.014), bronze * 0.7, 0, .bronze) }
        case "stup", "arhiva": // lumânări groase, topite una în alta
            let wax = g.zone == "stup" ? hex(0xF6D48A) : hex(0xEFE4CC), flame = g.zone == "stup" ? F3(1, 0.6, 0.14) : F3(1, 0.74, 0.34)
            b(.zero, F3(0.33, 0.06, 0.33), bronze, 0, .bronze); b(F3(0, 0.06, 0), F3(0.27, 0.05, 0.27), wax * 0.9, 0.05)
            for k in 0..<6 { let a = Float(k) * 1.05 + hash(x, y) * 6, q: Float = k == 0 ? 0 : 0.2, h: Float = k == 0 ? 0.72 : 0.16 + 0.36 * hash(x, k, y), w: Float = k == 0 ? 0.09 : 0.06, o = F3(cos(a) * q, 0.08, sin(a) * q); b(o, F3(w, h, w), wax, 0.16); b(o + F3(w * 0.5, h * 0.45, w * 0.5), F3(w * 0.7, h * 0.4, w * 0.7), wax * 1.05, 0.2); b(o + F3(0, h, 0), F3(0.012, 0.035, 0.012), F3(repeating: 0.02), 0); b(o + F3(0, h + 0.03, 0), F3(w * 0.42, 0.09, w * 0.42), flame, 1); b(o + F3(0, h + 0.11, 0), F3(w * 0.2, 0.06, w * 0.2), mix(flame, F3(1, 1, 0.8), 0.5), 1) }
        case "inima": // căldare de os cu ultimul foc curat
            for k in 0..<5 { let a = Float(k) * 1.2566; b(F3(cos(a) * 0.27, 0, sin(a) * 0.27), F3(0.05, 0.5, 0.05), hex(0xCFC6BE), 0, .bone); b(F3(cos(a) * 0.33, 0.46, sin(a) * 0.33), F3(0.04, 0.2, 0.04), hex(0xE4DCD4), 0, .bone) }
            b(F3(0, 0.22, 0), F3(0.24, 0.18, 0.24), iron, 0, .iron); b(F3(0, 0.38, 0), F3(0.2, 0.1, 0.2), F3(1, 0.62, 0.4), 1); b(F3(0.05, 0.46, 0.03), F3(0.13, 0.18, 0.13), F3(1, 0.86, 0.7), 1); b(F3(-0.02, 0.62, -0.02), F3(0.07, 0.17, 0.07), F3(1, 0.97, 0.92), 1)
        case "forja":
            for (dx, dz) in [(Float(-1), Float(-1)), (1, 1), (1, -1), (-1, 1)] { b(F3(dx * 0.24, 0, dz * 0.24), F3(0.05, 0.4, 0.05), iron, 0, .metal) }
            b(F3(0, 0.26, 0), F3(0.24, 0.1, 0.24), iron * 0.8, 0, .iron); b(F3(0, 0.36, 0), F3(0.33, 0.16, 0.33), iron, 0, .iron); b(F3(0, 0.5, 0), F3(0.36, 0.06, 0.36), bronze, 0, .bronze); for k in 0..<7 { let a = Float(k) * 0.9; b(F3(cos(a) * 0.17, 0.54, sin(a) * 0.17), F3(0.075, 0.06 + 0.1 * hash(k, x), 0.075), k % 3 == 0 ? hex(0x3A2A28) : F3(1, 0.32, 0.05), k % 3 == 0 ? 0.1 : 1) }; b(F3(0, 0.54, 0), F3(0.1, 0.15, 0.1), F3(1, 0.7, 0.25), 1)
        default:
            b(.zero, F3(0.3, 0.07, 0.3), F3(repeating: 0.7), 0, th.trim)
            for k in 0..<7 { let a = Float(k) * 1.0 + hash(x, y) * 6, r: Float = k == 0 ? 0 : 0.14 + 0.13 * hash(k, x, y), h: Float = k == 0 ? 1.0 : 0.25 + 0.45 * hash(x, y, k), w: Float = k == 0 ? 0.12 : 0.06 + 0.03 * hash(k, y); let o = F3(cos(a) * r, 0.05, sin(a) * r); b(o, F3(w, h, w), th.accent * (0.7 + 0.3 * hash(k, x)), 0.5, .crystal); b(o + F3(0, h, 0), F3(w * 0.66, 0.08, w * 0.66), th.accent, 0.8, .crystal); b(o + F3(0, h + 0.08, 0), F3(w * 0.3, 0.07, w * 0.3), mix(th.accent, F3(1, 1, 1), 0.6), 1) }
        }
    }
    private func tuft(_ p: F3, _ x: Int, _ y: Int, _ k: Int, _ m: inout Mesh) {
        let r = hash(x * 5 + k, y, 41), h = 0.09 + 0.16 * r, c = mix(hex(0x466E38), hex(0x7AA850), hash(k, x, y))
        for q in 0..<3 { let o = F3(Float(q) * 0.045 - 0.045, 0, (q == 1 ? 0.04 : 0)), hh = h * (q == 1 ? 1.25 : 0.8); m.box(p + o, p + o + F3(0.032, hh, 0.032), color: c * (0.8 + 0.2 * Float(q)), faces: 55, light: { light(x, y, $0, $1) }, bottomAO: 0.5, sway: { $0.y > p.y + 0.01 ? 0.5 : 0 }) }
        if r > 0.9 { m.box(p + F3(-0.02, h * 1.2, 0.02), p + F3(0.05, h * 1.2 + 0.06, 0.09), color: hex(r > 0.97 ? 0xF7E27A : r > 0.94 ? 0xE88AB0 : 0xF4F0E0), emissive: 0.15, faces: 55, light: { light(x, y, $0, $1) }, sway: { _ in 0.5 }) }
    }
    /// Mărunțișuri pe podeaua liberă: pietricele, rădăcini, frunze. Nimic mai înalt de 8 cm.
    private func litter(_ x: Int, _ y: Int, _ m: inout Mesh, trail: Bool) {
        let l: (F3, F3) -> F3 = { light(x, y, $0, $1) }, green = g.zone == "galerii" || g.zone == "tabara"
        for k in 0..<3 where hash(x, y, 500 + k) > (trail ? 0.72 : 0.62) { let s = 0.025 + 0.045 * hash(x, y, 510 + k), p = F3(Float(x) + 0.08 + 0.8 * hash(x, y, 520 + k), 0, Float(y) + 0.08 + 0.8 * hash(x, y, 530 + k)); m.box(p, p + F3(s * 1.7, s, s * 1.4), color: F3(repeating: 0.65 + 0.3 * hash(k, x, y)), layer: th.rock, variant: k, faces: 55, light: l, bottomAO: 0.5) }
        if g.zone == "ghetar" { for k in 0..<2 where hash(x, y, 541 + k) > 0.7 { let p = F3(Float(x) + 0.1 + 0.6 * hash(x, y, 551 + k), 0, Float(y) + 0.1 + 0.6 * hash(x, y, 561 + k)); m.box(p, p + F3(0.12 + 0.14 * hash(k, x), 0.02 + 0.03 * hash(k, y), 0.1 + 0.12 * hash(x, k, y)), color: F3(repeating: 0.85), layer: .snow, variant: k, faces: 55, light: l) } }
        if g.zone == "arhiva", hash(x, y, 542) > 0.8 { let p = F3(Float(x) + 0.2 + 0.5 * hash(x, y, 552), 0.004, Float(y) + 0.2 + 0.5 * hash(x, y, 562)); m.box(p, p + F3(0.15, 0.006, 0.11), color: hex(0xEADCBC), faces: 55, light: l); m.box(p + F3(0.02, 0.006, 0.03), p + F3(0.11, 0.008, 0.042), color: hex(0x2A3A7A), faces: 4, light: l) }
        if green, !trail { for k in 0..<3 where hash(x, y, 540 + k) > 0.78 { tuft(F3(Float(x) + 0.1 + 0.8 * hash(x, y, 550 + k), 0, Float(y) + 0.1 + 0.8 * hash(x, y, 560 + k)), x, y, k + 5, &m) } }
        // rădăcini care ies din zid și se târăsc pe podea
        if g.zone == "galerii", solid(x - 1, y) || solid(x, y - 1), hash(x, y, 570) > 0.45 {
            var p = solid(x - 1, y) ? F3(Float(x), 0, Float(y) + 0.3 + 0.4 * hash(x, y, 571)) : F3(Float(x) + 0.3 + 0.4 * hash(x, y, 571), 0, Float(y)); let along = solid(x - 1, y)
            for k in 0..<9 { let w = 0.1 - 0.008 * Float(k), step: Float = 0.1, o = (hash(x, y, 580 + k) - 0.5) * 0.14; let e = along ? F3(step + 0.02, w * 0.75, w) : F3(w, w * 0.75, step + 0.02); m.box(p, p + e, color: hex(0x7A5636) * (0.85 + 0.3 * hash(k, x)), layer: .bark, faces: 55, light: l, bottomAO: 0.5); p += along ? F3(step, 0, o) : F3(o, 0, step); if p.x > Float(x) + 0.96 || p.z > Float(y) + 0.96 || p.x < Float(x) || p.z < Float(y) { break } }
        }
        if g.zone == "forja", hash(x, y, 590) > 0.86 { let p = F3(Float(x) + 0.3, 0, Float(y) + 0.3); m.box(p, p + F3(0.05, 0.03, 0.3), color: hex(0xFF6A1E), emissive: 0.8, faces: 55); m.box(p + F3(0.05, 0, 0.1), p + F3(0.2, 0.02, 0.14), color: hex(0xFF6A1E), emissive: 0.7, faces: 55) }
    }
    private func decor(_ x: Int, _ y: Int, _ m: inout Mesh) {
        let l: (F3, F3) -> F3 = { light(x, y, $0, $1) }, n = hash(x, y, 600), iron = hex(0x5A5460), bronze = hex(0xC98A42)
        func at(_ k: Int) -> F3 { F3(Float(x) + 0.12 + 0.72 * hash(x, y, k + 40), 0, Float(y) + 0.12 + 0.72 * hash(x, y, k + 50)) }
        func b(_ p: F3, _ a: F3, _ e: F3, _ c: F3, _ layer: Layer = .plain, em: Float = 0, v: Int = 0, sway: Float = 0) { m.box(p + a, p + e, color: c, layer: layer, variant: v, emissive: em, faces: 55, light: l, bottomAO: a.y == 0 ? 0.55 : 1, sway: sway > 0 ? { $0.y > 0.02 ? sway : 0 } : nil) }
        switch g.zone {
        case "galerii", "tabara":
            for k in 0..<7 { tuft(at(k), x, y, k, &m) }
            if n > 0.45 { let p = at(9); for k in 0..<3 { let q = p + F3(Float(k) * 0.11 - 0.1, 0, Float(k % 2) * 0.1), h = 0.08 + 0.09 * hash(k, x, y); b(q, F3(-0.015, 0, -0.015), F3(0.02, h, 0.02), hex(0xE8DDB8)); b(q, F3(-0.055, h, -0.055), F3(0.06, h + 0.05, 0.06), hex(n > 0.75 ? 0xD8543A : 0x7AE0C0), em: n > 0.75 ? 0.08 : 0.6); b(q, F3(-0.03, h + 0.05, -0.03), F3(0.035, h + 0.08, 0.035), hex(n > 0.75 ? 0xF0E0C0 : 0xC0FFE8), em: n > 0.75 ? 0 : 0.7) } }
            else { let p = at(8); for k in 0..<6 { let a = Float(k) * 1.05, r = F3(cos(a), 0, sin(a)); b(p + r * 0.07, F3(-0.03, 0.03, -0.03), F3(0.03, 0.15, 0.03), hex(0x4E8A44), sway: 0.3); b(p + r * 0.15, F3(-0.035, 0.11, -0.035), F3(0.035, 0.17, 0.035), hex(0x6FAE54), sway: 0.5); b(p + r * 0.22, F3(-0.03, 0.06, -0.03), F3(0.03, 0.12, 0.03), hex(0x82C062), sway: 0.6) } }
        case "cisterne":
            if n > 0.6 { let p = at(1); b(p, F3(-0.17, 0, -0.17), F3(0.17, 0.42, 0.17), F3(repeating: 0.7), .planks); b(p, F3(-0.19, 0.08, -0.19), F3(0.19, 0.13, 0.19), iron, .metal); b(p, F3(-0.19, 0.29, -0.19), F3(0.19, 0.34, 0.19), iron, .metal); b(p, F3(-0.13, 0.42, -0.13), F3(0.13, 0.425, 0.13), hex(0x2FB4E8), em: 0.4) }
            for k in 2..<7 { let p = at(k), r = hash(x, y, k + 60); if r > 0.5 { b(p, .zero, F3(0.1 + 0.1 * r, 0.03 + 0.05 * r, 0.1 + 0.08 * r), F3(repeating: 0.8), .algae, v: k) } else { b(p, .zero, F3(0.035, 0.12 + 0.3 * r, 0.035), hex(0x3FA58C), sway: 0.8); b(p, F3(0.04, 0, 0.03), F3(0.07, 0.08 + 0.2 * r, 0.06), hex(0x5CC8A4), sway: 0.8) } }
        case "ocna":
            for k in 0..<7 { let r = hash(x, y, k + 60), p = at(k); if r > 0.35 { b(p, .zero, F3(0.05 + 0.06 * r, 0.06 + 0.22 * r, 0.05 + 0.05 * r), mix(hex(0xFFE4E4), hex(0xFFB0C4), hash(k, y)), .crystal, em: 0.12) } }
            if n > 0.7 { let p = at(8); b(p, F3(-0.2, 0, -0.14), F3(0.2, 0.2, 0.14), F3(repeating: 0.75), .planks); b(p, F3(-0.16, 0.2, -0.1), F3(0.16, 0.27, 0.1), hex(0xF6E4E0), .salt); b(p, F3(-0.08, 0.27, -0.05), F3(0.1, 0.32, 0.06), hex(0xFFF4F0), .salt) }
        case "forja":
            for k in 0..<5 { let r = hash(x, y, k + 60), p = at(k), hot = r > 0.72; b(p, .zero, F3(0.08 + 0.08 * r, 0.05 + 0.07 * r, 0.08 + 0.05 * r), hot ? F3(1, 0.32, 0.05) : hex(0x4A4048), hot ? .plain : .basalt, em: hot ? 0.9 : 0) }
            if n > 0.55 { let p = at(8); for k in 0..<3 { b(p, F3(-0.16, Float(k) * 0.07, -0.1 + Float(k) * 0.03), F3(0.14 - Float(k) * 0.05, Float(k + 1) * 0.07 - 0.008, 0.02 + Float(k) * 0.02), k == 2 ? hex(0xE8A850) : iron * 1.3, .metal) } } else { let p = at(7); b(p, F3(-0.02, 0, -0.02), F3(0.02, 0.5, 0.02), iron, .metal); b(p, F3(-0.12, 0.42, -0.02), F3(0.12, 0.5, 0.02), bronze, .bronze) }
        case "gradina": // tufe de flori palide, câte un ghiveci răsturnat
            for k in 0..<7 { let r = hash(x, y, k + 60), p = at(k), h = 0.1 + 0.3 * r, c = [hex(0xF4ECFF), hex(0xC8A8F0), hex(0xFFE2A0)][k % 3]; b(p, F3(-0.012, 0, -0.012), F3(0.012, h, 0.012), hex(0x5A8088), .moss, sway: 0.2); b(p, F3(-0.05, h, -0.05), F3(0.05, h + 0.035, 0.05), c, em: 0.35, sway: 0.25); b(p, F3(-0.02, h + 0.035, -0.02), F3(0.02, h + 0.06, 0.02), hex(0xFFD25A), em: 0.9, sway: 0.25) }
            if n > 0.62 { let p = at(8); b(p, F3(-0.13, 0, -0.1), F3(0.13, 0.17, 0.1), hex(0xC08A6A), .stone); b(p, F3(-0.15, 0.17, -0.12), F3(0.15, 0.21, 0.12), hex(0xD8A080), .stone); b(p, F3(-0.1, 0.21, -0.08), F3(0.1, 0.36, 0.08), hex(0x44707A), .hedge) }
        case "ghetar":
            for k in 0..<6 { let r = hash(x, y, k + 60), p = at(k); if r > 0.45 { b(p, .zero, F3(0.05 + 0.05 * r, 0.1 + 0.32 * r, 0.05 + 0.04 * r), mix(hex(0x8CCCF0), hex(0xE0F8FF), hash(k, y)), .crystal, em: 0.1) } else { b(p, .zero, F3(0.16 + 0.1 * r, 0.05 + 0.08 * r, 0.14 + 0.1 * r), F3(repeating: 0.85), .snow, v: k) } }
            if n > 0.66 { let p = at(8); b(p, F3(-0.16, 0, -0.07), F3(0.14, 0.26, 0.07), hex(0x8A98A8), .metal); b(p, F3(-0.11, 0.26, -0.05), F3(0.09, 0.42, 0.05), hex(0x8A98A8), .metal); b(p, F3(-0.03, 0.06, 0.07), F3(0.03, 0.36, 0.085), hex(0xC04858), .cloth); b(p, F3(-0.2, 0, -0.12), F3(0.2, 0.07, 0.14), F3(repeating: 0.85), .snow) } // scutul unui străjer înghețat
        case "stup":
            for k in 0..<5 { let r = hash(x, y, k + 60), p = at(k), h = 0.08 + 0.26 * r; b(p, .zero, F3(0.13, h, 0.12), hex(0xE0A44C), .wax, v: k); b(p, F3(0.03, h, 0.025), F3(0.1, h + 0.012, 0.095), r > 0.4 ? hex(0xFFB62A) : hex(0x4A2C10), em: r > 0.4 ? 0.7 : 0) }
            if n > 0.6 { let p = at(8); b(p, F3(-0.13, 0, -0.13), F3(0.13, 0.24, 0.13), hex(0xC07A3C), .bark); b(p, F3(-0.16, 0.24, -0.16), F3(0.16, 0.3, 0.16), hex(0xD89A54), .bark); b(p, F3(-0.11, 0.3, -0.11), F3(0.11, 0.33, 0.11), hex(0xFFB62A), em: 0.6); b(p, F3(0.1, 0.12, 0.12), F3(0.14, 0.32, 0.17), hex(0xFFB62A), em: 0.55) }
        case "arhiva":
            for k in 0..<3 { let p = at(k); var a: Float = 0; for q in 0..<(1 + Int(hash(x, y, k + 60) * 4)) { let o = 0.03 * (hash(q, k, x) - 0.5), c = hex([0xA0403A, 0x2F7A82, 0xD09A40, 0x5A4696, 0x55844E][(q + k * 2 + x) % 5]); b(p, F3(-0.12 + o, a, -0.09 - o), F3(0.12 + o, a + 0.05, 0.09 - o), c, .leather); b(p, F3(-0.105 + o, a + 0.012, -0.08 - o), F3(0.125 + o, a + 0.038, 0.095 - o), hex(0xF0E4C8)); a += 0.052 } }
            for k in 4..<7 { let p = at(k); b(p, .zero, F3(0.16, 0.006, 0.12), hex(0xF0E4C8) * (0.8 + 0.3 * hash(k, x)), em: 0.05); b(p, F3(0.02, 0.006, 0.03), F3(0.12, 0.009, 0.045), hex(0x2A3A7A)); b(p, F3(0.02, 0.006, 0.065), F3(0.1, 0.009, 0.08), hex(0x2A3A7A)) }
            if n > 0.68 { let p = at(8); b(p, F3(-0.07, 0, -0.07), F3(0.07, 0.13, 0.07), hex(0x2A3A7A), .crystal, em: 0.15); b(p, F3(-0.04, 0.13, -0.04), F3(0.04, 0.17, 0.04), bronze, .bronze); b(p, F3(0, 0.15, 0), F3(0.02, 0.42, 0.02), hex(0xF4ECD8), sway: 0.15); b(p, F3(-0.03, 0.26, 0), F3(0.05, 0.42, 0.012), hex(0xF4ECD8), sway: 0.15) }
        case "orologiu":
            for k in 0..<5 { let r = hash(x, y, k + 60), p = at(k), w = 0.06 + 0.09 * r; b(p, F3(-w, 0, -w * 0.45), F3(w, 0.03 + 0.03 * r, w * 0.45), bronze * (0.8 + 0.4 * r), .bronze); b(p, F3(-w * 0.45, 0, -w), F3(w * 0.45, 0.03 + 0.03 * r, w), bronze * (0.8 + 0.4 * r), .bronze); b(p, F3(-w * 0.72, 0, -w * 0.72), F3(w * 0.72, 0.028 + 0.03 * r, w * 0.72), bronze * (0.75 + 0.4 * r), .bronze); b(p, F3(-0.02, 0.03 + 0.03 * r, -0.02), F3(0.02, 0.06 + 0.03 * r, 0.02), iron, .metal) }
            if n > 0.55 { let p = at(8); for k in 0..<7 { b(p, F3(-0.09 + 0.012 * Float(k % 2), Float(k) * 0.05, -0.09 + 0.012 * Float((k + 1) % 2)), F3(0.09 - 0.012 * Float((k + 1) % 2), Float(k) * 0.05 + 0.022, 0.09 - 0.012 * Float(k % 2)), hex(0xB8BED0), .metal) }; b(p, F3(-0.11, 0.35, -0.11), F3(0.11, 0.39, 0.11), bronze, .bronze) } // arc
        case "inima":
            for k in 0..<5 { let r = hash(x, y, k + 60), p = at(k); if r > 0.5 { b(p, .zero, F3(0.05, 0.12 + 0.3 * r, 0.05), hex(0xCFC6BE), .bone); b(p, F3(0.02, 0.12 + 0.3 * r, 0.01), F3(0.09, 0.17 + 0.3 * r, 0.05), hex(0xE4DCD4), .bone) } else { b(p, .zero, F3(0.1 + 0.12 * r, 0.03 + 0.05 * r, 0.09 + 0.1 * r), hex(0x4A4048), .ash, v: k); b(p, F3(0.02, 0.03 + 0.05 * r, 0.02), F3(0.07, 0.05 + 0.05 * r, 0.06), th.accent * 0.9, em: 0.7) } }
            if n > 0.6 { let p = at(8); b(p, F3(-0.02, 0, -0.02), F3(0.02, 0.56, 0.02), iron, .metal); b(p, F3(-0.1, 0.4, -0.015), F3(0.1, 0.44, 0.015), bronze, .bronze); b(p, F3(-0.13, 0, -0.1), F3(0.13, 0.08, 0.1), F3(repeating: 0.75), .ash) }
        default:
            for k in 0..<4 { let r = hash(x, y, k + 60), p = at(k); if r > 0.5 { b(p, .zero, F3(0.05, 0.08 + 0.2 * r, 0.05), hex(0xE8E0F0), em: 0.1); b(p, F3(0.012, 0.08 + 0.2 * r, 0.012), F3(0.04, 0.14 + 0.2 * r, 0.04), F3(0.85, 0.5, 1), em: 1) } else { b(p, .zero, F3(0.06, 0.1 + 0.3 * r, 0.06), th.accent * 0.7, .crystal, em: 0.35) } }
            if n > 0.5 { let p = at(8); b(p, F3(-0.13, 0, -0.09), F3(0.13, 0.05, 0.09), hex(0x7A2A5A), .leather); b(p, F3(-0.11, 0.05, -0.08), F3(0.12, 0.09, 0.09), hex(0xE8DCC8)); b(p, F3(-0.12, 0.09, -0.1), F3(0.1, 0.13, 0.07), hex(0x2E4A8A), .leather) }
        }
    }
    // MARK: Prăpastia
    private func abyss(_ x: Int, _ y: Int, _ m: inout Mesh) {
        let h = cliff(x, y), n = hash(x, y), fx = Float(x), fz = Float(y), d = far[(y + Self.border) * W + x + Self.border]
        let top = Mesh.corners(F3(fx, h - 1, fz), F3(fx + 1, h, fz + 1), 2)
        m.quad(top, normal: 2, color: F3(repeating: 0.55 + 0.25 * n), layer: th.rock, variant: Int(n * 3), second: th.top.slice(Int(n * 5)), blend: [0.6, 0.3 + n * 0.5, 0.6, 0.3])
        for (f, dx, dy) in Self.sides where f == 0 || f == 4 { let q = g[x + dx, y + dy]; if q == .void { let k = cliff(x + dx, y + dy); if h > k { side(x, y, f, h, k, F3(repeating: 0.6 + 0.2 * n), th.rock, &m) } } }
        guard d > 1, !hides(x, y, h + 3.5) else { return }
        // ruine: coloane rupte și arcade care se pierd în ceață
        let r = hash(x, y, 700), col = F3(repeating: 0.6), c = F3(fx + 0.5, h, fz + 0.5)
        if r > 0.965 { let t = 1.6 + 3 * hash(x, y, 701); m.box(c + F3(-0.45, 0, -0.45), c + F3(0.45, 0.3, 0.45), color: col, layer: th.trim, faces: 55); m.box(c + F3(-0.3, 0.3, -0.3), c + F3(0.3, t, 0.3), color: col, layer: th.rock, faces: 55); m.box(c + F3(-0.3, t, -0.3), c + F3(0.05, t + 0.3, 0.1), color: col, layer: th.rock, faces: 55) }
        else if r > 0.945 { let t: Float = 2.6; for o: Float in [-0.9, 0.9] { m.box(c + F3(o - 0.22, -1, -0.25), c + F3(o + 0.22, t, 0.25), color: col, layer: th.rock, faces: 55) }; m.box(c + F3(-1.2, t, -0.3), c + F3(0.7, t + 0.35, 0.3), color: col, layer: th.trim, faces: 55); m.box(c + F3(-0.65, t - 0.3, -0.22), c + F3(-0.35, t, 0.22), color: col, layer: th.trim, faces: 55) }
        else if r > 0.90 { let t = 0.6 + 2 * hash(x, y, 702); m.box(c + F3(-0.42, 0, -0.42), c + F3(0.42, t, 0.38), color: col, layer: th.rock, variant: 1, faces: 55); m.box(c + F3(-0.22, t, -0.3), c + F3(0.3, t + 0.6, 0.2), color: col, layer: th.rock, variant: 2, faces: 55) }
    }
}
extension Theme {
    var zoneMetal: F3 { hex(0xB88444) }
    /// Piatra dinafara camerelor și a decorului: unde pereții sunt rafturi sau lambriuri, dedesubt e tot stâncă.
    var rock: Layer { switch walls { case .shelves: .tealStone; case .clockWall: .iron; default: walls } }
}
