import XCTest
@testable import VatraCore

/// Criteriile J: obiecte, relicve, Mitic, seturi, rune, combinații, rune cu preț.
final class GearTests: XCTestCase {
    let d = GameData.shared, dt = 1.0 / 60, m = MissionConfig(zone: "galerii", difficulty: "scanteie", threat: 1, seed: 5)
    func camp(_ fx: FXMap = [:], relic: String? = nil) -> GameSim { var l = Loadout.starter; l.bonus = fx; l.relics = [relic, nil, nil]; let s = GameSim(mode: .camp, mission: m, loadout: l); s.enemies.removeAll(); s.hero.facing = 0; s.hero.essence = 100; return s }
    @discardableResult func foe(_ s: GameSim, _ id: String = "muced", at o: Vec2 = Vec2(1.1, 0), hp: Double = 1e6) -> Int { let e = s.spawn(id, at: s.hero.pos + o, room: 0, elite: nil, asleep: false); s.enemies[e].hp = hp; s.enemies[e].maxHP = hp; s.enemies[e].state = .chase; return e }
    @discardableResult func run(_ s: GameSim, _ t: Double, _ f: (inout Input) -> Void = { _ in }) -> [SimEvent] { var e: [SimEvent] = []; for _ in 0..<Int(t / dt) { var i = Input(); f(&i); s.step(dt, i); e += s.drainEvents() }; return e }

    /// J1–J6: cantități și structură.
    func testAmounts() {
        XCTAssertGreaterThanOrEqual(d.items.filter { !$0.isSecret }.count, 50); XCTAssertGreaterThanOrEqual(d.relics.count, 25)
        XCTAssertGreaterThanOrEqual(d.items.filter { $0.mythicFX != nil }.count, 10); XCTAssertGreaterThanOrEqual(d.runes.count, 45)
        XCTAssertGreaterThanOrEqual(d.runes.filter(\.isRare).count, 10); XCTAssertGreaterThanOrEqual(d.runes.filter { $0.price != nil }.count, 5)
        XCTAssertGreaterThanOrEqual(d.sets.count, 6); XCTAssertGreaterThanOrEqual(d.combos.count, 10)
        XCTAssertEqual(Set(d.relics.map(\.kind)).count, d.relics.count, "fiecare relicvă face altceva")
        for s in d.sets { XCTAssertEqual(Set(s.items.map { d.item($0)!.slot }).count, 3, s.id) }
        XCTAssertEqual(Set(d.combos.map { Set($0.runes) }).count, d.combos.count)
        for c in d.combos { XCTAssertEqual(c.runes.count, 2); for r in c.runes { XCTAssertNotNil(d.rune(r), r) } }
        for i in d.items { XCTAssertEqual(i.mythicFX == nil, i.mythicName == nil); XCTAssertEqual(i.mythicFX == nil, i.mythicDesc == nil) }
        XCTAssertEqual(Set(d.items.flatMap { [$0.name, $0.uniqueName] + [$0.mythicName].compactMap { $0 } }).count, d.items.count * 2 + d.items.filter { $0.mythicName != nil }.count, "nume diferite")
    }
    /// Fiecare combinație poate fi purtată: cele două rune încap pe piese diferite sau pe locuri diferite.
    func testCombosCanBeWorn() {
        for c in d.combos {
            let a = d.rune(c.runes[0])!, b = d.rune(c.runes[1])!
            var l = Loadout.starter
            func put(_ r: RuneDef, _ s: Slot) { let x = RuneSlot(options: [r.id], chosen: r.id, tier: 1); switch s { case .melee: l.melee.slots.append(x); case .ranged: l.ranged.slots.append(x); case .armor: l.armor.slots.append(x) } }
            put(a, a.slots[0]); XCTAssertFalse(l.combos().contains { $0.id == c.id }); put(b, b.slots[0])
            XCTAssertTrue(l.combos().contains { $0.id == c.id }); for (f, v) in c.fx { XCTAssertGreaterThanOrEqual(HeroStats(l).all[f] ?? 0, v - 1e-9) }
        }
    }
    func testSetsGiveBonusAtTwoAndThree() {
        for s in d.sets {
            var l = Loadout.starter; func wear(_ id: String) { let i = Item(id: id, def: id, rarity: .comun, power: 1); switch d.item(id)!.slot { case .melee: l.melee = i; case .ranged: l.ranged = i; case .armor: l.armor = i } }
            l.melee = Item(id: "a", def: "barda", rarity: .comun, power: 1); l.ranged = Item(id: "b", def: "repetitor", rarity: .comun, power: 1); l.armor = Item(id: "c", def: "blana", rarity: .comun, power: 1)
            XCTAssertTrue(l.synergy().isEmpty); wear(s.items[0]); XCTAssertTrue(l.synergy().isEmpty); wear(s.items[1]); XCTAssertEqual(l.synergy(), s.two); wear(s.items[2])
            XCTAssertEqual(l.synergy(), s.two.merging(s.three, uniquingKeysWith: +))
        }
    }
    /// J2: Miticul apare doar de la Flacără în sus, foarte rar, doar pe obiectele care au varianta lui.
    func testMythicIsVeryRare() {
        func share(_ diff: String, _ luck: Double = 0) -> Double { var l = LootRoller(mission: MissionConfig(zone: "bolta", difficulty: diff, threat: 6, seed: 1), mythic: luck, seed: 9); let i = (0..<40000).map { _ in l.item() }; for x in i where x.rarity == .mitic { XCTAssertNotNil(x.definition().mythicFX) }; return Double(i.filter { $0.rarity == .mitic }.count) / 40000 }
        XCTAssertEqual(share("scanteie"), 0); let a = share("flacara"), b = share("infern"), c = share("infern", 1)
        XCTAssertGreaterThan(a, 0.0005); XCTAssertLessThan(b, 0.03); XCTAssertGreaterThan(b, a); XCTAssertGreaterThan(c, b * 1.4)
        let i = Item(id: "x", def: "sabia", rarity: .mitic, power: 3), x = i.definition()
        XCTAssertEqual(i.name(), x.mythicName); XCTAssertNotNil(i.effects()[.rollStrike]); XCTAssertNotNil(i.effects()[x.uniqueFX.keys.first!])
    }
    /// J4: treptele 4 și 5 cer obiecte Unice și Mitice; runele puternice apar mai rar.
    func testRuneTiersFollowRarity() {
        for (r, cap) in [(Rarity.comun, 3), (.rar, 3), (.unic, 4), (.mitic, 5)] {
            var s = SaveGame(); s.xp = Formula.totalXP(toReach: 50); s.apply(Reward.item(Item(id: "x", def: "sabia", rarity: r, power: 1, slots: [RuneSlot(options: ["arsura"])])))
            for _ in 0..<cap { XCTAssertTrue(s.investRune(item: "x", slot: 0, rune: "arsura")) }; XCTAssertFalse(s.investRune(item: "x", slot: 0, rune: "arsura"))
        }
        var l = LootRoller(power: 5, rarity: [.rar: 1], seed: 3), n: [String: Int] = [:]
        for _ in 0..<6000 { for s in l.item(slot: .melee).slots { for o in s.options { n[o, default: 0] += 1 } } }
        XCTAssertLessThan(Double(n["jertfa"]!), Double(n["arsura"]!) * 0.85); XCTAssertGreaterThan(n["jertfa"]!, 0)
    }
    /// J6: prețul e scris pe rună și se simte.
    func testPricedRunes() {
        for r in d.runes { if let p = r.price { XCTAssertFalse(p.isEmpty); XCTAssertFalse(r.priceText!.isEmpty); let i = Item(id: "x", def: d.items.first { r.slots.contains($0.slot) }!.id, rarity: .comun, power: 1, slots: [RuneSlot(options: [r.id], chosen: r.id, tier: 1)]); for (f, _) in p { XCTAssertNotNil(i.effects()[f]) } } }
        let a = camp([.bloodCost: 0.02]), hp = a.hero.hp; let ae = foe(a); a.enemies[ae].damage = 0; run(a, 1) { $0.attack = true }; XCTAssertLessThan(a.hero.hp, hp)
        a.hero.hp = 9; run(a, 8) { $0.attack = true }; XCTAssertGreaterThan(a.hero.hp, 0, "prețul de sânge nu omoară")
        let x = camp(), y = camp([.taken: 0.5]); x.damageHero(20, from: .zero); y.damageHero(20, from: .zero); XCTAssertEqual(y.stats.maxHP - y.hero.hp, (x.stats.maxHP - x.hero.hp) * 1.5, accuracy: 0.01)
    }
    /// J5: combinația se descoperă în luptă, o singură dată, și rămâne în salvare.
    func testComboDiscovery() {
        var l = Loadout.starter; l.melee.slots = [RuneSlot(options: ["arsura"], chosen: "arsura", tier: 1), RuneSlot(options: ["ger"], chosen: "ger", tier: 1)]
        let s = GameSim(mode: .mission, mission: m, loadout: l); let e = s.spawn("muced", at: s.hero.pos + Vec2(1, 0), room: 0, elite: nil, asleep: false)
        s.hurt(e, 1e9, .melee); let k = s.spawn("muced", at: s.hero.pos + Vec2(1, 0), room: 0, elite: nil, asleep: false); s.hurt(k, 1e9, .melee)
        let r = s.drainRewards().filter { $0 == .combo("abur") }; XCTAssertEqual(r.count, 1)
        var g = SaveGame(); XCTAssertTrue(g.apply(r[0])); XCTAssertFalse(g.apply(r[0])); XCTAssertEqual(g.combos, ["abur"])
    }
    /// J7: fiecare efect din date schimbă ceva măsurabil într-o luptă identică.
    func testEveryEffectChangesSomething() {
        let outside: Set<FX> = [.luck, .mythicLuck, .discount, .runePoints, .headstart, .ash, .drops, .lives, .lastStand] // verificate separat, în afara luptei
        var used = Set<FX>()
        for i in d.items { used.formUnion((i.fx ?? [:]).keys); used.formUnion(i.uniqueFX.keys); used.formUnion((i.mythicFX ?? [:]).keys) }
        for r in d.runes { used.insert(r.fx); used.formUnion((r.price ?? [:]).keys) }
        for c in d.combos { used.formUnion(c.fx.keys) }; for s in d.sets { used.formUnion(s.two.keys); used.formUnion(s.three.keys) }
        for n in d.rebirth.nodes { used.insert(n.fx) }
        XCTAssertEqual(used.union(outside), Set(FX.allCases), "efecte nefolosite sau neverificate")
        let list = Array(used.subtracting(outside)).sorted { $0.rawValue < $1.rawValue }
        let print0 = fingerprint(nil), sharp = fingerprint(.crit)
        let bad = parallel(list.count) { k in self.fingerprint(list[k]) == (list[k] == .critDamage ? sharp : print0) ? list[k].rawValue : nil }
        XCTAssertEqual(bad, [])
    }
    private func fingerprint(_ f: FX?) -> String {
        let whole: Set<FX> = [.pierce, .multishot, .arrows]
        var fx: FXMap = [.burn: 0.2, .poison: 0.2, .frost: 0.4, .chain: 0.3, .blastArrow: 0]
        fx[.blastArrow] = nil; if f == .critDamage { fx[.crit] = 0.4 }
        if let f { fx[f, default: 0] += whole.contains(f) ? 3 : f == .homing ? 6 : f == .emberShots ? 2 : 0.4 }
        var l = Loadout.starter; l.bonus = fx; l.relics = ["corn", "toiag", nil]; l.melee.rarity = .rar
        let s = GameSim(mode: .mission, mission: m, loadout: l); s.lives = 99
        for k in 0..<7 { foe(s, k % 3 == 2 ? "pandar" : "muced", at: Vec2.fromAngle(Double(k)) * 2.5, hp: k < 3 ? 90 : 5000) }
        for k in s.enemies.indices.suffix(7) { s.enemies[k].damage *= 0.3 }; s.enemies[s.enemies.count - 1].elite = d.elites[0]
        var t = 0, trace = 0.0
        for _ in 0..<1500 { t += 1; var i = Input(); let q = (t / 70) % 5; i.move = q == 1 || q == 4 ? .zero : Vec2.fromAngle(Double(t) / 40) * 0.8; i.attack = q < 2 || q == 4; i.shoot = q == 2; i.roll = q == 3; if t % 60 == 1 { s.hero.hp = s.stats.maxHP * (t % 280 < 140 ? 0.4 : 0.9); s.hero.essence = max(s.hero.essence, 30) }; i.potion = t % 30 == 0; i.relic = t % 30 == 0 ? 1 : nil; if q == 3, t % 70 == 2 { s.fire(from: s.hero.pos + Vec2(-0.2, 0), angle: 0, speed: 0.1, damage: 1, owner: nil) }; s.step(dt, i); trace += s.hero.essence + s.enemies.reduce(0) { $0 + $1.hp } * 0.01 + s.hero.hp / s.stats.maxHP * 7 + s.hero.shield + s.hero.relicCD[1] * 3 + s.hero.potionCD + s.hero.warpT }
        return String(format: "%.4f %.4f %.4f %d %d %d %.3f %.3f", s.hero.hp / s.stats.maxHP, s.hero.pos.x, s.hero.essence, s.hero.arrows, s.earned.xp, s.earned.coins, s.enemies.reduce(0) { $0 + $1.hp }, s.hero.relicCD[1]) + " \(s.kills) \(trace)"
    }
    // MARK: Efectele care schimbă stilul
    func testStyleEffects() {
        // rostogolirea lovește
        let a = camp([.rollStrike: 1]); let e = foe(a); run(a, 0.4) { $0.roll = true; $0.move = Vec2(1, 0) }; XCTAssertLessThan(a.enemies[e].hp, 1e6)
        // poțiunea explodează
        let b = camp([.potionNova: 3]); let f = foe(b, at: Vec2(2, 0)); b.hero.hp = 20; run(b, 0.1) { $0.potion = true }; XCTAssertLessThan(b.enemies[f].hp, 1e6)
        // a treia lovitură trage dușmanii spre erou
        let c = camp([.gravity: 2]); let g = foe(c, "manechin", at: Vec2(3, 0)); c.enemies[g].speed = 0; run(c, 2.2) { $0.attack = true }; XCTAssertLessThan(c.enemies[g].pos.distance(c.hero.pos), 2.6)
        // eschiva prin pericol încetinește lumea, nu și eroul
        let w = camp([.timeWarp: 2]); w.step(dt, { var i = Input(); i.roll = true; return i }()); w.damageHero(10, from: .zero); XCTAssertGreaterThan(w.hero.warpT, 1.9)
        w.fire(from: w.hero.pos + Vec2(0, -3), angle: 1.57, speed: 10, damage: 1, owner: nil); let p = w.projectiles[0].pos; run(w, 0.1); XCTAssertLessThan(w.projectiles[0].pos.distance(p), 0.5)
        // săgeți de esență: merg și cu tolba goală
        let q = camp([.emberShots: 3]); q.hero.arrows = 0; let ev = run(q, 0.1) { $0.shoot = true }; XCTAssertTrue(ev.contains { if case .shoot = $0 { return true }; return false }); XCTAssertEqual(q.hero.essence, 97, accuracy: 0.01)
        // săgețile se întorc și lovesc a doua oară
        let r = camp([.boomerang: 1]); foe(r, "manechin", at: Vec2(3, 0)); let hits = run(r, 0.9) { $0.shoot = r.time < 0.05 }.filter { if case .hit = $0 { return true }; return false }.count; XCTAssertGreaterThanOrEqual(hits, 2)
        // scut și licurici la fiecare dușman ucis
        let k = camp([.killShield: 0.1, .wispOnKill: 1]); let z = foe(k); k.hurt(z, 1e9, .melee); XCTAssertEqual(k.hero.shield, k.stats.maxHP * 0.1, accuracy: 0.01); XCTAssertEqual(k.wisps.count, 1)
        // frenezia se adună și se stinge
        let y = camp([.frenzy: 0.05]); foe(y); run(y, 3) { $0.attack = true }; XCTAssertGreaterThan(y.hero.frenzy, 3); run(y, 3); XCTAssertEqual(y.hero.frenzy, 0)
        // otrava trece mai departe
        let o = camp([.plague: 1, .poison: 0.5]); let o1 = foe(o), o2 = foe(o, at: Vec2(2.4, 0)); o.hurt(o1, 5, .melee); o.hurt(o1, 1e9, .melee); XCTAssertGreaterThan(o.enemies[o2].poisonT, 0)
        // foc și gheață: abur în jur
        let v = camp([.steam: 1, .burn: 0.3, .frost: 1]); let v1 = foe(v), v2 = foe(v, at: Vec2(2.2, 0)); v.hurt(v1, 5, .melee); XCTAssertLessThan(v.enemies[v2].hp, 1e6)
    }
    // MARK: Relicvele noi
    func testNewRelics() {
        func use(_ id: String, _ t: Double = 0.1, _ setup: (GameSim) -> Void) -> GameSim { let s = camp(relic: id); setup(s); s.step(dt, { var i = Input(); i.relic = 0; return i }()); run(s, t); return s }
        let mirror = use("oglinda") { s in self.foe(s, at: Vec2(5, 0)); s.fire(from: s.hero.pos + Vec2(4, 0), angle: .pi, speed: 12, damage: 9, owner: nil) }; run(mirror, 0.6); XCTAssertEqual(mirror.hero.hp, mirror.stats.maxHP); XCTAssertLessThan(mirror.enemies[0].hp, 1e6)
        let root = use("ghem", 1) { self.foe($0, at: Vec2(3, 0)) }; XCTAssertEqual(root.enemies[0].state, .stunned); XCTAssertGreaterThan(root.enemies[0].poisonT, 0)
        let ghost = use("ulcior") { _ in }; ghost.damageHero(50, from: .zero); XCTAssertEqual(ghost.hero.hp, ghost.stats.maxHP)
        let drum = camp(relic: "toba"); foe(drum, "manechin", at: Vec2(2, 0)); XCTAssertEqual(run(drum, 4) { $0.relic = drum.time < 0.05 ? 0 : nil }.filter { if case .shockwave = $0 { return true }; return false }.count, 4)
        let hook = use("carlig", 0.7) { self.foe($0, at: Vec2(4.5, 0)) }; XCTAssertLessThan(hook.enemies[0].pos.distance(hook.hero.pos), 2.2)
        XCTAssertGreaterThan(use("nisip") { _ in }.hero.warpT, 3)
        let totem = use("totem", 3) { self.foe($0, "manechin", at: Vec2(3, 0)) }; XCTAssertGreaterThan(totem.dummyDamage, 0); XCTAssertTrue(totem.wisps[0].totem)
        let from = Vec2.zero, blink = use("pana") { _ in }; _ = from; XCTAssertGreaterThan(blink.hero.pos.distance(camp().hero.pos), 1.5)
        let rage = use("potir") { _ in }; XCTAssertLessThan(rage.hero.hp, rage.stats.maxHP); let r1 = foe(rage), c1 = camp(), r2 = foe(c1); rage.hurt(r1, 100, .relic); c1.hurt(r2, 100, .relic); XCTAssertLessThan(rage.enemies[r1].hp, c1.enemies[r2].hp)
        XCTAssertLessThan(use("steaua", 3) { self.foe($0, at: Vec2(3, 0)) }.enemies[0].hp, 1e6)
        let wave = use("scoica") { self.foe($0, at: Vec2(3, 0)); self.foe($0, at: Vec2(-3, 0)) }; XCTAssertLessThan(wave.enemies[0].hp, 1e6); XCTAssertEqual(wave.enemies[1].hp, 1e6)
        XCTAssertEqual(use("fluier") { _ in }.wisps.count, 3)
        let web = use("panza", 1) { self.foe($0, at: Vec2(1.5, 0)) }; XCTAssertLessThan(web.enemies[0].hp, 1e6); XCTAssertGreaterThan(web.enemies[0].frostT, 0)
        XCTAssertEqual(use("lumanare") { $0.hero.potionCD = 20 }.hero.potionCD, 0)
        let crown = use("coroana") { self.foe($0) }; run(crown, 0.3); crown.hero.invulnerable = 0; crown.damageHero(10, from: .zero, source: crown.enemies[0].id); XCTAssertLessThan(crown.enemies[0].hp, 1e6)
    }
    /// Zarurile nu pot produce o stare imposibilă, oricare ar fi relicva aleasă.
    func testDiceRunManyTimes() {
        let s = camp(relic: "zaruri"); for k in 0..<4 { foe(s, "muced", at: Vec2.fromAngle(Double(k)) * 3) }
        for _ in 0..<60 { s.hero.relicCD = [0, 0, 0]; s.hero.essence = 100; s.step(dt, { var i = Input(); i.relic = 0; return i }()); run(s, 0.3); XCTAssertTrue(s.hero.pos.x.isFinite); XCTAssertTrue(s.open(s.hero.pos, false)); XCTAssertGreaterThan(s.hero.hp, 0) }
    }
}
