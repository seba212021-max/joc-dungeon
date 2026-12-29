import SpriteKit
import VatraCore
import VatraVoxel

extension Bitmap {
    /// Imagine cu alfa deja înmulțit, cum o ține placa video.
    var watchTexture: SKTexture {
        guard let p = CGDataProvider(data: Data(premultiplied().data) as CFData), let c = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: p, decode: nil, shouldInterpolate: false, intent: .defaultIntent) else { return SKTexture() }
        let t = SKTexture(cgImage: c); t.filteringMode = .linear; return t
    }
}

/// O foaie de cadre ajunsă pe placa video. Decupajele se fac la prima folosire și se păstrează.
final class ArenaSheet: @unchecked Sendable {
    let info: Sheet.Info, pages: [SKTexture], bytes: Int
    private var body: [Int: SKTexture] = [:], shadow: [Int: SKTexture] = [:]
    init(_ s: Sheet) { info = s.info; pages = s.pages.map(\.watchTexture); bytes = s.pages.reduce(0) { $0 + $1.data.count } }
    func frame(_ key: Int, shadow dark: Bool) -> (Sheet.Frame, SKTexture)? {
        guard let f = dark ? info.shadow[key] : info.body[key] else { return nil }
        if let t = dark ? shadow[key] : body[key] { return (f, t) }
        let W = CGFloat(info.sizes[f.p][0]), H = CGFloat(info.sizes[f.p][1]), t = SKTexture(rect: CGRect(x: CGFloat(f.x) / W, y: 1 - CGFloat(f.y + f.h) / H, width: CGFloat(f.w) / W, height: CGFloat(f.h) / H), in: pages[f.p]); t.filteringMode = .linear
        if dark { shadow[key] = t } else { body[key] = t }
        return (f, t)
    }
}

/// Foile din memorie. Vin din fișierele pregătite la build; eroul depinde de echipament, deci se desenează pe ceas o singură dată și se ține pe disc.
final class ArenaSheets: @unchecked Sendable {
    static let shared = ArenaSheets()
    private var ready: [String: ArenaSheet] = [:], busy = Set<String>()
    private let lock = NSLock()
    static func file(_ n: String) -> Data? { Bundle.main.url(forResource: n, withExtension: "vatra").flatMap { try? Data(contentsOf: $0, options: .mappedIfSafe) } }

    subscript(_ n: String) -> ArenaSheet? { lock.lock(); defer { lock.unlock() }; return ready[n] }
    private func put(_ n: String, _ s: ArenaSheet) { lock.lock(); ready[n] = s; busy.remove(n); lock.unlock() }
    /// Numele sub care stă eroul în memorie: se schimbă cu echipamentul.
    static func hero(_ l: Loadout) -> String { Sheet.hero(name: l) }
    private static let folder: URL = { let u = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("VatraCeas"); try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true); return u }()

    /// Aduce în memorie ce lipsește. Se cheamă din fundal.
    func load(_ names: [String], hero l: Loadout? = nil) {
        lock.lock(); let need = Array(Set(names)).filter { ready[$0] == nil }; lock.unlock()
        DispatchQueue.concurrentPerform(iterations: need.count) { k in
            let n = need[k]
            if let l, n == Self.hero(l) { put(n, ArenaSheet(Self.drawHero(l, n))); return }
            if let s = Self.file(Sheet.file(n)).flatMap({ Sheet(packed: $0) }) { put(n, ArenaSheet(s)); return }
            // fără fișiere pregătite: se desenează pe loc
            let p = n.split(separator: "-"); put(n, ArenaSheet(n == WatchObjects.file ? WatchObjects.sheet() : Sheet.enemy(String(p[0]), phase: p.count > 1 ? Int(p[1]) ?? 0 : 0)))
        }
    }
    private static func drawHero(_ l: Loadout, _ n: String) -> Sheet {
        if let s = file(Sheet.file(n)).flatMap({ Sheet(packed: $0) }) { return s } // eroul de la prima pornire vine gata desenat
        let v = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "0", u = folder.appendingPathComponent("\(n)-\(v).vatra")
        if let s = (try? Data(contentsOf: u, options: .mappedIfSafe)).flatMap({ Sheet(packed: $0) }) { return s }
        let s = Sheet.hero(l)
        // pe disc rămân ultimele trei înfățișări
        let old = ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []).sorted { a, b in func t(_ u: URL) -> Date { (try? u.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast }; return t(a) > t(b) }
        old.dropFirst(2).forEach { try? FileManager.default.removeItem(at: $0) }; try? s.packed(exact: true).write(to: u, options: .atomic)
        return s
    }
    /// Un dușman apărut fără să fi fost pregătit (chemat de altul): se încarcă din fundal, fără să oprească lupta.
    func fetch(_ n: String) {
        lock.lock(); let go = ready[n] == nil && !busy.contains(n); if go { busy.insert(n) }; lock.unlock()
        if go { DispatchQueue.global(qos: .userInitiated).async { self.load([n]) } }
    }
    /// Memoria e limitată: rămân doar foile luptei curente.
    func keep(only names: [String]) { let s = Set(names); lock.lock(); ready = ready.filter { s.contains($0.key) }; lock.unlock() }
    var bytes: Int { lock.lock(); defer { lock.unlock() }; return ready.values.reduce(0) { $0 + $1.bytes } }
}

/// Tot ce are nevoie o arenă ca să fie desenată. Se face în fundal, în ecranul de încărcare.
final class ArenaArt: @unchecked Sendable {
    /// Puncte pe unitate de lume: un pixel de imagine cade pe un pixel de ecran.
    static let points = CGFloat(Stage.scale) / 2
    let info: Stage.Info, scene: SKTexture, relief: SKTexture, pieces: [SKTexture], tide: SKTexture?, hero: String, bytes: Int
    init(_ m: MissionConfig, _ l: Loadout, mode: SimMode = .arena, boss: String? = nil) {
        let s = GameSim(mode: mode, mission: m, loadout: l, tuning: .watch()), d = GameData.shared
        var foes = mode == .lesson ? Array(Set(d.lesson.waves.joined())) : Array(m.enemies().keys) + d.outings.simple
        foes += foes.compactMap { d.enemy($0)?.summon }; if let b = d.boss(boss ?? (m.isBossFloor ? d.zone(m.zone).boss : "")) { foes += b.phases.indices.map { Sheet.boss(b.id, $0) } }
        hero = ArenaSheets.hero(l); let names = foes + [WatchObjects.file, hero]
        ArenaSheets.shared.keep(only: names)
        nonisolated(unsafe) var st: Stage?
        DispatchQueue.concurrentPerform(iterations: 2) { k in
            if k == 1 { ArenaSheets.shared.load(names, hero: l) } else { st = ArenaSheets.file(Stage.file(m.zone, mode == .lesson ? nil : m.arena)).flatMap { Stage(packed: $0) } ?? Stage.bake(s, supersample: 1) }
        }
        let g = st!; info = g.info; scene = g.color.watchTexture; relief = g.relief.watchTexture
        pieces = g.info.pieces.map { p in var b = Bitmap(p.w, p.h); for y in 0..<p.h { let a = ((p.y + y) * g.cutouts.width + p.x) * 4; b.data.replaceSubrange((y * p.w * 4)..<((y + 1) * p.w * 4), with: g.cutouts.data[a..<(a + p.w * 4)]) }; return b.watchTexture }
        tide = s.mechanic.kind == .maree && mode == .arena ? WatchLight.tide(s.dungeon, g.info).watchTexture : nil
        bytes = g.color.data.count + g.relief.data.count + g.cutouts.data.count
    }
    /// Eroul se pregătește din meniu, imediat ce se schimbă echipamentul.
    static func warm(_ l: Loadout) { DispatchQueue.global(qos: .utility).async { ArenaSheets.shared.load([ArenaSheets.hero(l), WatchObjects.file], hero: l) } }
}

/// Shaderele arenei, făcute o singură dată și împărțite de toate nodurile.
final class ArenaShaders {
    static let noise = WatchLight.noise.watchTexture
    let clock = SKUniform(name: "u_clock", float: 0), relief: SKUniform, scene: SKUniform, size: SKUniform, center: SKUniform, ambient: SKUniform, glint: SKUniform, mist: SKUniform
    let spots = (0..<WatchLight.lamps).map { SKUniform(name: "u_l\($0)", vectorFloat4: F4(0, 0, 1, 0.01)) }, colors = (0..<WatchLight.lamps).map { SKUniform(name: "u_c\($0)", vectorFloat3: .zero) }
    private let noise = SKUniform(name: "u_noise", texture: ArenaShaders.noise), lava: Bool
    init(_ a: ArenaArt, _ m: WatchLight.Mood) {
        lava = m.lava; relief = SKUniform(name: "u_relief", texture: a.relief); scene = SKUniform(name: "u_scene", texture: a.scene)
        size = SKUniform(name: "u_size", vectorFloat2: SIMD2(Float(a.info.width), Float(a.info.height)) / Stage.scale); center = SKUniform(name: "u_center", vectorFloat2: SIMD2(Float(a.info.x), Float(a.info.y)))
        ambient = SKUniform(name: "u_ambient", vectorFloat3: m.ambient); glint = SKUniform(name: "u_glint", vectorFloat3: m.glint); mist = SKUniform(name: "u_mist", vectorFloat4: F4(m.mist.x, m.mist.y, m.mist.z, m.amount))
    }
    private static func make(_ s: String, _ u: [SKUniform], _ a: [(String, SKAttributeType)]) -> SKShader { let k = SKShader(source: s, uniforms: u); k.attributes = a.map { SKAttribute(name: $0.0, type: $0.1) }; return k }
    private var grounds: [Int: SKShader] = [:]
    func ground(_ tier: Int) -> SKShader {
        if let s = grounds[tier] { return s }
        let n = [WatchLight.lamps, 3, 2][min(2, tier)], s = Self.make(WatchLight.groundSource(lamps: n, mist: tier < 2, lava: lava), [noise, relief, scene, size, center, clock, ambient, glint, mist] + spots.prefix(n) + colors.prefix(n), [("a_map", .vectorFloat4)]); grounds[tier] = s; return s
    }
    lazy var body = Self.make(WatchLight.bodySource, [noise, SKUniform(name: "u_page", vectorFloat2: SIMD2(Float(Sheet.side), Float(Sheet.side)))], [("a_light", .vectorFloat4), ("a_tint", .vectorFloat4), ("a_fade", .vectorFloat2)])
    lazy var flood = Self.make(WatchLight.floodSource, [noise, size, center, clock], [("a_tint", .vectorFloat4), ("a_fade", .vectorFloat2)])
    func fx(_ f: WFX, _ glows: Bool) -> SKShader { Self.make(f.source(glows: glows), [clock], [("a_c", .vectorFloat4), ("a_k", .vectorFloat4), ("a_s", .vectorFloat4)]) }
}
