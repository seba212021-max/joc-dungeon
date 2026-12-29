import XCTest
@testable import VatraCore

final class SimTests: XCTestCase {
    let d = GameData.shared, dt = 1.0 / 60
    let m = MissionConfig(zone: "galerii", difficulty: "scanteie", threat: 1, seed: 5)
    func camp(_ l: Loadout = .starter) -> GameSim { let s = GameSim(mode: .camp, mission: m, loadout: l); s.enemies.removeAll(); return s }
    @discardableResult func foe(_ s: GameSim, _ id: String = "manechin", at o: Vec2 = Vec2(1.1, 0)) -> Int { s.spawn(id, at: s.hero.pos + o, room: 0, elite: nil, asleep: false) }
    func run(_ s: GameSim, _ t: Double, _ f: (inout Input) -> Void = { _ in }) -> [SimEvent] {
        var e: [SimEvent] = []
        for _ in 0..<Int(t / dt) { var i = Input(); f(&i); s.step(dt, i); e += s.drainEvents() }
        return e
    }
    func amounts(_ e: [SimEvent]) -> [Double] { e.compactMap { if case .hit(_, _, let a, let c, _, _) = $0, !c { return a }; return nil } }

    /// A1
    func testComboThirdHitIsStrongerAndResets() {
        let s = camp(); foe(s); s.hero.facing = 0
        var swings: [Int] = []
        for e in run(s, 1.35, { $0.attack = true }) { if case .swing(let c, _, _, _, _, _) = e { swings.append(c) } }
        XCTAssertEqual(Array(swings.prefix(3)), [0, 1, 2])
        let s2 = camp(); foe(s2); s2.hero.facing = 0
        let a = amounts(run(s2, 1.35) { $0.attack = true })
        if let lo = a.min(), let hi = a.max() { XCTAssertGreaterThan(hi, lo * 1.5) } else { XCTFail() }
        // o singură lovitură, pauză lungă, combo-ul revine la început
        let s3 = camp(); s3.step(dt, { var i = Input(); i.attack = true; return i }()); _ = run(s3, 2.5)
        XCTAssertEqual(s3.hero.combo, 0)
    }
    /// Un boss cu trei raze moare din spini chiar când îl lovește o rază: toate razele dispar deodată, fără citire în gol.
    func testBeamOwnerKilledByThornsRemovesAllBeams() {
        let s = camp(), k = foe(s, "muced", at: Vec2(1, 0)); s.enemies[k].hp = 0.1; s.hero.thorns = 50; s.hero.thornsT = 5
        for _ in 0..<3 { s.beams.append(SweepBeam(owner: s.enemies[k].id, angle: .pi, rate: 0, length: 9, width: 2, t: 3, damage: 5, pos: s.enemies[k].pos)) }
        s.updateBeams(dt)
        XCTAssertTrue(s.beams.isEmpty, "stăpânul a murit, razele trebuiau să dispară")
        s.updateBeams(dt)
    }
    /// A2
    func testArrowsAreConsumedAndRunOut() {
        let s = camp(); s.hero.arrows = 2
        let e = run(s, 3) { $0.shoot = true }
        XCTAssertEqual(s.hero.arrows, 0)
        XCTAssertEqual(e.filter { if case .shoot = $0 { return true }; return false }.count, 2)
        XCTAssertTrue(e.contains { if case .noArrows = $0 { return true }; return false })
        s.drop(.arrows(5), s.hero.pos); _ = run(s, 1.5); XCTAssertEqual(s.hero.arrows, 5)
    }
    /// A3
    func testRollMovesHasCooldownAndInvulnerability() {
        let s = camp(), p = s.hero.pos
        s.step(dt, { var i = Input(); i.roll = true; i.move = Vec2(-1, 0); return i }())
        let hp = s.hero.hp; s.damageHero(50, from: .zero); XCTAssertEqual(s.hero.hp, hp, "invulnerabil în rostogolire")
        _ = run(s, 0.5); XCTAssertGreaterThan(p.distance(s.hero.pos), 1.8)
        XCTAssertFalse(s.hero.rolling); XCTAssertGreaterThan(s.hero.rollCD, 0)
        s.step(dt, { var i = Input(); i.roll = true; return i }()); XCTAssertFalse(s.hero.rolling)
        s.damageHero(50, from: .zero); XCTAssertLessThan(s.hero.hp, hp)
    }
    /// A4
    func testPotion() {
        let s = camp()
        _ = run(s, 0.1) { $0.potion = true }; XCTAssertEqual(s.hero.potionCD, 0, "nu se consumă la viață plină")
        s.hero.hp = 10; _ = run(s, 2) { $0.potion = true }
        XCTAssertGreaterThan(s.hero.hp, s.stats.maxHP * 0.6); XCTAssertGreaterThan(s.hero.potionCD, 10)
    }
    /// A5
    func testRelicsUseEssenceAndCooldown() {
        var l = Loadout.starter; l.relics = ["toiag", "corn", nil]
        let s = camp(l); foe(s, at: Vec2(2, 0))
        _ = run(s, 0.1) { $0.relic = 0 }; XCTAssertEqual(s.hero.relicCD[0], 0, "fără esență nu merge")
        s.gainEssence(60); let e = run(s, 0.1) { $0.relic = 0 }
        XCTAssertEqual(s.hero.essence, 35, accuracy: 0.1); XCTAssertGreaterThan(s.hero.relicCD[0], 5); XCTAssertFalse(amounts(e).isEmpty)
        _ = run(s, 0.1) { $0.relic = 2 } // loc gol: fără efect
        let k = foe(s, "muced", at: Vec2(1.5, 0)); s.hero.essence = 0; s.enemies[k].hp = 1; s.hurt(k, 50, .melee); XCTAssertGreaterThan(s.hero.essence, 0)
    }
    func testEveryRelicWorksWithoutCrashing() {
        for r in d.relics {
            var l = Loadout.starter; l.relics = [r.id, nil, nil]
            let s = camp(l); for k in 0..<4 { foe(s, "muced", at: Vec2.fromAngle(Double(k)) * 1.8) }
            s.hero.essence = 100; let before = s.hero
            s.step(dt, { var i = Input(); i.relic = 0; return i }())
            XCTAssertGreaterThan(s.hero.relicCD[0], 0, r.id); XCTAssertEqual(s.hero.essence, before.essence - r.essence, accuracy: 0.01)
            _ = run(s, 4)
        }
    }
    func testEveryWeaponAndUniqueEffectRuns() {
        for i in d.items {
            var l = Loadout.starter; let it = Item(id: "u", def: i.id, rarity: .unic, power: 3)
            switch i.slot { case .melee: l.melee = it; case .ranged: l.ranged = it; case .armor: l.armor = it }
            let s = camp(l); s.hero.facing = 0
            for k in 0..<3 { foe(s, "manechin", at: Vec2(1.0 + Double(k) * 0.5, Double(k) * 0.4)) }
            var t = 0.0
            let e = run(s, 3) { t += 1; $0.attack = i.slot != .ranged; $0.shoot = i.slot == .ranged; $0.roll = Int(t) % 90 == 0 }
            XCTAssertFalse(amounts(e).isEmpty, i.id)
        }
    }
    func testEveryEnemyCanHurtTheHero() {
        let bad = parallel(d.enemies.count) { k in
            let def = self.d.enemies[k]; if def.behavior == .dummy || def.damage == 0 { return nil } // pecețile doar apără
            let s = self.camp(); s.spawn(def.id, at: s.hero.pos + Vec2(2.5, 0), room: 0, elite: nil, asleep: false)
            var hurt = false
            for _ in 0..<2400 where !hurt { s.step(self.dt, Input()); for e in s.drainEvents() { if case .heroHit = e { hurt = true } } }
            return hurt ? nil : def.id
        }
        XCTAssertEqual(bad, [])
    }
    func testElitesAreStronger() {
        for e in d.elites { let s = camp(); let a = s.enemies[foe(s, "muced")]; let k = s.spawn("muced", at: s.hero.pos, room: 0, elite: e, asleep: false); XCTAssertGreaterThan(s.enemies[k].maxHP, a.maxHP); XCTAssertGreaterThanOrEqual(s.enemies[k].damage, a.damage) }
    }
    /// D1: manechinul măsoară damage-ul și nu moare.
    func testDummyMeasuresDamage() {
        let s = GameSim(mode: .camp, mission: m, loadout: .starter)
        let k = s.enemies.firstIndex { $0.def.behavior == .dummy }!
        s.hero.pos = s.enemies[k].pos + Vec2(1.1, 0); s.hero.facing = .pi
        _ = run(s, 2) { $0.attack = true }
        XCTAssertGreaterThan(s.dummyDamage, 20); XCTAssertTrue(s.enemies.contains { $0.def.behavior == .dummy })
        _ = run(s, 4); XCTAssertEqual(s.dummyDamage, 0)
    }
    func testHiddenCampChest() {
        let s = GameSim(mode: .camp, mission: m, loadout: .starter, campChest: true)
        XCTAssertTrue(s.props.contains { $0.kind == .campChest })
        let c = (0..<s.dungeon.tiles.count).first { s.dungeon.tiles[$0] == .cracked }!
        s.breakThings(around: IPoint(c % s.dungeon.width, c / s.dungeon.width).center, radius: 1)
        XCTAssertFalse(s.dungeon.tiles.contains(.cracked), "peretele crăpat cade întreg")
    }
    /// C5: bossul trece prin toate fazele.
    func testBossGoesThroughAllPhases() {
        let bad = parallel(self.d.zones.count) { z in
            let m = MissionConfig(zone: self.d.zones[z].id, difficulty: "scanteie", threat: 1, seed: 77)
            let s = GameSim(mode: .mission, mission: m, loadout: BotRun.gear(power: m.power()))
            var b = Bot(seed: 1, skill: 0.9), phases: [Int] = [], won = false, big = 0
            while s.outcome == .running && s.time < 900 {
                s.step(1.0 / 30, b.input(s, 1.0 / 30))
                for e in s.drainEvents() { switch e { case .bossPhase(let p, _): phases.append(p); case .bossDefeated: won = true; case .telegraph(_, true): big += 1; default: break } }
            }
            return phases == Array(1..<self.d.boss(self.d.zones[z].boss)!.phases.count) && won && big > 5 ? nil : "\(m.zone) faze \(phases) învins \(won) avertizări \(big)"
        }
        XCTAssertEqual(bad, [])
    }
    /// C7: misiuni întregi, fără blocaje.
    func testBotFinishesMissionsInEveryZone() {
        let bad = parallel(100) { k in
            let m = MissionConfig(zone: self.d.zones[k % 10].id, difficulty: self.d.difficulties[(k / 10) % 5].id, threat: k % 6 + 1, seed: UInt64(k * 71 + 3))
            let r = BotRun.play(m, loadout: BotRun.gear(power: m.power() + 4, seed: UInt64(k)), skill: 0.9, limit: 900).0
            return r.outcome == .running ? "\(m) blocat" : nil
        }
        XCTAssertEqual(bad, [])
    }
    /// D2
    func testTutorialUnderSixtySeconds() {
        let s = GameSim(mode: .tutorial, mission: m, loadout: .starter); var b = Bot(seed: 2, skill: 0.6), steps: [TutorialStep] = []
        while s.outcome == .running && s.time < 120 { s.step(dt, b.input(s, dt)); for e in s.drainEvents() { if case .tutorial(let t) = e { steps.append(t) } } }
        XCTAssertEqual(steps, [.attack, .roll, .bow, .potion, .relic, .hearth, .done]); XCTAssertEqual(s.outcome, .victory); XCTAssertLessThan(s.time, 60)
    }
    /// Moartea în misiune nu ia nimic din ce s-a strâns.
    func testDeathKeepsRewards() {
        let s = GameSim(mode: .mission, mission: m, loadout: .starter)
        s.reward(.coins(12)); s.reward(.xp(30))
        for _ in 0..<3 { s.hero.invulnerable = 0; s.damageHero(99999, from: .zero); _ = run(s, 2) }
        XCTAssertEqual(s.outcome, .defeat); XCTAssertEqual(s.drainRewards(), [.coins(12), .xp(30)])
    }
    /// F1, F2
    func testWatchArena() {
        let bad = parallel(40) { k in
            let m = MissionConfig(zone: self.d.zones[k % 10].id, difficulty: "scanteie", threat: k % 6 + 1, seed: UInt64(k))
            let s = GameSim(mode: .arena, mission: m, loadout: BotRun.gear(power: m.power(), seed: UInt64(k)), tuning: .watch())
            var b = ThumbBot(seed: UInt64(k), skill: 0.6), most = 0 // un singur deget; atacul e automat
            while s.outcome == .running && s.time < 300 {
                s.step(1.0 / 60, b.input(s, 1.0 / 60)); most = max(most, s.enemies.filter { $0.alive }.count); s.events.removeAll()
            }
            if most > self.d.watch.maxEnemies { return "\(k): \(most) inamici" }
            if s.outcome == .running || s.time > self.d.watch.maxDuration + 3 { return "\(k): durată \(s.time)" }
            if s.outcome == .victory && s.time < self.d.watch.minDuration { return "\(k): prea scurt \(s.time)" }
            return s.kills == 0 ? "\(k): atacul automat nu merge" : nil
        }
        XCTAssertEqual(bad, [])
        let phone = GameSim(mode: .camp, mission: m, loadout: .starter), watch = GameSim(mode: .camp, mission: m, loadout: .starter, tuning: .watch())
        let a = phone.enemies[phone.spawn("muced", at: phone.hero.pos, room: 0, elite: nil, asleep: false)], b = watch.enemies[watch.spawn("muced", at: watch.hero.pos, room: 0, elite: nil, asleep: false)]
        XCTAssertLessThan(b.speed, a.speed); XCTAssertGreaterThan(b.windup, a.windup)
        phone.damageHero(40, from: .zero); watch.damageHero(40, from: .zero); XCTAssertGreaterThan(watch.hero.hp, phone.hero.hp)
    }
    /// O explozie în lanț nu dă de două ori prada aceluiași dușman.
    func testEnemyDiesOnlyOnce() {
        let s = camp(); let e = foe(s); s.enemies[e].hp = 1
        s.kill(e, .zero); s.kill(e, .zero); s.hurt(e, 50, .melee)
        XCTAssertEqual(s.kills, 1); XCTAssertEqual(s.drainEvents().filter { if case .enemyDied = $0 { return true }; return false }.count, 1)
    }
    /// Bossul adormit nu poate fi lovit din ușă.
    func testSleepingBossCannotBeHurt() {
        let s = GameSim(mode: .mission, mission: m, loadout: .starter), b = s.enemies.firstIndex { $0.boss != nil }!
        s.hurt(b, 500, .ranged); XCTAssertEqual(s.enemies[b].hp, s.enemies[b].maxHP)
        s.enemies[b].state = .chase; s.hurt(b, 500, .ranged); XCTAssertLessThan(s.enemies[b].hp, s.enemies[b].maxHP)
    }
    /// Schimbarea armei în misiune se aplică imediat, dar nu umple tolba.
    func testEquipDuringMissionKeepsArrows() {
        let s = GameSim(mode: .mission, mission: m, loadout: .starter); s.hero.arrows = 2
        var l = Loadout.starter; l.melee = Item(id: "x", def: "barda", rarity: .unic, power: 20); let old = s.stats.meleeDamage
        s.equip(l); XCTAssertEqual(s.hero.arrows, 2); XCTAssertGreaterThan(s.stats.meleeDamage, old)
        let c = camp(); c.hero.arrows = 2; c.equip(l); XCTAssertEqual(c.hero.arrows, d.rules.world.campArrows)
    }
    /// Prada de pe jos nu se pierde la înfrângere.
    func testGroundLootSurvivesDefeat() {
        let s = GameSim(mode: .arena, mission: m, loadout: .starter, tuning: .watch())
        s.pickups.append(Pickup(id: 9999, kind: .coin(7), pos: s.hero.pos + Vec2(3, 0), vel: .zero))
        s.hero.invulnerable = 0; s.damageHero(99999, from: .zero); _ = run(s, 3)
        XCTAssertEqual(s.outcome, .defeat); XCTAssertGreaterThanOrEqual(s.earned.coins, 7)
    }
    /// Vibrația vine și înaintea săgeților și a șarjelor, nu doar a zonelor de pe jos.
    func testWarningForProjectilesAndCharges() {
        for id in ["archer", "charger", "lunger"].compactMap({ b in d.enemies.first { "\($0.behavior)" == b }?.id }) {
            let s = GameSim(mode: .camp, mission: m, loadout: .starter, tuning: .watch()); s.enemies.removeAll(); s.spawn(id, at: s.hero.pos + Vec2(2.5, 0), room: 0, elite: nil, asleep: false)
            var warn = -1.0, hit = -1.0
            var still = Input() // degetul abia mișcat: eroul nu lovește, deci nu îi întrerupe
            for k in 0..<600 where hit < 0 { s.hero.hp = s.stats.maxHP; still.move = Vec2(k % 2 == 0 ? 0.06 : -0.06, 0); s.step(1.0 / 30, still); for e in s.drainEvents() { if case .warn = e, warn < 0 { warn = s.time }; if case .heroHit = e { hit = s.time } } }
            XCTAssertGreaterThan(warn, 0, id); XCTAssertGreaterThan(hit, warn, id)
        }
    }
    func testRomanianCounts() {
        XCTAssertEqual([0, 1, 2, 19, 20, 101, 119, 120].map { Ro.count($0, "monedă", "monede") }, ["0 monede", "1 monedă", "2 monede", "19 monede", "20 de monede", "101 monede", "119 monede", "120 de monede"])
    }
    /// F4: avertizarea haptică vine înainte de lovitură.
    func testWarningComesBeforeHit() {
        let s = GameSim(mode: .camp, mission: m, loadout: .starter, tuning: .watch()); s.spawn("muced", at: s.hero.pos + Vec2(1, 0), room: 0, elite: nil, asleep: false)
        var warn = -1.0, hit = -1.0
        for _ in 0..<900 where hit < 0 { s.step(dt, Input()); s.enemies.indices.forEach { s.enemies[$0].hp = s.enemies[$0].maxHP }; for e in s.drainEvents() { if case .warn = e, warn < 0 { warn = s.time }; if case .heroHit = e { hit = s.time } } }
        XCTAssertGreaterThan(warn, 0); XCTAssertGreaterThan(hit, warn + 0.15)
    }
}
