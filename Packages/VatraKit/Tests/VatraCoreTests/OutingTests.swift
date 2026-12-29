import XCTest
@testable import VatraCore

final class OutingTests: XCTestCase {
    let d = GameData.shared
    /// Un om cu un singur deget joacă o ieșire până la capăt. Întoarce: câștigată, secunde, camere.
    static func play(_ start: Outing, gear: Loadout, seed: UInt64, limit: Double = 1500) -> (won: Bool, time: Double, o: Outing, bad: String?) {
        var o = start, last: GameSim?, bad: String?, floors = 0, g = SeededRNG(seed: seed ^ 0x77)
        while true {
            let s = o.sim(gear, after: last); var b = ThumbBot(seed: seed &+ UInt64(o.room) &+ UInt64(floors)), most = 0, windups = 0
            while s.outcome == .running, s.time < limit {
                s.step(1.0 / 60, b.input(s, 1.0 / 60)); s.events.removeAll(keepingCapacity: true)
                most = max(most, s.enemies.filter { $0.alive && $0.boss == nil }.count); windups = max(windups, s.enemies.filter { $0.alive && $0.state == .windup && !$0.def.behavior.still }.count)
            }
            if s.outcome == .running { bad = "\(o.mode) \(o.zone) \(o.path) nu se termină: \(s.enemies.map(\.def.id))" }
            if most > 4 || windups > 2 { bad = "\(o.mode) \(o.zone): \(most) dușmani, \(windups) atacuri" }
            guard s.outcome == .victory else { return (false, s.earlier + s.time, o, bad) }
            if o.mode == .adanc { floors += 1; if floors >= 3 { return (true, s.earlier + s.time, o, bad) }; o.floor += 1; last = s; continue }
            if o.cleared() { return (true, s.earlier + s.time, o, bad) }
            o.choose(g.int(o.doors.count)); last = s
        }
    }

    func testDoorsAndRooms() {
        for seed in 0..<40 {
            var o = Outing(.expeditie, zone: "galerii", difficulty: "scanteie", threat: 1, seed: UInt64(seed)), n = 0
            while !o.cleared() {
                XCTAssertTrue(o.choosing); XCTAssertEqual(Set(o.doors).count, o.doors.count); XCTAssertFalse(o.doors.contains(o.path.last!))
                XCTAssertTrue(o.doors == [.boss] || o.doors.count == 2 && !o.doors.contains(.boss)); o.choose(seed % o.doors.count); n += 1
            }
            XCTAssertEqual(o.path.count, d.outings.roomsBeforeBoss + 1); XCTAssertEqual(o.path.last, .boss); XCTAssertNotNil(o.brief().boss); XCTAssertEqual(n, 3)
        }
    }
    /// Lupta salvată la jumătate se reia cu aceeași viață, aceeași pradă și același val, inclusiv după trecerea prin disc.
    func testResumeAfterAppIsClosed() throws {
        for mode in [WatchMode.arena, .expeditie, .duel, .adanc] {
            var o = Outing(mode, zone: "cisterne", difficulty: "scanteie", threat: 1, seed: 5); o.floor = 1
            let l = BotRun.gear(power: 6), s = o.sim(l); var b = ThumbBot(seed: 2)
            for _ in 0..<60 * 22 where s.outcome == .running { s.step(1.0 / 60, b.input(s, 1.0 / 60)) }
            guard s.outcome == .running else { continue }
            o.mark(s); let back = try JSONDecoder().decode(Outing.self, from: JSONEncoder().encode(o)); XCTAssertEqual(back, o)
            let t = back.sim(l); XCTAssertEqual(t.hero.hp / t.stats.maxHP, max(0.05, s.hero.hp / s.stats.maxHP), accuracy: 0.01); XCTAssertEqual(t.earned.xp, s.earned.xp); XCTAssertEqual(t.kills, s.kills); XCTAssertEqual(t.dungeon.start, s.dungeon.start)
            var c = ThumbBot(seed: 3); for _ in 0..<60 * 4 { t.step(1.0 / 60, c.input(t, 1.0 / 60)) }
            if mode == .duel { let x = t.enemies.first { $0.boss != nil }; XCTAssertLessThanOrEqual((x?.hp ?? 0) / (x?.maxHP ?? 1), o.bossLeft + 0.01) } else { XCTAssertGreaterThanOrEqual(t.wave, s.wave) }
        }
    }
    /// D1: primele trei lupte au doar dușmani simpli; apoi apare cel mult unul nou.
    func testNewEnemiesComeOneAtATime() {
        var c = WatchCoach(); c.finishLesson(); var seen = Set<String>()
        for k in 0..<60 {
            c.startFight(now: 0); let z = d.zones[min(9, k / 6)], first = c.firstFight(), pool = c.meet(MissionConfig(zone: z.id, difficulty: "scanteie", threat: 1, seed: 1), cleared: [])
            XCTAssertFalse(pool.isEmpty); XCTAssertLessThanOrEqual(Set(pool.keys).subtracting(seen).count, 1, "\(k)"); XCTAssertEqual(first, k < 3 ? k : nil)
            if first != nil { XCTAssertTrue(Set(pool.keys).isSubset(of: d.outings.simple)) }
            seen.formUnion(pool.keys)
        }
        XCTAssertGreaterThan(seen.count, 25)
        // cine a terminat zona pe telefon îi cunoaște deja dușmanii
        var v = WatchCoach(); for _ in 0..<4 { v.startFight(now: 0) }; XCTAssertEqual(v.meet(MissionConfig(zone: "forja", difficulty: "scanteie", threat: 1, seed: 1), cleared: ["forja"]).count, d.zone("forja").enemies.count)
    }
    func testEaseAfterTwoLosses() {
        var c = WatchCoach(); c.ended(won: false); XCTAssertFalse(c.offersEase()); c.ended(won: false); XCTAssertTrue(c.offersEase()); c.ended(won: true); XCTAssertFalse(c.offersEase())
        var o = Outing(.arena, zone: "galerii", difficulty: "scanteie", threat: 1, seed: 1); let a = o.sim(.starter); o.easy = true; let b = o.sim(.starter)
        XCTAssertLessThan(b.tuning.enemyHP, a.tuning.enemyHP); XCTAssertLessThan(b.tuning.enemyDamage, a.tuning.enemyDamage)
    }
    /// Un ceas care a jucat deja nu pierde ce a învățat la actualizare.
    func testOldCoachStillKnows() throws {
        let c = try JSONDecoder().decode(WatchCoach.self, from: Data(#"{"fights":7,"seen":["danger"],"learned":true,"step":0,"lastPlayed":5,"used":true}"#.utf8))
        XCTAssertEqual(c.fights, 7); XCTAssertTrue(c.learned); XCTAssertEqual(c.seen, [.danger]); XCTAssertEqual(c.lastPlayed, 5); XCTAssertEqual(try JSONDecoder().decode(WatchCoach.self, from: JSONEncoder().encode(c)), c)
    }
    func testModesOpenInOrder() {
        var s = SaveGame(); XCTAssertEqual(WatchMode.allCases.filter { s.isUnlocked($0) }, [.arena])
        for m in WatchMode.allCases { s.arenaWins = d.outings.gates[m.rawValue]!.wins; XCTAssertEqual(WatchMode.allCases.filter { s.isUnlocked($0) }.last, m) }
        s.arenaWins = 0; s.everCleared = Set(d.zones.prefix(3).map(\.id)); XCTAssertTrue(WatchMode.allCases.allSatisfy { s.isUnlocked($0) })
    }
    /// Provocarea zilei nu cere mai mult decât poate eroul și ține minte ziua ei.
    func testDailyFitsTheHero() {
        var far = SaveGame(); for z in d.zones.prefix(4) { far.missionCompleted(MissionConfig(zone: z.id, difficulty: "scanteie", threat: 1, seed: 1), seed: 1) }
        for save in [SaveGame(), far] {
            let open = GameData.shared.zones.map(\.id).filter { save.isUnlocked(zone: $0, difficulty: "scanteie") }
            for n in 1...28 { let o = Outing.daily(20261200 + n, for: save, zones: open); XCTAssertEqual(o.day, 20261200 + n); XCTAssertTrue(open.contains(o.zone)); XCTAssertTrue(save.isUnlocked(zone: o.zone, difficulty: o.difficulty)); XCTAssertLessThanOrEqual(o.mission.power(), max(save.loadout.power + 1, MissionConfig(zone: "galerii", difficulty: "scanteie", threat: 1, seed: 1).power())) }
        }
    }
    /// Bossul doborât chiar înainte de închidere nu învie.
    func testFallenBossStaysDown() throws {
        var o = Outing(.duel, zone: "galerii", difficulty: "scanteie", threat: 1, seed: 3); let s = o.sim(BotRun.gear(power: 4)); var b = ThumbBot(seed: 1)
        for _ in 0..<600 where s.bossID == nil || !s.enemies.contains(where: { $0.boss != nil }) { s.step(1.0 / 60, b.input(s, 1.0 / 60)) }
        let k = try XCTUnwrap(s.enemies.firstIndex { $0.id == s.bossID }); s.enemies[k].hp = 0; s.enemies.remove(at: k); o.mark(s)
        XCTAssertLessThan(o.bossLeft, 0.01)
    }
    func testDailyIsTheSameAllDay() {
        let z = d.zones.map(\.id), a = Outing.daily(20261229, zones: z, difficulty: "scanteie", threat: 2, rebirth: 0); XCTAssertEqual(a, Outing.daily(20261229, zones: z, difficulty: "scanteie", threat: 2, rebirth: 0))
        XCTAssertGreaterThan(Set((1...28).map { Outing.daily(20261200 + $0, zones: z, difficulty: "scanteie", threat: 2, rebirth: 0).zone }).count, 5); XCTAssertEqual(a.risks.count, 1); XCTAssertNotNil(d.risk(a.risks[0]))
        for r in d.outings.dailyRisks { XCTAssertNotNil(d.risk(r), r) }
    }
    /// M3, M4: un om cu un deget poate termina fiecare mod în fiecare zonă și fiecare duel.
    func testThumbFinishesEverything() {
        let zones = d.zones + d.hiddenZones, modes = WatchMode.allCases, tries = 4, gear = [1.0, -2, -4], lock = NSLock(); nonisolated(unsafe) var out: [String: (n: Int, won: Int, time: Double)] = [:], weak: [String: (n: Int, won: Int)] = [:], bad: [String] = []
        let jobs = modes.flatMap { m in zones.map { (m, $0.id) } }
        DispatchQueue.concurrentPerform(iterations: jobs.count * tries * gear.count) { x in
            let i = x / gear.count, g = gear[x % gear.count], (m, z) = jobs[i / tries], seed = UInt64(i % tries) &* 13 &+ 1
            var o = m == .zi ? Outing.daily(20270101 + i, zones: [z], difficulty: "scanteie", threat: 2, rebirth: 0) : Outing(m, zone: z, difficulty: "scanteie", threat: 2, seed: seed); if m == .adanc { o.floor = 8 }
            let r = Self.play(o, gear: BotRun.gear(power: max(1, o.mission.power() + g), seed: seed), seed: seed)
            lock.lock(); defer { lock.unlock() }; if let b = r.bad { bad.append(b) }
            if g != gear[0] { let k = "\(m.rawValue) \(Int(g))"; var a = weak[k] ?? (0, 0); a.n += 1; a.won += r.won ? 1 : 0; weak[k] = a; return }
             var a = out["\(m.rawValue) \(z)"] ?? (0, 0, 0); a.n += 1; a.won += r.won ? 1 : 0; a.time += r.won ? r.time : 0; out["\(m.rawValue) \(z)"] = a
        }
        for (k, v) in weak.sorted(by: { $0.key < $1.key }) { print("  cu alt echipament:", k, "\(v.won) din \(v.n)") }
        for m in modes { let l = out.filter { $0.key.hasPrefix(m.rawValue + " ") }.values, w = l.reduce(0) { $0 + $1.won }, n = l.reduce(0) { $0 + $1.n }; print("ceas \(m.rawValue): \(w) din \(n), \(Int(l.reduce(0) { $0 + $1.time } / Double(max(1, w)))) s la victorie") }
        for (k, v) in out.sorted(by: { $0.key < $1.key }) where v.won * 2 < v.n { print("  greu:", k, "\(v.won) din \(v.n)") }
        XCTAssertEqual(bad, []); XCTAssertEqual(out.filter { $0.value.won == 0 }.map(\.key).sorted(), [])
    }
}
