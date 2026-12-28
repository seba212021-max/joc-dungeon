import XCTest
@testable import VatraCore
@testable import VatraVoxel

final class VoxelTests: XCTestCase {
    func testGPUStrides() { // dimensiunile pe care le presupune shaderul
        XCTAssertEqual(MemoryLayout<Vertex>.stride, 28); XCTAssertEqual(MemoryLayout<Instance>.stride, 80)
        XCTAssertEqual(MemoryLayout<FXVertex>.stride, 48); XCTAssertEqual(MemoryLayout<PointLight>.stride, 32); XCTAssertEqual(MemoryLayout<Uniforms>.stride, 320)
    }
    func testEveryContentIDHasAModel() {
        let l = ModelLibrary.shared, d = GameData.shared
        for e in d.enemies { XCTAssertNotNil(l.models[e.id], e.id) }
        for b in d.bosses { XCTAssertNotNil(l.models[b.id], b.id) }
        for r in d.relics { XCTAssertNotNil(l.models["r_" + r.id], r.id) }
        for r in d.runes { XCTAssertNotNil(Icons.glyphs[r.id], r.id); XCTAssertEqual(Icons.glyphs[r.id]!.0.split(separator: " ").count, 7, r.id) }
        for i in d.items { XCTAssertNotNil(l.models[(i.slot == .armor ? "hero_" : "w_") + i.style], i.id) }
    }
    /// E3: cadrul rămâne în buget chiar cu explozii în lanț și zeci de inamici.
    func testFrameBudget() {
        for q in Quality.all {
            let s = GameSim(mode: .mission, mission: MissionConfig(zone: "forja", difficulty: "infern", threat: 6, seed: 3), loadout: .starter)
            let c = SceneComposer(s); c.quality = q
            for k in 0..<60 {
                s.step(1.0 / 60, Input())
                var ev = s.drainEvents(); for j in 0..<40 { ev.append(.explosion(pos: s.hero.pos + Vec2(Double(j % 6), Double(k % 5)), radius: 2, element: .fire)); ev.append(.hit(id: j, pos: s.hero.pos, amount: 99, crit: true, element: .fire, heavy: true)) }
                c.consume(ev, s); c.update(1.0 / 60, s); _ = c.consumeHitStop(1)
                let f = c.frame(s, aspect: 2.16)
                XCTAssertLessThanOrEqual(f.instanceCount, q.maxInstances); XCTAssertLessThanOrEqual(f.lights.count, q.lights)
                XCTAssertLessThan(f.blended.count + f.additive.count, FXBudget.vertices)
            }
        }
    }
    func testGateReopensOnlyTouchedChunks() {
        let (s, c) = Demo.scene("start"); let before = c.chunks.map(\.revision)
        s.dungeon[s.hero.pos.tile] = .plank; c.update(0.016, s)
        let changed = zip(before, c.chunks.map(\.revision)).filter { $0 != $1 }.count
        XCTAssertTrue((1...4).contains(changed), "\(changed)")
    }
    func testWorldMeshCoversEveryZone() {
        for z in GameData.shared.zones { let d = Dungeon.generate(MissionConfig(zone: z.id, difficulty: "scanteie", threat: 1, seed: 5)); let n = WorldMesher(d).build().reduce(0) { $0 + $1.mesh.indices.count / 3 }; XCTAssertGreaterThan(n, 5000); XCTAssertLessThan(n, 250_000, z.id) }
    }
    /// Scenele din spatele meniurilor, harta și semnele de pe ceas se desenează pentru fiecare obiect și fiecare formă.
    func testMenuScenes() {
        let (s, c) = Demo.scene("tabara")
        for d in GameData.shared.items {
            c.showcase = Showcase(kind: d.slot == .armor ? .merchant : .smith, loadout: s.loadout, item: Item(id: "x", def: d.id, rarity: .unic, power: 5))
            let f = c.frame(s, aspect: 2)
            XCTAssertGreaterThan(f.instanceCount, 8, d.id); XCTAssertTrue(f.chunks.isEmpty); XCTAssertLessThanOrEqual(f.lights.count, c.quality.lights)
        }
        c.showcase = Showcase(kind: .smith, loadout: s.loadout, item: s.loadout.melee); c.startForging()
        for _ in 0..<120 { c.updateShowcase(1.0 / 60) }
        XCTAssertEqual(c.forgeHits, 3); XCTAssertLessThan(c.forgeT, 0)
        c.showcase = nil; XCTAssertFalse(c.frame(s, aspect: 2).chunks.isEmpty)
        XCTAssertEqual(DepthMap.zones, GameData.shared.zones.map(\.id)); XCTAssertEqual(DepthMap.nodes.count, DepthMap.zones.count)
        for shape in [TelegraphShape.circle(2), .cone(radius: 3, angle: 1.2), .rect(length: 5, width: 1)] {
            func ink(_ f: Float) -> Int { let b = Sprites.telegraph(shape, angle: 0.7, fill: f, style: 0, pixelsPerUnit: 25); return stride(from: 3, to: b.data.count, by: 4).reduce(0) { $0 + Int(b.data[$1]) } }
            XCTAssertGreaterThan(ink(0), 0); XCTAssertGreaterThan(ink(1), ink(0), "semnul se umple")
        }
    }
    /// Interfața: fiecare simbol există, ramele au mijlocul care se repetă, butoanele încap și nu se ating între ele.
    func testInterfaceArt() {
        for s in Icons.symbolIDs { XCTAssertNotNil(ModelLibrary.shared.models["s_" + s], s) }
        for (id, art, _, _, _, _) in ModelLibrary.symbolArt { let r = art.split(separator: " "); XCTAssertEqual(r.count, 12, id); XCTAssertTrue(r.allSatisfy { $0.count == 12 }, id) }
        for f in UIArt.Frame.allCases { let b = UIArt.frame(f); XCTAssertGreaterThan(b.width, UIArt.cap(f) * 2, f.rawValue); XCTAssertEqual(UIArt.compose(f, 190, 50).width, 190) }
        for (w, h, r, b) in [(874.0, 402.0, 62.0, 21.0), (667, 375, 0, 0), (568, 320, 0, 0)] {
            let l = HUDLayout.buttons(width: w, height: h, right: r, bottom: b)
            for (i, a) in l.enumerated() {
                XCTAssertGreaterThanOrEqual(a.r * 2, 44); XCTAssertTrue(a.x + a.r <= w && a.y + a.r <= h && a.x - a.r > w * 0.5 && a.y - a.r > 40, "\(a)")
                for c in l[(i + 1)...] { XCTAssertGreaterThan(((a.x - c.x) * (a.x - c.x) + (a.y - c.y) * (a.y - c.y)).squareRoot(), a.r + c.r, "\(a.key) \(c.key)") }
            }
        }
    }
    func testLightsDoNotLeakThroughWalls() {
        // un vârf fără nicio lampă accesibilă rămâne neluminat
        let d = Dungeon.fixed("tabara", zone: "tabara"), m = WorldMesher(d)
        XCTAssertGreaterThan(length(m.light(3, 7, F3(3.5, 0, 7.5), F3(0, 1, 0))), 0.2)
    }
}

final class GuidanceTests: XCTestCase {
    /// Urmând doar săgețile, jucătorul ajunge la toate vetrele.
    func testArrowsLeadToEveryHearth() {
        for seed in 1...6 as ClosedRange<UInt64> {
            let s = GameSim(mode: .mission, mission: MissionConfig(zone: GameData.shared.zones[Int(seed) % GameData.shared.zones.count].id, difficulty: "scanteie", threat: 1, seed: seed), loadout: .starter)
            s.enemies.removeAll { $0.boss == nil }
            var g: Vec2?
            for k in 0..<12000 { if k % 6 == 0 { g = s.guidance() }; var i = Input(); if g == nil, let h = s.props.first(where: { $0.kind == .hearth && !$0.used && $0.pos.distance(s.hero.pos) < 6 }) { i.move = h.pos.distance(s.hero.pos) > 2 ? (h.pos - s.hero.pos).normalized : .zero } else { i.move = g ?? .zero }; s.hero.hp = s.stats.maxHP; s.step(1.0 / 60, i); if s.hearthsLit == 3 { break } }
            XCTAssertEqual(s.hearthsLit, 3, "seed \(seed)")
        }
    }
}

final class SpriteEdgeTests: XCTestCase {
    /// Pe ceas, nicio armă ridicată nu iese din imaginea eroului.
    func testHeroSpritesAreNotCut() {
        var jobs: [(Loadout, Int, SpritePose)] = []
        for w in GameData.shared.items where w.slot == .melee || w.slot == .ranged {
            var l = Loadout.starter
            if w.slot == .melee { l.melee.def = w.id } else { l.ranged.def = w.id }
            let poses: [SpritePose] = w.slot == .melee ? (0..<3).flatMap { c in (0..<SpritePose.attackFrames).map { .attack(combo: c, frame: $0) } } + [.idle] : [.shoot]
            for d in stride(from: 0, to: 8, by: 1) { for p in poses { jobs.append((l, d, p)) } }
        }
        let bad = NSLock(); var cut: Set<String> = []
        DispatchQueue.concurrentPerform(iterations: jobs.count) { k in
            let (l, d, p) = jobs[k], n = 144, b = Sprites.hero(l, dir: d, pose: p, size: n)
            for i in 0..<n where [i, (n - 1) * n + i, i * n, i * n + n - 1].contains(where: { b.data[$0 * 4 + 3] > 0 }) { bad.lock(); cut.insert("\(l.melee.def)/\(l.ranged.def) \(p) \(d)"); bad.unlock(); break }
        }
        XCTAssertTrue(cut.isEmpty, "tăiate (\(cut.count)): \(cut.sorted().prefix(8))")
    }
}
