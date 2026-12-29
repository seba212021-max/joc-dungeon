import XCTest
@testable import VatraCore

/// Gesturile, comenzile păstrate, tutorialul și regulile de luptă ale ceasului (WATCH.md: C1-C6, T1-T6, D2, D3).
final class WatchTests: XCTestCase {
    let d = GameData.shared
    /// Mișcă degetul în linie dreaptă, cu viteză lină (încet, repede, încet), la 60 de mostre pe secundă.
    @discardableResult
    func drag(_ r: inout TouchReader, _ a: Vec2, _ b: Vec2, _ t: inout Double, _ time: Double, hz: Double = 60) -> [TouchReader.Command] {
        var o: [TouchReader.Command] = []; let n = max(1, Int((time * hz).rounded())), t0 = t
        for k in 1...n { let u = Double(k) / Double(n), e = u * u * (3 - 2 * u); t = t0 + time * u; if let c = r.moved(a + (b - a) * e, t) { o.append(c) } }
        return o
    }
    func flicked(_ c: TouchReader.Command?, near v: Vec2, file: StaticString = #filePath, line: UInt = #line) {
        guard case .roll(let d)? = c else { return XCTFail("nu e glisare: \(String(describing: c))", file: file, line: line) }
        XCTAssertGreaterThan(d.dot(v.normalized), 0.9, file: file, line: line)
    }

    // MARK: Gesturi
    func testTapIsRelicAnywhere() {
        for p in [Vec2(3, 3), Vec2(205, 245), Vec2(104, 124)] { for drift in [0.0, 5, 11] { for hold in [0.03, 0.12, 0.27, 0.38] {
            var r = TouchReader(), t = 10.0; r.began(p, t); drag(&r, p, p + Vec2(drift, 0), &t, hold)
            XCTAssertEqual(r.ended(p + Vec2(drift, 0), t), .relic, "\(p) \(drift) \(hold)"); XCTAssertEqual(r.last, .tap); XCTAssertEqual(r.stick, .zero)
        } } }
    }
    func testFlickRollsInItsDirection() {
        for k in 0..<16 { for len in [18.0, 40, 90] { for time in [0.06, 0.14, 0.24] { for hz in [30.0, 60, 120] {
            let v = Vec2.fromAngle(Double(k) * .pi / 8), a = Vec2(100, 120); var r = TouchReader(), t = 0.0
            r.began(a, t); XCTAssertEqual(drag(&r, a, a + v * len, &t, time, hz: hz), []); flicked(r.ended(a + v * len, t), near: v); XCTAssertEqual(r.last, .flick)
        } } } }
    }
    /// O atingere rapidă dă mereu ceva: ori glisare, ori relicvă.
    func testQuickTouchIsNeverIgnored() {
        for len in stride(from: 0.0, through: 60, by: 1) { var r = TouchReader(), t = 0.0; r.began(.zero, t); drag(&r, .zero, Vec2(len, 0), &t, 0.15); XCTAssertNotNil(r.ended(Vec2(len, 0), t), "\(len)") }
    }
    func testDragWalksAndStops() {
        var r = TouchReader(), t = 0.0; r.began(Vec2(50, 200), t)
        XCTAssertEqual(drag(&r, Vec2(50, 200), Vec2(80, 200), &t, 0.4), []); XCTAssertGreaterThan(r.stick.x, 0.8); XCTAssertEqual(r.stick.y, 0, accuracy: 0.01)
        // degetul stă pe loc: eroul merge mai departe
        XCTAssertNil(r.moved(Vec2(80, 200), t + 2)); XCTAssertGreaterThan(r.stick.x, 0.8)
        XCTAssertNil(r.ended(Vec2(80, 200), t + 2.5)); XCTAssertEqual(r.stick, .zero); XCTAssertEqual(r.last, .drag)
        // puțin sub zona moartă nu mișcă
        r.began(.zero, 20); _ = r.moved(Vec2(6, 0), 20.5); XCTAssertEqual(r.stick, .zero); XCTAssertNil(r.ended(Vec2(6, 0), 21)); XCTAssertEqual(r.last, .press)
    }
    /// Întoarcerea bruscă, dar obișnuită, a joystickului nu e rostogolire.
    func testFastTurnIsNotAFlick() {
        for time in [0.18, 0.25, 0.4] { for k in 0..<8 {
            let u = Vec2.fromAngle(Double(k) * .pi / 4) * 30, a = Vec2(100, 120); var r = TouchReader(), t = 0.0
            r.began(a, t); drag(&r, a, a + u, &t, 0.35); t += 0.5
            XCTAssertEqual(drag(&r, a + u, a - u, &t, time), [], "\(time)"); XCTAssertLessThan(r.stick.dot(u.normalized), -0.6)
            t += 0.4; _ = r.moved(a - u, t); XCTAssertNil(r.ended(a - u, t + 0.1))
        } }
    }
    /// Cine apasă și pleacă repede la drum merge, nu se rostogolește.
    func testQuickStartOfADragIsNotAFlick() {
        var r = TouchReader(), t = 0.0; r.began(.zero, t); XCTAssertEqual(drag(&r, .zero, Vec2(70, 0), &t, 0.12), []); t += 0.3
        XCTAssertNil(r.moved(Vec2(71, 0), t)); XCTAssertGreaterThan(r.stick.x, 0.9)
    }
    func testJerkDuringDrag() {
        for hz in [30.0, 60] {
            var r = TouchReader(), t = 0.0; r.began(.zero, t); drag(&r, .zero, Vec2(34, 0), &t, 0.4, hz: hz); t += 0.6; _ = r.moved(Vec2(34, 1), t)
            let c = drag(&r, Vec2(34, 1), Vec2(34, 90), &t, 0.13, hz: hz); XCTAssertEqual(c.count, 1); flicked(c.first, near: Vec2(0, 1))
            // degetul rămâne pe ecran: merge mai departe în noua direcție, fără a doua rostogolire
            t += 0.5; XCTAssertNil(r.moved(Vec2(34, 91), t)); XCTAssertGreaterThan(r.stick.y, 0.8); XCTAssertNil(r.ended(Vec2(34, 91), t + 0.2))
        }
        // smucitură scurtă terminată cu ridicarea degetului
        var r = TouchReader(), t = 0.0; r.began(.zero, t); drag(&r, .zero, Vec2(-34, 0), &t, 0.4); t += 0.6; _ = r.moved(Vec2(-34, 1), t)
        let c = drag(&r, Vec2(-34, 1), Vec2(0, 1), &t, 0.1); let e = r.ended(Vec2(0, 1), t); XCTAssertEqual(c.count + (e == nil ? 0 : 1), 1); flicked(c.first ?? e, near: Vec2(1, 0))
    }
    func testSystemInterruption() {
        var r = TouchReader(), t = 0.0; r.began(.zero, t); drag(&r, .zero, Vec2(40, 0), &t, 0.4); XCTAssertGreaterThan(r.stick.x, 0.9)
        r.cancelled(); XCTAssertEqual(r.stick, .zero); XCTAssertFalse(r.down); XCTAssertNil(r.last)
        XCTAssertNil(r.ended(Vec2(40, 0), t + 0.1)) // sfârșitul întârziat al unui gest întrerupt nu dă nimic
        _ = r.moved(Vec2(10, 10), t + 0.3); XCTAssertTrue(r.down); XCTAssertEqual(r.stick, .zero) // o mișcare fără început pornește curat
        XCTAssertEqual(r.ended(Vec2(10, 10), t + 0.35), .relic)
    }
    func testSensitivityAndHelp() {
        func stick(_ s: Double) -> Double { var r = TouchReader(sensitivity: s); r.began(.zero, 0); _ = r.moved(Vec2(20, 0), 0.5); return r.stick.x }
        XCTAssertLessThan(stick(d.touch.sensitivity[0]), stick(1)); XCTAssertLessThan(stick(1), stick(d.touch.sensitivity[2]))
        var r = TouchReader(), t = 0.0; r.helping = true; r.began(.zero, 0); drag(&r, .zero, Vec2(20, 0), &t, 0.4); flicked(r.ended(Vec2(20, 0), t), near: Vec2(1, 0)) // glisare lentă, primită când ajută
        r.helping = false; r.began(.zero, 5); t = 5; drag(&r, .zero, Vec2(20, 0), &t, 0.4); XCTAssertNil(r.ended(Vec2(20, 0), t))
    }
    func testSecondFingerIsOnlyAShortcut() {
        var p = TouchPad(TouchReader())
        XCTAssertNil(p.handle(1, .active, .zero, 0)); _ = p.handle(1, .active, Vec2(30, 0), 0.4); XCTAssertGreaterThan(p.reader.stick.x, 0.8)
        XCTAssertNil(p.handle(2, .active, Vec2(100, 100), 0.5)); XCTAssertEqual(p.handle(2, .ended, Vec2(101, 100), 0.6), .relic); XCTAssertGreaterThan(p.reader.stick.x, 0.8); XCTAssertEqual(p.most, 2)
        p.secondFinger = false; _ = p.handle(3, .active, .zero, 0.7); XCTAssertNil(p.handle(3, .ended, .zero, 0.8))
        // sfârșit pierdut: al doilea deget nu blochează joystickul
        _ = p.handle(4, .active, .zero, 0.9); XCTAssertNil(p.handle(1, .ended, Vec2(30, 0), 1.2)); XCTAssertEqual(p.reader.stick, .zero)
        _ = p.handle(5, .active, .zero, 2); XCTAssertEqual(p.handle(5, .ended, .zero, 2.1), .relic); p.cancel(); XCTAssertFalse(p.reader.down)
    }

    // MARK: Comenzi păstrate
    func arena(_ seed: UInt64 = 1, zone: String = "galerii") -> GameSim { GameSim(mode: .arena, mission: MissionConfig(zone: zone, difficulty: "scanteie", threat: 1, seed: seed), loadout: BotRun.gear(power: 4), tuning: .watch()) }
    func testEarlyCommandsWait() {
        let s = arena(), dt = 1.0 / 60; var c = WatchControls(); c.slot = 1
        s.hero.rollCD = 0.3; XCTAssertTrue(c.askRoll(Vec2(1, 0), s)); var rolled = false
        for _ in 0..<30 { s.step(dt, c.input(s, dt)); if s.hero.rolling { rolled = true; XCTAssertGreaterThan(s.hero.rollDir.x, 0.99) } }; XCTAssertTrue(rolled)
        s.hero.relicCD[1] = 0.4; XCTAssertTrue(c.askRelic(s)); s.events = []; var used = false
        for _ in 0..<60 { s.step(dt, c.input(s, dt)); for e in s.drainEvents() { if case .relic = e { used = true } } }; XCTAssertTrue(used)
        // prea devreme cu totul: refuz pe loc, fără să rămână în așteptare
        s.hero.rollCD = 1.5; XCTAssertFalse(c.askRoll(Vec2(1, 0), s)); s.hero.relicCD[1] = 5; XCTAssertFalse(c.askRelic(s)); XCTAssertFalse(c.waiting)
        XCTAssertEqual(s.drainEvents().filter { if case .notReady = $0 { return true }; return false }.count, 2)
    }
    /// Mergi sau lovești: cu degetul pe joystick eroul nu atacă, cu degetul ridicat atacă singur.
    func testMoveOrStrike() {
        let s = arena(), e = s.spawn("muced", at: s.hero.pos + Vec2(1.2, 0), room: 0, elite: nil, asleep: false); s.enemies[e].state = .chase; s.enemies[e].hp = 1e6; s.enemies[e].maxHP = 1e6
        var i = Input(); i.move = Vec2(0.4, 0); for _ in 0..<20 { s.step(1.0 / 60, i); XCTAssertFalse(s.hero.swinging) }
        for _ in 0..<20 { s.step(1.0 / 60, Input()) }; XCTAssertTrue(s.hero.swinging)
    }
    func testAutopilotPlaysAlone() {
        var wins = 0
        for k in 0..<6 {
            let s = arena(UInt64(k)); var c = WatchControls(); c.pilot = Bot(seed: UInt64(k), skill: 0.55); var moved = 0.0, last = s.hero.pos
            while s.outcome == .running, s.time < 300 { s.step(1.0 / 30, c.input(s, 1.0 / 30)); moved += last.distance(s.hero.pos); last = s.hero.pos; for e in s.drainEvents() { if case .roll = e { XCTFail("pilotul nu se rostogolește singur") } } }
            XCTAssertGreaterThan(moved, 20); if s.outcome == .victory { wins += 1 }
        }
        XCTAssertGreaterThanOrEqual(wins, 3)
    }

    // MARK: Tutorial
    func lesson(_ s: LessonStep = .move, power: Double = 1) -> GameSim { GameSim(mode: .lesson, mission: MissionConfig(zone: "galerii", difficulty: "scanteie", threat: 1, seed: 7), loadout: power <= 1 ? .starter : BotRun.gear(power: power), tuning: .watch(), lesson: s) }
    /// T1, T6: un om cu un deget îl termină, cu orice echipament, în timpul promis.
    func testLessonsWithAHumanThumb() {
        var all = 0.0
        for k in 0..<12 {
            let s = lesson(power: [1, 10, 40][k % 3]); var b = ThumbBot(seed: UInt64(k)), order: [LessonStep] = [], won: [LessonStep] = []
            while s.outcome == .running, s.time < 240 { s.step(1.0 / 60, b.input(s, 1.0 / 60)); XCTAssertTrue(s.hero.alive); for e in s.drainEvents() { if case .lesson(let x) = e { order.append(x) }; if case .lessonWin(let x, _) = e { won.append(x) } } }
            XCTAssertEqual(s.outcome, .victory, "\(k): rămas la \(String(describing: s.lesson))"); XCTAssertEqual(order, LessonStep.allCases); XCTAssertEqual(won, Array(LessonStep.allCases.dropLast()))
            XCTAssertTrue(s.drainRewards().isEmpty); all += s.time; print("tutorial \(k): \(Int(s.time)) s, greșeli \(s.lesson!.slips)")
            XCTAssertLessThan(s.time, 110)
        }
        print("tutorial în medie: \(Int(all / 12)) s"); XCTAssertGreaterThan(all / 12, 60); XCTAssertLessThan(all / 12, 90)
    }
    /// Se poate relua de la orice lecție, după întrerupere.
    func testResumeAtAnyLesson() {
        for x in LessonStep.allCases { let s = lesson(x); var b = ThumbBot(seed: 5); while s.outcome == .running, s.time < 120 { s.step(1.0 / 60, b.input(s, 1.0 / 60)) }; XCTAssertEqual(s.outcome, .victory, "\(x)") }
    }
    /// Fără gestul corect nu trece nimic, oricât ai aștepta, și nu poți muri.
    func testWrongGesturesNeverPass() {
        for x in [LessonStep.move, .strike, .roll, .relic] {
            let s = lesson(x); var c = WatchControls(), hints = 0; c.slot = 0
            for k in 0..<3600 {
                if k % 90 == 60 { switch x { case .move, .strike, .roll: s.touched(.tap); XCTAssertFalse(s.allowsRelic); c.askRelic(s); default: s.touched(.flick); c.askRoll(Vec2(1, 0), s) } }
                s.step(1.0 / 60, c.input(s, 1.0 / 60)); for e in s.drainEvents() { if case .lessonHint = e { hints += 1 } }
            }
            XCTAssertEqual(s.lesson?.step, x); XCTAssertTrue(s.hero.alive); XCTAssertGreaterThan(hints, 10); XCTAssertTrue(s.lesson!.helping())
        }
    }
    func testHintAfterFiveSeconds() {
        let s = lesson(); var at: Double?
        for _ in 0..<600 { s.step(1.0 / 60, Input()); for e in s.drainEvents() { if case .lessonHint = e, at == nil { at = s.time } } }
        XCTAssertEqual(at ?? 0, d.lesson.repeatAfter + 0.6, accuracy: 0.2); XCTAssertEqual(s.lesson!.slips, 0)
    }
    /// Cine stă pe loc și doar atinge ecranul termină și el lupta finală: dușmanii care stau departe nu-l blochează.
    func testFightEndsWhileStandingStill() {
        for k in 0..<16 {
            let s = lesson(.fight, power: k % 2 == 0 ? 1 : 10); var c = WatchControls(); c.slot = 0; var next = 5.0 + Double(k) * 0.3
            while s.outcome == .running, s.time < 90 { if s.time > next { next += k % 4 < 2 ? 6 : 10; s.touched(.tap); c.askRelic(s) }; s.step(1.0 / 60, c.input(s, 1.0 / 60)); _ = s.drainEvents() }
            XCTAssertEqual(s.outcome, .victory, "\(k)")
        }
    }
    /// Lovitura din lecția a treia așteaptă rostogolirea, chiar și un minut.
    func testStrikeWaits() {
        let s = lesson(.roll); for _ in 0..<3600 { s.step(1.0 / 60, Input()) }
        let t = s.telegraphs.first!; XCTAssertLessThan(t.t, t.duration); XCTAssertEqual(s.hero.hp, s.stats.maxHP)
        s.touched(.press); s.touched(.press); XCTAssertEqual(s.lessonPace, d.lesson.slowHelp)
        for _ in 0..<d.lesson.rolls { var i = Input(); while s.hero.rollCD > 0 || s.telegraphs.isEmpty || s.telegraphs[0].t < 0.3 { s.step(1.0 / 60, Input()) }; i.roll = true; i.move = Vec2(1, 0); s.step(1.0 / 60, i) }
        for _ in 0..<240 { s.step(1.0 / 60, Input()) }; XCTAssertEqual(s.lesson!.step, .relic); XCTAssertEqual(s.hero.hp, s.stats.maxHP)
    }
    func testLessonTextsAreShort() { for x in LessonStep.allCases { XCTAssertLessThanOrEqual(x.text.split(separator: " ").count, 6) }; for x in WatchTip.allCases { XCTAssertLessThanOrEqual(x.text.split(separator: " ").count, 6) } }
    /// Oprit la mijloc, salvat, reluat, sărit; sfaturi rare; reamintire după două săptămâni.
    func testCoach() throws {
        var c = WatchCoach(); XCTAssertFalse(c.learned); c.reached(.relic)
        c = try JSONDecoder().decode(WatchCoach.self, from: JSONEncoder().encode(c)); XCTAssertEqual(c.step, .relic); XCTAssertFalse(c.learned)
        c.finishLesson(); XCTAssertTrue(c.learned); XCTAssertEqual(c.step, .move); XCTAssertFalse(c.rusty(now: 0))
        c.startFight(now: 0); XCTAssertFalse(c.offer(.danger)); c.startFight(now: 0); XCTAssertFalse(c.offer(.danger))
        c.startFight(now: 0); XCTAssertTrue(c.offer(.danger)); XCTAssertFalse(c.offer(.crown)); c.startFight(now: 0); XCTAssertFalse(c.offer(.danger)); XCTAssertTrue(c.offer(.crown))
        XCTAssertFalse(c.rusty(now: 13 * 86_400)); XCTAssertTrue(c.rusty(now: 15 * 86_400)); c.reminded(now: 15 * 86_400); XCTAssertFalse(c.rusty(now: 16 * 86_400))
    }

    // MARK: Luptă
    /// D2: cel mult doi dușmani pregătesc deodată un atac, cel mult patru în viață; botul uman câștigă destul de des.
    func testThumbArenas() {
        let lock = NSLock(); nonisolated(unsafe) var wins = 0, time = 0.0, bad: [String] = [], perfects = 0
        let n = 60, all = d.zones
        DispatchQueue.concurrentPerform(iterations: n) { k in
            let m = MissionConfig(zone: all[k % all.count].id, difficulty: "scanteie", threat: 1 + k % 3, seed: UInt64(k)), s = GameSim(mode: .arena, mission: m, loadout: BotRun.gear(power: m.power() + 1, seed: UInt64(k)), tuning: .watch())
            var b = ThumbBot(seed: UInt64(k)), most = 0, windups = 0, p = 0
            while s.outcome == .running, s.time < 300 {
                s.step(1.0 / 60, b.input(s, 1.0 / 60)); for e in s.drainEvents() { if case .perfect = e { p += 1 } }
                most = max(most, s.enemies.filter(\.alive).count); windups = max(windups, s.enemies.filter { $0.alive && $0.state == .windup && !$0.def.behavior.still }.count)
            }
            lock.lock(); if most > 4 || windups > 2 || s.outcome == .running { bad.append("\(m.zone) \(k): \(most) dușmani, \(windups) atacuri, \(s.outcome)") }
            if s.outcome == .victory { wins += 1 }; time += s.time; perfects += p; lock.unlock()
        }
        print("arene cu un deget: \(wins) din \(n) câștigate, \(Int(time / Double(n))) s în medie, \(perfects) rostogoliri perfecte")
        XCTAssertEqual(bad, []); XCTAssertGreaterThan(wins, n / 2)
    }
    func testPerfectRoll() {
        let s = arena(); s.hero.relicCD = [9, 9, 9]; s.telegraph(.circle(1.5), at: s.hero.pos, windup: 0.3, damage: 10, owner: nil)
        var i = Input(); i.roll = true; i.move = Vec2(1, 0); s.step(1.0 / 60, i)
        XCTAssertGreaterThan(s.hero.warpT, 0.5); XCTAssertLessThan(s.hero.relicCD[0], 9 - d.watch.perfectCharge + 0.1)
        // pe telefon nu se schimbă nimic
        let p = GameSim(mode: .camp, mission: MissionConfig(zone: "galerii", difficulty: "scanteie", threat: 1, seed: 1), loadout: .starter); p.telegraph(.circle(1.5), at: p.hero.pos, windup: 0.3, damage: 10, owner: nil); p.step(1.0 / 60, i); XCTAssertEqual(p.hero.warpT, 0)
    }
}
