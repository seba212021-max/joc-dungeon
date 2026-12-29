import Foundation
import VatraCore

/// Foaie cu toate cadrele unui personaj: imaginile strânse una lângă alta și locul fiecăreia.
public struct Sheet: Sendable {
    /// `at`, `n`: unde stă în fișier imaginea comprimată a cadrului; lipsesc cât timp cadrul e într-o pagină.
    public struct Frame: Codable, Sendable { public var p: Int, x: Int, y: Int, w: Int, h: Int, ox: Float, oy: Float; public var at: Int? = nil, n: Int? = nil }
    public struct Info: Codable, Sendable { public var body: [Int: Frame] = [:], shadow: [Int: Frame] = [:], sizes: [[Int]] = [] }
    public var pages: [Bitmap] = [], info = Info()
    public static let side = 1024
    public static func key(_ dir: Int, _ p: SpritePose) -> Int { dir * 64 + p.code }

    public init(_ cels: [(key: Int, body: Cel, shadow: Cel)]) {
        // rafturi: întâi imaginile înalte
        var all: [(Int, Bool, Cel)] = cels.flatMap { [($0.key, false, $0.body.trimmed()), ($0.key, true, $0.shadow.trimmed())] }
        all.sort { ($0.2.image.height, $0.0, $0.1 ? 1 : 0) > ($1.2.image.height, $1.0, $1.1 ? 1 : 0) }
        var x = 0, y = 0, row = 0, page = 0, at: [(Int, Int, Int)] = []
        for (_, _, c) in all { if x + c.image.width > Self.side { x = 0; y += row + 2; row = 0 }; if y + c.image.height > Self.side { page += 1; x = 0; y = 0; row = 0 }; at.append((page, x, y)); x += c.image.width + 2; row = max(row, c.image.height) }
        pages = (0...page).map { p in Bitmap(Self.side, min(Self.side, ((zip(all, at).filter { $0.1.0 == p }.map { $0.1.2 + $0.0.2.image.height }.max() ?? 8) + 7) / 8 * 8)) }
        for ((k, dark, c), a) in zip(all, at) {
            for r in 0..<c.image.height { let s = r * c.image.width * 4, d = ((a.2 + r) * Self.side + a.1) * 4; pages[a.0].data.replaceSubrange(d..<(d + c.image.width * 4), with: c.image.data[s..<(s + c.image.width * 4)]) }
            let f = Frame(p: a.0, x: a.1, y: a.2, w: c.image.width, h: c.image.height, ox: c.x, oy: c.y); if dark { info.shadow[k] = f } else { info.body[k] = f }
        }
        info.sizes = pages.map { [$0.width, $0.height] }
    }
    private static func build(_ poses: [SpritePose], _ make: @Sendable (Int, SpritePose) -> (body: Cel, shadow: Cel)) -> Sheet {
        // moartea are doar patru direcții: trupul se dizolvă oricum
        let jobs = (0..<8).flatMap { d in poses.compactMap { p -> (Int, SpritePose)? in if case .die = p, d % 2 == 1 { return nil }; return (d, p) } }
        nonisolated(unsafe) var out: [(key: Int, body: Cel, shadow: Cel)?] = Array(repeating: nil, count: jobs.count); let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: jobs.count) { k in let c = make(jobs[k].0, jobs[k].1); lock.lock(); out[k] = (key(jobs[k].0, jobs[k].1), c.body, c.shadow); lock.unlock() }
        return Sheet(out.compactMap { $0 })
    }
    /// Numele foii eroului: se schimbă cu tot ce se vede pe el.
    public static func hero(name l: Loadout) -> String { "erou-\(l.armor.def)-\(l.melee.def)-\(l.melee.rarity.rawValue)-\(l.ranged.def)-\(l.ranged.rarity.rawValue)-\(min(5, l.rebirths))" }
    /// Numele foii unui boss într-o fază.
    public static func boss(_ id: String, _ phase: Int) -> String { phase == 0 ? id : "\(id)-\(phase)" }
    public static func enemy(_ id: String, phase: Int = 0, supersample: Int = 2) -> Sheet { build(SpritePose.enemy) { Sprites.enemy(id, dir: $0, pose: $1, phase: phase, supersample: supersample) } }
    public static func hero(_ l: Loadout, supersample: Int = 1) -> Sheet { build(SpritePose.hero) { Sprites.hero(l, dir: $0, pose: $1, supersample: supersample) } }
}
