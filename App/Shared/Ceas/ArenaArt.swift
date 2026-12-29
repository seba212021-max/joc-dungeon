import SpriteKit
import os
import VatraCore
import VatraVoxel

extension Bitmap {
    /// Imagine cu alfa deja înmulțit, cum o ține placa video.
    var texture: SKTexture {
        guard let p = CGDataProvider(data: Data(data) as CFData), let c = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: p, decode: nil, shouldInterpolate: false, intent: .defaultIntent) else { return SKTexture() }
        let t = SKTexture(cgImage: c); t.filteringMode = .linear; return t
    }
    var watchTexture: SKTexture { premultiplied().texture }
}

/// Cadrele personajelor. Fișierele rămân pe disc; în memorie stau doar cadrele folosite de curând, sub o limită fixă.
final class ArenaSheets: @unchecked Sendable {
    static let shared = ArenaSheets()
    struct Cel { let frame: Sheet.Frame, texture: SKTexture }
    private typealias Key = CelKey
    private init() { _ = pressure }
    private var files: [String: SheetFile] = [:], cels = CelCache<Key, Cel>(limit: 60 << 20), busy = Set<String>(), asked = Set<Key>(), late = 0, look: Loadout?, turn = 0
    /// O singură pregătire odată: lupta care pornește așteaptă eroul început din meniu, nu îl desenează a doua oară.
    private let one = NSLock()
    private let lock = NSLock(), ahead = DispatchQueue(label: "vatra.ceas.cadre", qos: .userInitiated)
    static func file(_ n: String) -> Data? { Bundle.main.url(forResource: n, withExtension: "vatra").flatMap { try? Data(contentsOf: $0, options: .mappedIfSafe) } }
    /// Numele sub care stă eroul: se schimbă cu echipamentul.
    static func hero(_ l: Loadout) -> String { Sheet.hero(name: l) }
    private static let folder: URL = { let u = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("VatraCeas"); try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true); return u }()
    private func locked<T>(_ f: () -> T) -> T { lock.lock(); defer { lock.unlock() }; return f() }

    // MARK: Fișiere
    /// Deschide fișierele care lipsesc. Se cheamă din fundal.
    func open(_ names: [String], hero l: Loadout? = nil) {
        let (need, l) = locked { () -> ([String], Loadout?) in if let l { look = l }; return (Array(Set(names)).filter { files[$0] == nil }, look) }
        DispatchQueue.concurrentPerform(iterations: need.count) { k in
            let n = need[k], f: SheetFile?
            if let l, n == Self.hero(l) { f = Self.drawHero(l, n) } else if let s = Self.file(Sheet.file(n)).flatMap(SheetFile.init) { f = s } else {
                // fără fișiere pregătite: se desenează pe loc
                let p = n.split(separator: "-"); f = SheetFile((n == WatchObjects.file ? WatchObjects.sheet() : Sheet.enemy(String(p[0]), phase: p.count > 1 ? Int(p[1]) ?? 0 : 0)).packed())
            }
            locked { files[n] = f; busy.remove(n) }
        }
    }
    private static func drawHero(_ l: Loadout, _ n: String) -> SheetFile? {
        if let s = file(Sheet.file(n)).flatMap(SheetFile.init) { return s } // eroul de la prima pornire vine gata desenat
        let v = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "0", u = folder.appendingPathComponent("\(n)-\(v).vatra")
        func read() -> SheetFile? { (try? Data(contentsOf: u, options: .mappedIfSafe)).flatMap(SheetFile.init) }
        if let s = read() { return s }
        let d = Sheet.hero(l).packed()
        // pe disc rămân ultimele trei înfățișări
        let old = ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []).sorted { a, b in func t(_ u: URL) -> Date { (try? u.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast }; return t(a) > t(b) }
        old.dropFirst(2).forEach { try? FileManager.default.removeItem(at: $0) }; try? d.write(to: u, options: .atomic)
        return read() ?? SheetFile(d)
    }
    /// Rămân doar foile luptei curente.
    func keep(only names: [String]) {
        let s = Set(names)
        locked { files = files.filter { s.contains($0.key) }; cels.keep { s.contains($0.sheet) }; asked.removeAll() }
    }

    // MARK: Cadre
    private static func weight(_ f: Sheet.Frame) -> Int { f.w * f.h * 4 }
    /// Citește un cadru, dacă nu e deja în memorie.
    @discardableResult private func read(_ k: Key) -> Cel? {
        let (have, file) = locked { (cels.get(k), files[k.sheet]) }; if let have { return have }
        guard let file, let f = k.dark ? file.info.shadow[k.key] : file.info.body[k.key], let b = file.image(f) else { NSLog("VATRA ceas: cadru necitit %@ %d", k.sheet, k.key); return nil }
        let t = b.texture
        return locked { if let c = cels.get(k) { return c }; let c = Cel(frame: f, texture: t); cels.put(k, c, size: Self.weight(f)); return c }
    }
    /// Cadrul cerut acum. Dacă lipsește, se citește pe loc, iar restul mișcării lui se pregătește în fundal.
    func frame(_ n: String, _ key: Int, shadow dark: Bool) -> Cel? {
        let k = Key(n, key, dark)
        lock.lock()
        if let c = cels.get(k) { lock.unlock(); return c }
        guard files[n] != nil else { let go = busy.insert(n).inserted; lock.unlock(); if go { ahead.async { self.open([n]) } }; return nil }
        late += 1; lock.unlock()
        if n != WatchObjects.file { follow(k) }
        return read(k)
    }
    /// Celelalte cadre ale aceleiași mișcări, în aceeași direcție.
    private func follow(_ k: Key) {
        let l = CelPlan.follow(k)
        let new = locked { l.filter { !cels.has($0) && asked.insert($0).inserted } }; if new.isEmpty { return }
        ahead.async { for k in new { self.read(k) }; self.locked { self.asked.subtract(new) } }
    }
    /// Umple memoria înainte de luptă: obiectele, eroul, apoi mersul și atacurile dușmanilor, câte puțin din fiecare.
    func fill(hero: String?, foes: [String]) {
        let l = CelPlan.start(hero: hero, foes: foes) { n in locked { files[n]?.info } }
        DispatchQueue.concurrentPerform(iterations: (l.count + 15) / 16) { b in for k in l[(b * 16)..<min(l.count, b * 16 + 16)] { if locked({ Double(cels.bytes) > Double(cels.limit) * CelPlan.ready }) { return }; read(k) } }
    }
    /// Limita se alege după memoria pe care sistemul o mai dă; la un semn de lipsă se eliberează pe loc.
    private func budget() {
        #if targetEnvironment(simulator)
        let free = 200 << 20
        #else
        let free = Int(os_proc_available_memory())
        #endif
        locked { cels.limit = CelCache<Key, Cel>.limit(available: free + cels.bytes) }
    }
    private let pressure: DispatchSourceMemoryPressure = { let s = DispatchSource.makeMemoryPressureSource(eventMask: [.warning, .critical], queue: .global(qos: .userInitiated)); s.setEventHandler { ArenaSheets.shared.relieve() }; s.activate(); return s }()
    private func relieve() { locked { cels.limit = max(28 << 20, cels.limit * 7 / 10); cels.shrink(to: cels.limit) } }
    /// Un cadru al jocului a trecut: ce nu s-a mai folosit de mult pleacă din memorie.
    func tick() {
        locked { cels.tick() }
    }
    var bytes: Int { locked { cels.peak } }
    /// Cadre citite în timpul luptei, de la începutul ei.
    func takeLate() -> Int { locked { let n = late; late = 0; return n } }
    /// Eroul se pregătește din meniu; înfățișările vechi pleacă din memorie.
    func warm(_ l: Loadout) {
        let t = locked { turn }
        DispatchQueue.global(qos: .utility).async { [self] in
            one.lock(); defer { one.unlock() }; guard locked({ turn }) == t else { return } // a început deja o luptă
            let n = Self.hero(l); keep(only: [n, WatchObjects.file]); open([n, WatchObjects.file], hero: l); fill(hero: n, foes: [])
        }
    }
    /// Pregătește o luptă: `first` = cine apare din prima clipă; ceilalți au doar fișierul deschis.
    func prepare(_ foes: [String], first: [String], hero l: Loadout) {
        locked { turn += 1 }; one.lock(); defer { one.unlock() }
        let n = Self.hero(l), names = foes + [WatchObjects.file, n]; keep(only: names); budget(); open(names, hero: l); fill(hero: n, foes: first)
    }
}

/// Tot ce are nevoie o arenă ca să fie desenată. Se face în fundal, în ecranul de încărcare.
final class ArenaArt: @unchecked Sendable {
    /// Puncte pe unitate de lume: un pixel de imagine cade pe un pixel de ecran.
    static let points = CGFloat(Stage.scale) / 2
    let info: Stage.Info, scene: SKTexture, relief: SKTexture, deep: SKTexture, walls: SKTexture, pieces: [SKTexture], tide: SKTexture?, hero: String, bytes: Int
    init(_ m: MissionConfig, _ l: Loadout, mode: SimMode = .arena, boss: String? = nil, pool: [String: Double]? = nil) {
        let s = GameSim(mode: mode, mission: m, loadout: l, tuning: .watch()), d = GameData.shared
        var foes = mode == .lesson ? Array(Set(d.lesson.waves.joined())) : Array((pool ?? m.enemies()).keys), first = foes
        if let b = d.boss(boss ?? (m.isBossFloor ? d.zone(m.zone).boss : "")) { let p = b.phases.indices.map { Sheet.boss(b.id, $0) }; foes += b.phases.flatMap { $0.attacks.compactMap(\.summon) }; first = Array(p.prefix(1)); foes += p }
        foes += foes.compactMap { d.enemy($0)?.summon }
        hero = ArenaSheets.hero(l); let all = foes, soon = first
        nonisolated(unsafe) var st: Stage?
        DispatchQueue.concurrentPerform(iterations: 2) { k in
            if k == 1 { ArenaSheets.shared.prepare(all, first: soon, hero: l) } else { st = ArenaSheets.file(Stage.file(m.zone, mode == .lesson ? nil : m.arena)).flatMap { Stage(packed: $0) } ?? Stage.bake(s, supersample: 1) }
        }
        let g = st!; info = g.info; scene = g.color.watchTexture; relief = g.relief.watchTexture; deep = g.deep.watchTexture; walls = WatchLight.walls(g.info).watchTexture
        pieces = g.info.pieces.map { p in var b = Bitmap(p.w, p.h); for y in 0..<p.h { let a = ((p.y + y) * g.cutouts.width + p.x) * 4; b.data.replaceSubrange((y * p.w * 4)..<((y + 1) * p.w * 4), with: g.cutouts.data[a..<(a + p.w * 4)]) }; return b.watchTexture }
        tide = s.mechanic.kind == .maree && mode == .arena ? WatchLight.tide(s.dungeon, g.info).watchTexture : nil
        bytes = g.color.data.count + g.relief.data.count + g.cutouts.data.count + g.deep.data.count
    }
    /// Eroul se pregătește din meniu, imediat ce se schimbă echipamentul.
    static func warm(_ l: Loadout) { ArenaSheets.shared.warm(l) }
}

/// Shaderele arenei, făcute o singură dată și împărțite de toate nodurile.
final class ArenaShaders {
    static let noise = WatchLight.noise.watchTexture
    let clock = SKUniform(name: "u_clock", float: 0), relief: SKUniform, scene: SKUniform, size: SKUniform, center: SKUniform, ambient: SKUniform, glint: SKUniform, mist: SKUniform
    /// Patru lămpi în fiecare matrice: SpriteKit are loc pentru cel mult 31 de valori, iar peste ele shaderul nu se mai compilează.
    /// Numele se dă ca parametru și funcția nu se topește în locul apelului: cu câte o închidere în fiecare listă, compilatorul le contopea, culorile primeau numele lămpilor și podeaua rămânea fără lumină.
    @inline(never) private static func groups(_ name: String, _ count: Int) -> [SKUniform] { var r: [SKUniform] = []; for g in 0..<(count + 3) / 4 { r.append(SKUniform(name: name + String(g), matrixFloat4x4: matrix_float4x4())) }; return r }
    let spots = ArenaShaders.groups("u_lamp", WatchLight.rich), colors = ArenaShaders.groups("u_tone", WatchLight.rich)
    /// Doar pentru modul Calitate: corpurile care aruncă umbră, înălțimile, zidurile, podeaua udă.
    let solids = ArenaShaders.groups("u_solid", WatchLight.bodies)
    static func put(_ u: [SKUniform], _ v: [F4], rest: F4) { for (g, q) in u.enumerated() { let c = WatchLight.four(v, g, rest: rest); q.matrixFloat4x4Value = matrix_float4x4(columns: (c[0], c[1], c[2], c[3])) } }
    private let extra: [SKUniform]
    private let noise = SKUniform(name: "u_noise", texture: ArenaShaders.noise), lava: Bool
    init(_ a: ArenaArt, _ m: WatchLight.Mood, wet: Float) {
        extra = [SKUniform(name: "u_deep", texture: a.deep), SKUniform(name: "u_walls", texture: a.walls), SKUniform(name: "u_room", vectorFloat2: WatchLight.room(a.info)), SKUniform(name: "u_wet", float: wet)]
        lava = m.lava; relief = SKUniform(name: "u_relief", texture: a.relief); scene = SKUniform(name: "u_scene", texture: a.scene)
        size = SKUniform(name: "u_size", vectorFloat2: SIMD2(Float(a.info.width), Float(a.info.height)) / Stage.scale); center = SKUniform(name: "u_center", vectorFloat2: SIMD2(Float(a.info.x), Float(a.info.y)))
        ambient = SKUniform(name: "u_ambient", vectorFloat3: m.ambient); glint = SKUniform(name: "u_glint", vectorFloat3: m.glint); mist = SKUniform(name: "u_mist", vectorFloat4: F4(m.mist.x, m.mist.y, m.mist.z, m.amount))
    }
    private static func make(_ s: String, _ u: [SKUniform], _ a: [(String, SKAttributeType)]) -> SKShader {
        assert(Set(u.map { $0.name }).count == u.count, "două valori cu același nume")
        let k = SKShader(source: s, uniforms: u); k.attributes = a.map { SKAttribute(name: $0.0, type: $0.1) }; return k
    }
    private var grounds: [Int: SKShader] = [:]
    func ground(_ tier: Int) -> SKShader {
        if let s = grounds[tier] { return s }
        let base: [SKUniform] = [noise, relief, scene, size, center, clock, ambient, glint, mist]
        if tier < 0 { let u: [SKUniform] = base + extra + spots + colors + solids, s = Self.make(WatchLight.richSource(lava: lava), u, [("a_map", .vectorFloat4)]); grounds[tier] = s; return s }
        let n = [WatchLight.lamps, 3, 2][min(2, tier)], s = Self.make(WatchLight.groundSource(lamps: n, mist: tier < 2, lava: lava), base + spots.prefix((n + 3) / 4) + colors.prefix((n + 3) / 4), [("a_map", .vectorFloat4)]); grounds[tier] = s; return s
    }
    lazy var body = Self.make(WatchLight.bodySource, [noise], [("a_light", .vectorFloat4), ("a_tint", .vectorFloat4), ("a_melt", .vectorFloat4)])
    lazy var richBody = Self.make(WatchLight.richBody, [noise], [("a_light", .vectorFloat4), ("a_tint", .vectorFloat4), ("a_melt", .vectorFloat4), ("a_rim", .vectorFloat4), ("a_glow", .vectorFloat3)])
    lazy var flood = Self.make(WatchLight.floodSource, [noise, size, center, clock], [("a_tint", .vectorFloat4), ("a_fade", .vectorFloat2)])
    func fx(_ f: WFX, _ glows: Bool) -> SKShader { Self.make(f.source(glows: glows), [clock], [("a_c", .vectorFloat4), ("a_k", .vectorFloat4), ("a_s", .vectorFloat4)]) }
}
