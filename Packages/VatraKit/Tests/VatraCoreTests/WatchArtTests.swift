import XCTest
@testable import VatraCore
@testable import VatraVoxel

/// Imaginile, regizorul și ritmul ceasului.
final class WatchArtTests: XCTestCase {
    private func arena(_ z: String, _ seed: UInt64 = 0, boss: Bool = false) -> GameSim { GameSim(mode: .arena, mission: MissionConfig(zone: z, difficulty: "scanteie", threat: 1, seed: seed), loadout: BotRun.gear(power: 4), tuning: .watch()) }
    /// O scenă fără desen, destul pentru regizor.
    private func info(_ s: GameSim) -> Stage.Info { Stage.Info(width: 1800, height: 1500, x: s.hero.pos.x, y: s.hero.pos.y) }

    /// Fiecare armă și armură dă o foaie completă, cu toate cadrele, în paginile ei.
    func testHeroSheetHasEveryFrame() {
        let s = Sheet.hero(BotRun.gear(power: 4))
        for d in 0..<8 { for p in SpritePose.hero { if case .die = p, d % 2 == 1 { continue }; guard let f = s.info.body[Sheet.key(d, p)] else { XCTFail("lipsește \(p) \(d)"); continue }; XCTAssertTrue(f.w > 20 && f.h > 20 && f.x + f.w <= s.info.sizes[f.p][0] && f.y + f.h <= s.info.sizes[f.p][1], "\(p) \(d)") } }
        XCTAssertLessThan(s.pages.reduce(0) { $0 + $1.data.count }, 40 << 20)
    }
    /// Ce se scrie pe disc se citește la fel; un fișier stricat este refuzat, nu folosit.
    func testPacksRoundTrip() throws {
        let s = Sheet.enemy("muced"), a = try XCTUnwrap(Sheet(packed: s.packed(exact: true))), b = try XCTUnwrap(Sheet(packed: s.packed()))
        XCTAssertEqual(a.pages.map(\.data), s.pages.map(\.data)); XCTAssertEqual(a.info.body.count, s.info.body.count); XCTAssertEqual(b.info.sizes, s.info.sizes)
        for (x, y) in zip(b.pages, s.pages) { var far = 0; for i in stride(from: 3, to: x.data.count, by: 4) where abs(Int(x.data[i]) - Int(y.data[i])) > 24 { far += 1 }; XCTAssertLessThan(far * 100, x.data.count / 4) }
        let d = s.packed(); XCTAssertNil(Sheet(packed: d.prefix(d.count / 2))); XCTAssertNil(Sheet(packed: Data("VATRA".utf8))); XCTAssertNil(Stage(packed: Data()))
    }
    /// Arena depinde doar de zonă și de rest, deci trei scene pe zonă ajung pentru orice luptă.
    func testArenasComeFromThreeLayouts() {
        for z in ["cisterne", "orologiu"] { for k in 0..<UInt64(MissionConfig.arenas) {
            let a = arena(z, k), b = arena(z, k + UInt64(MissionConfig.arenas) * 7_919)
            for y in 0..<a.dungeon.height { for x in 0..<a.dungeon.width { XCTAssertTrue(a.dungeon[x, y] == b.dungeon[x, y] && a.dungeon.cover(x, y) == b.dungeon.cover(x, y), "\(z) \(k)") } }
        } }
    }
    /// O luptă întreagă: fiecare cadru cerut există în foaie, iar numărul de lucruri rămâne mic.
    func testDirectorAsksOnlyForWhatExists() {
        let sheets = Dictionary(uniqueKeysWithValues: ["muced", WatchObjects.file].map { ($0, $0 == WatchObjects.file ? WatchObjects.sheet() : Sheet.enemy($0)) }), hero = Sheet.hero(BotRun.gear(power: 4)); var most = 0
        for z in Theme.zones {
            let s = arena(z), d = WatchDirector(sim: s, info: info(s)); var b = ThumbBot(seed: 4); d.settle(d.view)
            for _ in 0..<1500 where s.outcome == .running {
                s.step(1.0 / 60, b.input(s, 1.0 / 60)); d.step(1.0 / 60, s.drainEvents()); most = max(most, d.items.count)
                for i in d.items where i.kind == .body || i.kind == .shadow {
                    guard let f = i.sheet == WatchDirector.hero ? hero : sheets[i.sheet] else { continue }
                    XCTAssertNotNil(i.kind == .body ? f.info.body[i.key] : f.info.shadow[i.key], "\(z): \(i.sheet) \(i.key)")
                }
                for i in d.items { XCTAssertTrue(i.x.isFinite && i.y.isFinite && i.z.isFinite && i.alpha.isFinite) }
            }
        }
        XCTAssertLessThan(most, 260)
    }
    /// Treptele mai joase taie efecte, niciodată avertizările.
    func testLowerTiersKeepWarnings() {
        func marks(_ tier: Int) -> (Int, Int, Int) {
            let s = arena("forja"), d = WatchDirector(sim: s, info: info(s)); d.tier = tier; var b = ThumbBot(seed: 4), w = 0, all = 0, l = 0
            for _ in 0..<1500 where s.outcome == .running { s.step(1.0 / 60, b.input(s, 1.0 / 60)); d.step(1.0 / 60, s.drainEvents()); w += d.items.filter { [.circle, .cone, .rect].contains($0.fx) && $0.kind == .blend }.count; all += d.items.count; l = max(l, d.lamps.count) }
            return (w, all, l)
        }
        let a = marks(0), c = marks(2); XCTAssertGreaterThan(a.0, 0); XCTAssertEqual(a.0, c.0); XCTAssertLessThan(c.1, a.1); XCTAssertLessThanOrEqual(c.2, 2)
    }
    /// 60 de cadre din start; scad întâi efectele, apoi cadrele; pauzele nu se socotesc sacadări.
    func testPaceLowersQualityBeforeFrames() {
        var p = WatchPace(); XCTAssertEqual(p.step.fps, 60)
        for _ in 0..<2000 { _ = p.frame(1.0 / 60) }; XCTAssertEqual(p.grade, 0); XCTAssertEqual(p.fps, 60, accuracy: 0.5)
        _ = p.frame(30); XCTAssertEqual(p.grade, 0); XCTAssertLessThan(p.worst, 0.1)
        var seen: [Int] = [60]; for _ in 0..<2000 { if p.frame(1.0 / 33) { seen.append(p.step.fps) } }; XCTAssertEqual(seen, [60, 60, 60, 30])
        XCTAssertEqual(WatchPace.steps.dropLast().map(\.tier), [0, 1, 2])
        var s = WatchPace(saving: true); for _ in 0..<2000 { _ = s.frame(1.0 / 15) }; XCTAssertEqual(s.step, WatchPace.saver)
    }
}
