import XCTest
@testable import VatraCore

/// Criteriile K1–K8: zone, misiuni, Adâncul, dificultăți și riscuri.
final class DepthTests: XCTestCase {
    let d = GameData.shared
    /// K1, K2
    func testZonesAreReallyDifferent() {
        XCTAssertEqual(Set(d.zones.map(\.mechanic.kind)).count, 10, "fiecare zonă are mecanica ei")
        XCTAssertGreaterThanOrEqual(d.rooms.count + d.maps.count, 100); XCTAssertEqual(Set(d.rooms.map(\.rows)).count, d.rooms.count, "camere identice")
        for z in d.zones { XCTAssertNotNil(d.boss(z.boss)); XCTAssertGreaterThanOrEqual(z.enemies.count, 5); for e in z.enemies.keys { XCTAssertNotNil(d.enemy(e), e) } }
        // fiecare zonă nouă aduce dușmani care nu apar în niciuna dintre primele cinci
        let old = Set(d.zones.prefix(5).flatMap(\.enemies.keys))
        for z in d.zones.dropFirst(5) { XCTAssertGreaterThanOrEqual(z.enemies.keys.filter { !old.contains($0) }.count, 3, z.id) }
        let sets = d.bosses.map { b in Set(b.phases.flatMap(\.attacks).map(\.kind)) }
        for (i, a) in sets.enumerated() { for b in sets.dropFirst(i + 1) { XCTAssertNotEqual(a, b) } }
    }
    /// K1: mecanica se simte: în fiecare zonă se întâmplă ceva ce nu se întâmplă în celelalte.
    func testEveryMechanicDoesSomething() {
        let bad = parallel(10) { z in
            var seen = false; let kind = self.d.zones[z].mechanic.kind
            for seed in 1...4 as ClosedRange<UInt64> where !seen {
                let m = MissionConfig(zone: self.d.zones[z].id, difficulty: "scanteie", threat: 2, seed: seed), s = GameSim(mode: .mission, mission: m, loadout: BotRun.gear(power: m.power() + 3))
                var b = Bot(seed: seed, skill: 0.8)
                while s.outcome == .running, s.time < 240, !seen {
                    s.step(1.0 / 30, b.input(s, 1.0 / 30))
                    switch kind {
                    case .spori, .guri, .glife, .stalactite: seen = s.telegraphs.contains(where: \.wild)
                    case .maree: seen = s.tide >= 1
                    case .gheata: seen = s.dungeon.cover(s.hero.pos) == 1
                    case .miere: seen = s.dungeon.cover(s.hero.pos) == 2 && s.footing(s.hero.pos) < 1
                    case .sigilii: seen = s.drainEvents().contains { if case .shielded = $0 { true } else { false } }
                    case .limbi: seen = !s.hands.isEmpty && s.hands[0].angle != 0
                    case .puls: seen = s.pulses.contains { $0.r > 0 }
                    case .ecou: seen = s.echo != nil
                    }
                    if kind != .sigilii { s.events.removeAll() }
                }
            }
            return seen ? nil : "\(kind)"
        }
        XCTAssertEqual(bad, [])
    }
    /// K4: botul termină fiecare tip de misiune în fiecare zonă și nu rămâne blocat.
    func testBotFinishesEveryMissionKind() {
        let kinds: [MissionKind] = [.supravietuire, .escorta, .vanatoare, .labirint, .bosi], lock = NSLock(); nonisolated(unsafe) var wins: [MissionKind: Int] = [:]
        let bad = parallel(100) { k in
            let m = MissionConfig(zone: self.d.zones[(k / 5) % 10].id, difficulty: self.d.difficulties[(k / 5) % 5].id, threat: k % 3 + 1, seed: UInt64(k * 31 + 7), kind: kinds[k % 5])
            let r = BotRun.play(m, loadout: BotRun.gear(power: m.power() + 6, seed: UInt64(k)), skill: 0.9, limit: 900).0
            if r.outcome == .victory { lock.lock(); wins[m.kind, default: 0] += 1; lock.unlock() }
            return r.outcome == .running ? "\(m) blocat" : nil
        }
        XCTAssertEqual(bad, []); for k in kinds { XCTAssertGreaterThanOrEqual(wins[k] ?? 0, 5, "\(k)") }
    }
    /// K5: etaje tot mai grele, boss la fiecare zece, record care nu scade.
    func testDepths() {
        var last = 0.0
        for f in 1...120 { let m = MissionConfig.depth(f, seed: 9); XCTAssertGreaterThan(m.power(), last); last = m.power(); XCTAssertEqual(m.isBossFloor, f % 10 == 0); XCTAssertEqual(m.floor, f); XCTAssertTrue(Dungeon.generate(m).isCompletable(for: m), "etajul \(f)") }
        XCTAssertEqual(Set((1...50).map { MissionConfig.depth($0, seed: 1).zone }).count, 10, "se trece prin toate zonele")
        var s = SaveGame(); s.floorCleared(12); s.floorCleared(3); XCTAssertEqual(s.depthRecord, 12); XCTAssertEqual(s.depthStarts, [1, 11])
        s.floorCleared(20); XCTAssertEqual(s.depthStarts, [1, 11, 21])
        XCTAssertEqual(try JSONDecoder().decode(SaveGame.self, from: JSONEncoder().encode(s)).depthRecord, 20)
    }
    /// K5: coborârea păstrează viața, prada și timpul; un bot trece de primul boss.
    func testDescendCarriesTheHero() {
        let gear = BotRun.gear(power: 14)
        var s = GameSim(mode: .mission, mission: .depth(1, seed: 5), loadout: gear), floors = 0, bosses = 0
        for f in 1...10 {
            var b = Bot(seed: UInt64(f), skill: 0.9), boss = false; let t0 = s.earlier
            while s.outcome == .running, s.time < 600 { s.step(1.0 / 30, b.input(s, 1.0 / 30)); for e in s.drainEvents() { if case .bossDefeated = e { boss = true } } }
            guard s.outcome == .victory else { break }
            floors = f; if boss { bosses += 1 }
            let n = s.descend(); XCTAssertEqual(n.mission.floor, f + 1); XCTAssertEqual(n.hero.hp, s.hero.hp, accuracy: 0.01); XCTAssertEqual(n.earned.coins, s.earned.coins); XCTAssertEqual(n.lives, s.lives); XCTAssertEqual(n.earlier, t0 + s.time, accuracy: 0.01)
            s = n
        }
        XCTAssertEqual(floors, 10); XCTAssertEqual(bosses, 1, "boss numai la etajul zece")
    }
    /// K6: dificultățile noi au reguli proprii, nu doar cifre mai mari.
    func testNewDifficultiesHaveRules() {
        let known = Set(d.difficulties.prefix(3).flatMap { $0.rules ?? [] })
        for x in d.difficulties.suffix(2) { let r = Set(x.rules ?? []); XCTAssertGreaterThanOrEqual(r.count, 2); XCTAssertTrue(r.isDisjoint(with: known)); XCTAssertNotNil(x.desc); XCTAssertTrue(MissionConfig(zone: "galerii", difficulty: x.id, threat: 1, seed: 1).rules().isSuperset(of: r)) }
        XCTAssertTrue(Set(d.difficulties[3].rules!).isDisjoint(with: d.difficulties[4].rules!))
        for (a, b) in zip(d.difficulties, d.difficulties.dropFirst()) { XCTAssertGreaterThan(b.basePower, a.basePower) }
    }
    /// K7: orice risc aduce mai mult noroc, iar prada chiar e mai bună.
    func testRisksImproveLoot() {
        XCTAssertGreaterThanOrEqual(d.risks.count, 10)
        let plain = MissionConfig(zone: "ocna", difficulty: "flacara", threat: 3, seed: 1)
        for r in d.risks {
            var m = plain; m.risks = [r.id]; let a = LootRoller.weights(plain, luck: 0), b = LootRoller.weights(m, luck: 0)
            XCTAssertGreaterThan(m.bonus().luck, plain.bonus().luck, r.id); XCTAssertLessThan(b[.comun]!, a[.comun]!, r.id); XCTAssertGreaterThan(m.bonus().xp, 1)
            XCTAssertTrue(r.rule != nil || r.hp != nil || r.damage != nil, "\(r.id) nu schimbă nimic"); if let x = r.rule { XCTAssertTrue(m.rules().contains(x)) }
        }
    }
    func testMissionKindsUnlockAndStayOpen() {
        var s = SaveGame(); XCTAssertEqual(MissionKind.allCases.filter { s.isUnlocked($0) }, [.drum]); XCTAssertFalse(s.risksUnlocked)
        for z in d.zones.prefix(4) { s.missionCompleted(MissionConfig(zone: z.id, difficulty: "scanteie", threat: 1, seed: 1), seed: 1) }
        XCTAssertTrue(MissionKind.allCases.allSatisfy { s.isUnlocked($0) }); XCTAssertTrue(s.risksUnlocked)
        // o misiune de alt tip nu deblochează zona următoare
        var t = SaveGame(); t.missionCompleted(MissionConfig(zone: "galerii", difficulty: "scanteie", threat: 1, seed: 1, kind: .labirint), seed: 1); XCTAssertFalse(t.isUnlocked(zone: "cisterne", difficulty: "scanteie"))
    }
    /// K8: pe ceas, toate zonele, dificultățile și etajele Adâncului respectă bugetul de 4 dușmani, inclusiv la boșii care cheamă ajutoare.
    func testWatchPlaysEverything() {
        let lock = NSLock(); nonisolated(unsafe) var bossWins = 0
        let bad = parallel(110) { k in
            let deep = k >= 50, m = deep ? MissionConfig.depth(k - 49, seed: UInt64(k)) : MissionConfig(zone: self.d.zones[k % 10].id, difficulty: self.d.difficulties[k / 10].id, threat: 2, seed: UInt64(k), kind: .drum)
            let s = GameSim(mode: .arena, mission: m, loadout: BotRun.gear(power: m.power() + 3, seed: UInt64(k)), tuning: .watch()); var b = Bot(seed: UInt64(k), skill: 0.6), most = 0
            while s.outcome == .running, s.time < 420 { var i = b.input(s, 1.0 / 30); i.attack = false; i.shoot = false; s.step(1.0 / 30, i); most = max(most, s.enemies.filter(\.alive).count); s.events.removeAll() }
            if most > self.d.watch.maxEnemies { return "\(m): \(most) dușmani" }
            if s.outcome == .running { return "\(m): nu se termină" }
            if m.isBossFloor, s.outcome == .victory { lock.lock(); bossWins += 1; lock.unlock() }
            return nil
        }
        XCTAssertEqual(bad, []); XCTAssertGreaterThanOrEqual(bossWins, 3)
    }
    /// Recordul făcut pe ceas ajunge pe telefon o singură dată și nu scade.
    func testDepthSync() {
        var w = WatchState(device: "ceas"); w.base = SaveGame(); let e = [w.record(.depth(7)), w.record(.depth(4))]
        XCTAssertEqual(w.view.depthRecord, 7)
        var p = SaveGame(); p.depthRecord = 5; XCTAssertEqual(p.apply(batch: e + e), 2); XCTAssertEqual(p.depthRecord, 7)
    }
}
