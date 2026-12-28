import XCTest
@testable import VatraCore

/// Criteriile L: fiecare obiect secret se obține prin ceea ce face jucătorul, iar aceeași faptă făcută altfel nu îl dă.
final class SecretTests: XCTestCase {
    let d = GameData.shared, dt = 1.0 / 30
    func hero(_ power: Double, _ relics: [String?] = [nil, nil, nil]) -> Loadout { var l = BotRun.gear(power: power); l.relics = relics; return l }
    func got(_ s: GameSim) -> [String] { s.drainRewards().compactMap { if case .secret(let id) = $0 { id } else { nil } } }
    /// O luptă adevărată cu bossul: eroul intră în cameră, bossul se trezește, `f` hotărăște ce apasă jucătorul.
    func duel(_ boss: String, relics: [String?] = [nil, nil, nil], prepare: (GameSim, Int) -> Void = { _, _ in }, finish: (GameSim, Int) -> Void, touch: Bool = false, roll: Bool = false, slow: Bool = false) -> [String] {
        let z = (d.zones + d.hiddenZones).first { $0.boss == boss }!, m = MissionConfig(zone: z.id, difficulty: "scanteie", threat: 1, seed: 11)
        let s = GameSim(mode: .mission, mission: m, loadout: hero(8, relics)), e = s.enemies.firstIndex { $0.boss != nil }!
        s.hero.pos = s.enemies[e].pos + Vec2(0, 3)
        for _ in 0..<150 { s.hero.invulnerable = 9; s.step(dt, Input()) }
        XCTAssertTrue(s.bossActive, boss)
        if roll { var i = Input(); i.roll = true; i.move = Vec2(1, 0); s.step(dt, i) }
        if touch { s.hero.invulnerable = 0; s.hero.dashT = 0; s.hero.hp = s.stats.maxHP; for _ in 0..<40 where s.track.untouched { s.damageHero(1, from: .zero); s.hero.invulnerable = 0 } }
        if slow { s.track.bossTime = 500 }
        s.enemies[e].phase = s.enemies[e].boss!.phases.count - 1; s.enemies[e].hp = 1; s.enemies[e].invulnerable = 0; s.enemies[e].state = .chase
        prepare(s, e); finish(s, e)
        XCTAssertFalse(s.enemies[e].alive, boss)
        return got(s)
    }
    func testBossSecrets() {
        let blade: (GameSim, Int) -> Void = { $0.hurt($1, 1e6, .melee) }, arrow: (GameSim, Int) -> Void = { $0.hurt($1, 1e6, .ranged) }, relic: (GameSim, Int) -> Void = { $0.hurt($1, 1e6, .relic) }
        XCTAssertEqual(duel("matca", finish: blade), ["neatins"]); XCTAssertEqual(duel("matca", finish: blade, touch: true), [])
        XCTAssertEqual(duel("ocnasul", finish: arrow), ["ochiul"]); XCTAssertEqual(duel("ocnasul", finish: blade), [])
        XCTAssertEqual(duel("mesterul", finish: blade), ["clipa"]); XCTAssertEqual(duel("mesterul", finish: blade, slow: true), [])
        XCTAssertEqual(duel("stingatorul", finish: relic), ["felinarul_stins"]); XCTAssertEqual(duel("stingatorul", finish: blade), [])
        XCTAssertEqual(duel("crivatul", prepare: { $0.enemies[$1].burnT = 2 }, finish: blade), ["brici"]); XCTAssertEqual(duel("crivatul", finish: blade), [])
        XCTAssertEqual(duel("ceasornicareasa", finish: blade), ["radacina"]); XCTAssertEqual(duel("ceasornicareasa", finish: blade, roll: true), [])
        XCTAssertEqual(duel("dintaiul", prepare: { s, _ in s.hero.hp = s.stats.maxHP * 0.1 }, finish: blade), ["suflarea"]); XCTAssertEqual(duel("dintaiul", prepare: { s, _ in s.hero.hp = s.stats.maxHP }, finish: blade), [])
        XCTAssertEqual(duel("gradinarul", finish: blade), ["samburele"]); XCTAssertEqual(duel("garbovul", finish: blade), [])
    }
    /// Pragul de timp și condițiile de la boși se pot atinge și de un jucător obișnuit, nu doar în teorie.
    func testTheClockCanBeBeaten() {
        let lock = NSLock(); nonisolated(unsafe) var n = 0
        _ = parallel(24) { k in
            let m = MissionConfig(zone: "forja", difficulty: "scanteie", threat: 1, seed: UInt64(k + 1)), s = GameSim(mode: .mission, mission: m, loadout: BotRun.gear(power: m.power() + 9, seed: UInt64(k)))
            var b = Bot(seed: UInt64(k), skill: 0.9), hit = false
            while s.outcome == .running, s.time < 900 { s.step(1.0 / 30, b.input(s, 1.0 / 30)); s.events.removeAll(); for r in s.drainRewards() { if case .secret("clipa") = r { hit = true } } }
            if hit { lock.lock(); n += 1; lock.unlock() }; return nil
        }
        XCTAssertGreaterThanOrEqual(n, 3, "prea greu de prins")
    }
    /// Pietrele cu semne: ordinea e desenată în camera ascunsă, iar o greșeală o ia de la capăt.
    func testStones() {
        let seeds = (1...60 as ClosedRange<UInt64>).filter { Dungeon.generate(MissionConfig(zone: "galerii", difficulty: "scanteie", threat: 1, seed: $0)).rooms.contains { $0.kind == "puzzle" } }
        XCTAssertGreaterThanOrEqual(seeds.count, 40, "camera apare des"); guard let seed = seeds.first else { return }
        for q in seeds {
            let g = Dungeon.generate(MissionConfig(zone: "galerii", difficulty: "scanteie", threat: 1, seed: q))
            XCTAssertEqual(g.objects.filter { $0.kind == .runestone }.map(\.tag).sorted(), [0, 1, 2, 3], "seed \(q)")
            XCTAssertTrue(g.objects.contains { $0.kind == .stela && $0.tag == Dungeon.orderTag }, "seed \(q): lipsește ordinea")
        }
        func play(_ order: (([Int]) -> [Int])) -> [String] {
            let s = GameSim(mode: .mission, mission: MissionConfig(zone: "galerii", difficulty: "scanteie", threat: 1, seed: seed), loadout: hero(5)); s.enemies.removeAll()
            for t in order(s.stoneOrder) { // chiar lovește piatra cu arma
                let k = s.props.firstIndex { $0.kind == .runestone && $0.tag == t }!, p = s.props[k].pos
                let side = IPoint.dirs.map { $0.center - Vec2(0.5, 0.5) }.first { v in s.dungeon.walkable(p + v * 1.0) }!
                s.hero.pos = p + side * 0.9; s.hero.vel = .zero
                var i = Input(); i.attack = true; i.move = side * -0.01
                let n = s.track.order.count, was = s.props[k].used
                for _ in 0..<30 { s.hero.facing = (side * -1).angle; s.hero.pos = p + side * 0.9; s.step(dt, i); i.attack = false; if s.props[k].used != was || s.track.order.count != n { break } }
                for _ in 0..<25 { s.step(dt, Input()) }
            }
            return got(s)
        }
        XCTAssertEqual(play { $0 }, ["cantatoarea"]); XCTAssertEqual(play { $0.reversed() }, [])
        XCTAssertEqual(play { [$0[1]] + $0 }, ["cantatoarea"], "după o greșeală se poate încerca din nou")
        let s = GameSim(mode: .mission, mission: MissionConfig(zone: "galerii", difficulty: "scanteie", threat: 1, seed: seed), loadout: hero(5)), st = s.props.first { $0.kind == .stela && $0.tag == Dungeon.orderTag }!
        XCTAssertEqual(s.inscription(st).signs, s.stoneOrder)
    }
    /// Camera din spatele camerei: două ziduri crăpate, apoi cufărul vechi.
    func testVault() {
        let seeds = (1...60 as ClosedRange<UInt64>).filter { Dungeon.generate(MissionConfig(zone: "ghetar", difficulty: "scanteie", threat: 1, seed: $0)).objects.contains { $0.kind == .ancient } }
        XCTAssertGreaterThanOrEqual(seeds.count, 30); guard let q = seeds.first else { return }
        let s = GameSim(mode: .mission, mission: MissionConfig(zone: "ghetar", difficulty: "scanteie", threat: 1, seed: q), loadout: hero(5)); s.enemies.removeAll()
        let k = s.props.firstIndex { $0.kind == .ancient }!, side = IPoint.dirs.map { $0.center - Vec2(0.5, 0.5) }.first { s.dungeon.walkable(s.props[k].pos + $0) }!
        s.hero.pos = s.props[k].pos + side * 0.9
        for _ in 0..<60 { s.hero.pos = s.props[k].pos + side * 0.9; var i = Input(); i.interact = true; i.attack = true; s.hero.facing = (side * -1).angle; s.step(dt, i) }
        XCTAssertEqual(got(s), ["suspinul"])
    }
    func testWorldSecrets() {
        // lăzile din Stup
        for all in [true, false] {
            let q = (1...80 as ClosedRange<UInt64>).first { Dungeon.generate(MissionConfig(zone: "stup", difficulty: "scanteie", threat: 1, seed: $0)).objects.filter { $0.kind == .crate }.count >= 3 }!
            let s = GameSim(mode: .mission, mission: MissionConfig(zone: "stup", difficulty: "scanteie", threat: 1, seed: q), loadout: hero(5)), c = s.props.indices.filter { s.props[$0].kind == .crate }
            for k in all ? c : Array(c.dropFirst()) { s.breakCrate(k) }; s.finishMission(); XCTAssertEqual(got(s), all ? ["maldar"] : [])
        }
        // relicvele potrivite la ultima vatră din Arhivă
        for r in [["lumanare", "oglinda", "nisip"], ["nisip", "lumanare", "oglinda"], ["lumanare", "oglinda", "clopot"]] {
            let s = GameSim(mode: .mission, mission: MissionConfig(zone: "arhiva", difficulty: "scanteie", threat: 1, seed: 3), loadout: hero(5, r)); s.enemies.removeAll()
            for h in s.props.filter({ $0.kind == .hearth }) { s.hero.pos = h.pos + Vec2(0, 0.9); for _ in 0..<60 { var i = Input(); i.interact = true; s.step(dt, i) } }
            XCTAssertEqual(s.hearthsLit, 3); XCTAssertEqual(got(s), r.contains("nisip") ? ["condeiul"] : [])
        }
        // limbile Orologiului
        let o = GameSim(mode: .mission, mission: MissionConfig(zone: "orologiu", difficulty: "scanteie", threat: 1, seed: 3), loadout: hero(5)); o.enemies.removeAll(); XCTAssertFalse(o.hands.isEmpty)
        o.hero.pos = o.hands[0].pos + Vec2(0, 0.2)
        for k in 0..<5 {
            XCTAssertEqual(got(o), [], "\(k) din cinci"); let h = o.hands[0], e = o.spawn("muced", at: h.pos + Vec2.fromAngle(h.angle) * 1.2, room: 0, elite: nil, asleep: false); o.enemies[e].hp = 0.5; o.enemies[e].state = .chase
            for _ in 0..<60 where o.track.trapKills == k { o.hero.invulnerable = 9; o.enemies[e].pos = o.hands[0].pos + Vec2.fromAngle(o.hands[0].angle) * 1.2; o.step(dt, Input()) }
        }
        XCTAssertEqual(got(o), ["minutarul"])
        // liniștea de lângă vatra Inimii
        let i = GameSim(mode: .mission, mission: MissionConfig(zone: "inima", difficulty: "scanteie", threat: 1, seed: 3), loadout: hero(5)); i.enemies.removeAll()
        i.hero.pos = i.props.first { $0.kind == .hearth }!.pos + Vec2(0, 0.9); var act = Input(); act.interact = true
        for _ in 0..<60 { i.step(dt, act) }; for _ in 0..<Int(8 / dt) { i.step(dt, Input()) }; XCTAssertEqual(got(i), [], "încă nu")
        for _ in 0..<Int(6 / dt) { i.step(dt, Input()) }; XCTAssertEqual(got(i), ["tacerea"])
        // manechinul din tabără, cu lovituri adevărate
        let c = GameSim(mode: .camp, mission: MissionConfig(zone: "galerii", difficulty: "scanteie", threat: 1, seed: 3), loadout: hero(5)), dummy = c.enemies.firstIndex { $0.def.behavior == .dummy }!
        var find: [String] = []; act = Input(); act.attack = true
        for _ in 0..<Int(60 / dt) where find.isEmpty { c.hero.pos = c.enemies[dummy].pos + Vec2(0, 1); c.hero.facing = -Double.pi / 2; c.step(dt, act); find += got(c) }
        XCTAssertEqual(find, ["paiele"])
        // zece etaje fără poțiune; o poțiune o ia de la capăt
        for drink in [false, true] {
            var s = GameSim(mode: .mission, mission: .depth(1, seed: 5), loadout: hero(5)), all: [String] = []
            for f in 1...10 { if drink && f == 6 { s.track.drank = true }; s.finishMission(); all += got(s); if f < 10 { s = s.descend() } }
            XCTAssertEqual(all, drink ? [] : ["setea"])
        }
    }
    /// Labirintul se poate termina fără nicio victimă: un jucător care doar merge și se rostogolește.
    func testPeacefulLabyrinth() {
        var calm = BotRun.gear(power: 14); calm.relics = [nil, nil, nil]
        let ok = parallel(12) { [calm] k in
            let m = MissionConfig(zone: "galerii", difficulty: "scanteie", threat: 1, seed: UInt64(k + 1), kind: .labirint), s = GameSim(mode: .mission, mission: m, loadout: calm); var last = 0.0, n = 0
            while s.outcome == .running, s.time < 600 {
                // merge la cea mai apropiată vatră, pas cu pas pe harta distanțelor
                let f = s.dungeon.flood(from: s.hero.pos), w = s.dungeon.width; func at(_ p: IPoint) -> Int { let v = f[p.y * w + p.x]; return v < 0 ? .max : v }
                var i = Input(); let goals = s.props.filter { $0.kind == .exit || $0.kind == .hearth && !$0.used }.map(\.pos)
                if var c = goals.min(by: { at($0.tile) < at($1.tile) })?.tile, at(c) != .max { while at(c) > 1 { guard let p = IPoint.dirs.map({ c + $0 }).min(by: { at($0) < at($1) }), at(p) < at(c) else { break }; c = p }; if at(c) > 0 { i.move = (c.center - s.hero.pos).normalized } }
                i.interact = true; n += 1; if n % 40 == 0 { i.roll = true }; if s.hero.hp < s.stats.maxHP * 0.5 { i.potion = true }
                s.step(1.0 / 30, i); s.events.removeAll(); last = s.time
            }
            if s.outcome != .victory || s.track.slain > 0 { print("PACE", k, s.outcome, s.kills, s.track.slain, s.hearthsLit, s.time) }; return s.outcome == .victory && s.track.slain == 0 && s.drainRewards().contains { if case .secret("pasnicul") = $0 { true } else { false } } && last > 0 ? "da" : nil
        }
        XCTAssertGreaterThanOrEqual(ok.count, 2, "se poate trece fără luptă")
    }
    /// L1–L3: destule secrete, fiecare cu o cale diferită și cu un indiciu în lume.
    func testDefinitions() {
        let l = d.secrets.items
        XCTAssertGreaterThanOrEqual(l.count, 15); XCTAssertEqual(Set(l.map(\.rule)).count, l.count, "căi diferite"); XCTAssertEqual(Set(l.map(\.id)), Set(d.secretItems.map(\.id)))
        for x in l where x.rule != .heart { XCTAssertGreaterThan(x.hint.count, 20, x.id) }
        for x in l { for r in x.relics ?? [] { XCTAssertNotNil(d.relic(r), r) }; if let b = x.boss { XCTAssertNotNil(d.boss(b)) } }
        var seen = Set<Int>()
        for z in d.zones { for q in 1...60 { let g = Dungeon.generate(MissionConfig(zone: z.id, difficulty: "scanteie", threat: 1, seed: UInt64(q))); seen.formUnion(g.objects.filter { $0.kind == .stela && $0.tag < Dungeon.orderTag }.map(\.tag)) } }
        for (k, x) in l.enumerated() where x.rule != .heart { XCTAssertTrue(seen.contains(k), "\(x.id): indiciul nu apare nicăieri") }
        // obiectele secrete nu cad din pradă și nu se vând
        var r = LootRoller(power: 20, rarity: [.comun: 0.3, .rar: 0.3, .unic: 0.3, .mitic: 0.1], seed: 3)
        for k in 0..<4000 { XCTAssertFalse(r.item(slot: Slot.allCases[k % 3]).definition().isSecret) }
        var s = SaveGame(); s.refreshMerchant(seed: 4); XCTAssertFalse(s.merchant.items.contains { $0.definition().isSecret })
    }
    /// L2: șapte secrete deschid zona ascunsă; ea se vede abia atunci și are propriul boss.
    func testHiddenZone() {
        var s = SaveGame(); XCTAssertFalse(d.zones.contains { $0.id == d.secrets.zone }); XCTAssertNotNil(d.boss(d.zone(d.secrets.zone).boss))
        for (k, x) in d.secrets.items.prefix(d.secrets.need).enumerated() { XCTAssertEqual(s.hiddenZoneOpen, false, "\(k)"); XCTAssertFalse(s.isUnlocked(zone: d.secrets.zone, difficulty: "scanteie")); s.apply(Reward.secret(x.id)) }
        XCTAssertTrue(s.hiddenZoneOpen); XCTAssertTrue(s.isUnlocked(zone: d.secrets.zone, difficulty: "scanteie")); XCTAssertFalse(s.isUnlocked(zone: d.secrets.zone, difficulty: "bezna"))
        XCTAssertGreaterThanOrEqual(d.boss("gradinarul")!.phases.count, 3)
        XCTAssertEqual(try JSONDecoder().decode(SaveGame.self, from: JSONEncoder().encode(s)).secrets, s.secrets)
    }
    /// Același secret găsit pe telefon și pe ceas, offline, rămâne unul singur; la renaștere nu se pierde și nu ocupă loc printre cele alese.
    func testSecretsAreNeverDoubledOrLost() {
        func find() -> [Reward] { let s = GameSim(mode: .mission, mission: MissionConfig(zone: "stup", difficulty: "scanteie", threat: 1, seed: 3), loadout: hero(5)); s.grant(d.secret("maldar")!); s.grant(d.secret("maldar")!); return s.drainRewards() }
        let a = find(); XCTAssertEqual(a.count, 2, "obiectul și însemnarea, o singură dată")
        var s = SaveGame(); a.forEach { s.apply($0) }
        var w = WatchState(device: "ceas"); let ev = find().map { w.record(.reward($0)) }; s.apply(batch: ev); s.apply(batch: ev)
        XCTAssertEqual(s.inventory.filter { $0.def == "maldar" }.count, 1); XCTAssertEqual(s.secrets, ["maldar"])
        XCTAssertFalse(s.choices.contains { $0.def == "maldar" }); let n = s.inventory.count; s.recycle("secret-maldar"); XCTAssertEqual(s.inventory.count, n, "nu se reciclează")
        s.xp = Formula.totalXP(toReach: d.rebirth.level) + 10; s.completed["\(d.zones.last!.id)-flacara-1"] = 1
        var l = LootRoller(power: 5, rarity: [.comun: 1], seed: 1); for _ in 0..<5 { s.apply(Reward.item(l.item(slot: .melee))) }
        XCTAssertTrue(s.canRebirth); XCTAssertTrue(s.rebirth(keep: Array(s.choices.map(\.id).prefix(d.rebirth.keep)), seed: 4))
        XCTAssertEqual(s.inventory.filter { $0.def == "maldar" }.count, 1); XCTAssertTrue(s.secrets.contains("maldar"))
        // un eveniment vechi de pe ceas, ajuns după renaștere
        s.apply(batch: [w.record(.reward(.secret("neatins")))]); XCTAssertTrue(s.secrets.contains("neatins"))
    }
}
