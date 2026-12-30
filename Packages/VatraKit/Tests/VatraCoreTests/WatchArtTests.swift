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
        XCTAssertLessThan(s.pages.reduce(0) { $0 + $1.data.count }, 24 << 20)
    }
    /// Un cadru citit de pe disc e același cu cel desenat; un fișier stricat este refuzat, nu folosit.
    func testSheetsAreReadFrameByFrame() throws {
        let s = Sheet.enemy("muced"), d = s.packed(), f = try XCTUnwrap(SheetFile(d)); XCTAssertEqual(f.info.body.count, s.info.body.count)
        for (k, dark) in [(Sheet.key(1, .walk(3)), false), (Sheet.key(6, .strike(1)), false), (Sheet.key(2, .idle(0)), true)] {
            let r = try XCTUnwrap(dark ? s.info.shadow[k] : s.info.body[k]), b = try XCTUnwrap(f.image(r)); XCTAssertEqual(b.width, r.w); var same = true
            for y in 0..<r.h { for x in 0..<r.w { let i = (y * r.w + x) * 4, j = ((r.y + y) * s.pages[r.p].width + r.x + x) * 4; if b.data[i + 3] != s.pages[r.p].data[j + 3] { same = false } } }
            XCTAssertTrue(same)
        }
        XCTAssertNil(SheetFile(d.prefix(d.count / 2))); XCTAssertNil(SheetFile(Data("VATRA".utf8))); XCTAssertNil(Stage(packed: Data()))
    }
    /// Marginile goale pleacă, dar personajul rămâne pe loc.
    func testTrimmingKeepsThePlace() {
        var b = Bitmap(20, 11); b.data[(3 * 20 + 15) * 4 + 3] = 255
        let c = Cel(image: b, x: 5, y: -2).trimmed(); XCTAssertEqual([c.image.width, c.image.height], [3, 3]); XCTAssertEqual(c.image.data[(1 * 3 + 1) * 4 + 3], 255)
        XCTAssertEqual(c.x + (1.5 - 1.5), 5 + (15.5 - 10)); XCTAssertEqual(c.y, -2 - (3.5 - 5.5))
    }
    /// Umbra stă sub picioare, nu lângă personaj.
    func testShadowsTouchTheFeet() {
        for d in 0..<8 { let c = Sprites.enemy("muced", dir: d, pose: .idle(0)); let s = c.shadow.trimmed(); XCTAssertLessThan(abs(s.x) - Float(s.image.width) / 2, 2); XCTAssertLessThan(abs(s.y) - Float(s.image.height) / 2, 2) }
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
        XCTAssertLessThanOrEqual(most, WatchDirector.most)
    }
    /// SpriteKit se poate închide peste 256 de imagini într-un cadru: în lupta cea mai aglomerată rămânem sub, iar avertizările rămân toate.
    func testCrowdedFramesStayUnderTheSpriteLimit() {
        for tier in [-1, 0] {
            let s = arena("forja", boss: true), d = WatchDirector(sim: s, info: info(s)); d.tier = tier; d.settle(d.view); var b = ThumbBot(seed: 4), most = 0
            for k in 0..<1200 where s.outcome == .running {
                s.step(1.0 / 60, b.input(s, 1.0 / 60)); var ev = s.drainEvents()
                if k % 3 == 0 { ev += (0..<12).map { (j: Int) -> SimEvent in SimEvent.hit(id: -1, pos: s.hero.pos + Vec2.fromAngle(Double(j)) * 1.2, amount: 1234, crit: true, element: .fire, heavy: true) } }
                d.step(1.0 / 60, ev); most = max(most, d.items.count)
                let want = s.telegraphs.filter { let q = Iso.project($0.pos); return abs(q.x - d.camera.x) < 3 && abs(q.y - d.camera.y) < 3 }.count
                XCTAssertGreaterThanOrEqual(d.items.filter { [.circle, .cone, .rect].contains($0.fx) && $0.kind == .blend }.count, want)
            }
            XCTAssertEqual(most, WatchDirector.most, "proba trebuie să fie chiar aglomerată")
        }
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
    /// Treapta poate coborî în plină luptă: scânteile deja pornite trec atunci de noua limită, iar jocul merge mai departe.
    func testQualityCanDropInTheMiddleOfAFight() {
        let s = arena("forja", boss: true), d = WatchDirector(sim: s, info: info(s)); d.settle(d.view); var b = ThumbBot(seed: 4)
        for k in 0..<1200 where s.outcome == .running {
            d.tier = k / 20 % 4 - 1
            s.step(1.0 / 60, b.input(s, 1.0 / 60)); var ev = s.drainEvents()
            ev += (0..<6).map { (j: Int) -> SimEvent in SimEvent.hit(id: -1, pos: s.hero.pos + Vec2.fromAngle(Double(j)) * 1.2, amount: 1234, crit: true, element: j % 2 == 0 ? .fire : .lightning, heavy: true) }
            d.step(1.0 / 60, ev)
        }
    }
    /// 60 de cadre din start; scad întâi efectele, apoi cadrele; pauzele nu se socotesc sacadări.
    func testPaceLowersQualityBeforeFrames() {
        var p = WatchPace(); XCTAssertEqual(p.step.fps, 60)
        for _ in 0..<2000 { _ = p.frame(1.0 / 60) }; XCTAssertEqual(p.grade, 0); XCTAssertEqual(p.fps, 60, accuracy: 0.5)
        _ = p.frame(30); XCTAssertEqual(p.grade, 0); XCTAssertLessThan(p.worst, 0.1)
        var seen: [Int] = [60]; for _ in 0..<2000 { if p.frame(1.0 / 33) { seen.append(p.step.fps) } }; XCTAssertEqual(seen, [60, 60, 60, 30])
        // încearcă iar treapta de sus, dar tot mai rar dacă nu ține
        var ups: [Int] = []; for k in 0..<60_000 { let g = p.grade; if p.frame(p.grade < 3 ? 1.0 / 33 : 1.0 / 30), p.grade < g { ups.append(k) } }
        XCTAssertGreaterThan(ups.count, 1); XCTAssertLessThan(ups.count, 12); XCTAssertEqual(p.next(.performance).grade, p.grade)
        XCTAssertEqual(WatchPace.steps(.performance).dropLast().map(\.tier), [0, 1, 2])
        var s = WatchPace(.saver); for _ in 0..<2000 { _ = s.frame(1.0 / 15) }; XCTAssertEqual(s.step.name, "Saver")
        // Calitate stă la 30 și coboară doar efectele
        var q = WatchPace(.quality); XCTAssertEqual(q.step.tier, -1); for _ in 0..<2000 { _ = q.frame(1.0 / 30) }; XCTAssertEqual(q.step.tier, -1); XCTAssertEqual(q.now, 30)
        for _ in 0..<400 { _ = q.frame(1.0 / 20) }; XCTAssertGreaterThan(q.step.tier, -1); XCTAssertEqual(q.step.fps, 30); XCTAssertEqual(q.next(.performance).step.tier, 0)
    }
    /// Memoria cadrelor: nu trece de limită, nu aruncă ce se vede acum și se strânge când sistemul cere.
    func testCelCacheStaysInBudget() {
        var c = CelCache<Int, Int>(limit: 1000)
        for k in 0..<400 { c.put(k, k, size: 10); _ = c.get(0); c.tick() }
        XCTAssertLessThanOrEqual(c.bytes, 1000); XCTAssertNotNil(c.get(0), "folosit la fiecare cadru"); XCTAssertNil(c.get(50))
        c.shrink(to: 200); XCTAssertNotNil(c.get(0)); XCTAssertNotNil(c.get(399), "tocmai folosit"); XCTAssertLessThanOrEqual(c.bytes, 320)
        c.put(0, 1, size: 30); let b = c.bytes; c.put(0, 2, size: 30); XCTAssertEqual(c.bytes, b, "înlocuirea nu adună")
        XCTAssertEqual(CelCache<Int, Int>.limit(available: 0), 28 << 20); XCTAssertEqual(CelCache<Int, Int>.limit(available: 1 << 30), 110 << 20)
    }
    /// Umbrele din modul Calitate: un zid dintre lampă și punct oprește lumina, podeaua liberă nu.
    func testRichShadowsAndPace() {
        var i = Stage.Info(width: 80, height: 80, x: 4, y: 4); i.across = 8; i.tops = (0..<64).map { $0 % 8 == 4 ? 2 : 0 }
        let r = WatchLight.Rich(walls: WatchLight.walls(i), room: WatchLight.room(i), wet: 0, bodies: [F4(1.5, 6.5, 0.4, 1.1)]), lamp = F3(2, 1.3, 4)
        XCTAssertGreaterThan(WatchLight.blocked(F3(6.5, 0.1, 4), lamp, 10, r), 0.9); XCTAssertLessThan(WatchLight.blocked(F3(3, 0.1, 4), lamp, 10, r), 0.05)
        XCTAssertGreaterThan(WatchLight.blocked(F3(1.3, 0.1, 7.3), lamp, 10, r), 0.5, "umbra unui corp")
        var p = WatchPace(.quality); p.hold = true; for _ in 0..<900 { XCTAssertFalse(p.frame(0.2)) }; XCTAssertEqual(p.step.tier, -1)
    }
    /// SpriteKit nu spune nimic când un shader nu se compilează: desenează imaginea simplă. Regulile lui se verifică aici.
    func testShadersFitSpriteKit() {
        for (n, s) in WatchLight.sources {
            XCTAssertFalse(s.contains("return"), "\(n): return")
            XCTAssertEqual(s.components(separatedBy: "gl_FragColor").count, 2, "\(n): gl_FragColor se scrie o singură dată")
            let r = try! NSRegularExpression(pattern: "\\bu_\\w+"), t = s as NSString, names = Set(r.matches(in: s, range: NSRange(location: 0, length: t.length)).map { t.substring(with: $0.range) })
            XCTAssertLessThan(names.count, 26, "\(n): \(names.count) valori")
        }
        XCTAssertTrue(WatchLight.richBody.contains("a_rim"))
    }
}
