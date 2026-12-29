import XCTest
@testable import VatraCore

final class RebirthTests: XCTestCase {
    let d = GameData.shared
    var def: RebirthDef { d.rebirth }
    func item(_ id: String, _ def: String = "barda", _ p: Int = 18) -> Item { var i = Item(id: id, def: def, rarity: .rar, power: p); i.isNew = false; return i }
    /// Un erou gata de renaștere.
    func ready() -> SaveGame {
        var s = SaveGame(); s.xp = Formula.totalXP(toReach: def.level + 3); s.coins = 777
        for z in d.zones { for k in ["scanteie", "flacara"] { s.missionCompleted(MissionConfig(zone: z.id, difficulty: k, threat: 1, seed: 1), seed: 1) } }
        for i in [item("a"), item("b", "arc", 17), item("c", "placi", 16), item("e", "barda", 12)] { s.apply(Reward.item(i)) }
        s.apply(Reward.relic("ochi")); s.secrets = ["x"]; s.combos = ["y"]; s.depthRecord = 14; s.arenaWins = 5; s.equip("a")
        return s
    }

    /// I1
    func testNeedsLevelAndLastZone() {
        XCTAssertEqual(def.level, 30); XCTAssertTrue(ready().canRebirth)
        var low = ready(); low.xp = Formula.totalXP(toReach: def.level) - 1; XCTAssertFalse(low.canRebirth); XCTAssertFalse(low.rebirth(keep: ["a", "b", "c"], seed: 1)); XCTAssertEqual(low.rebirths, 0)
        var z = ready(); for t in 1...6 { z.completed["\(d.zones.last!.id)-flacara-\(t)"] = nil }; XCTAssertFalse(z.canRebirth)
        var s = ready(); let old = s
        for bad in [[], ["a", "b"], ["a", "a", "b"], ["a", "b", "c", "e"], ["a", "b", "nimic"]] { XCTAssertFalse(s.rebirth(keep: bad, seed: 1)); XCTAssertEqual(s, old) }
    }
    /// I2, I5: ecranul arată exact ce se întâmplă.
    func testPreviewIsExactlyWhatHappens() {
        for keep in [["a", "b", "c"], ["a", "e", "b"], ["start-armor", "a", "e"]] {
            var s = ready(); let old = s, p = s.rebirthPreview(keep: keep)
            XCTAssertEqual(p.coins, old.coins); XCTAssertEqual(p.level, old.level); XCTAssertEqual(p.zonesLost, d.zones.count * 2); XCTAssertEqual(p.itemsLost, old.inventory.count - 3)
            XCTAssertTrue(s.rebirth(keep: keep, seed: 1))
            XCTAssertEqual(s.ashEarned - old.ashEarned, p.ash); XCTAssertEqual(s.level, 1); XCTAssertEqual(s.xp, 0); XCTAssertEqual(s.coins, 0); XCTAssertEqual(s.clears, 0); XCTAssertEqual(s.rebirths, p.next)
            for k in p.kept { XCTAssertEqual(s.item(k.id), k) }
            for i in old.inventory where !keep.contains(i.id) && !i.id.hasPrefix("start-") { XCTAssertNil(s.item(i.id)); XCTAssertFalse(s.apply(Reward.item(i)), "un obiect pierdut nu se întoarce") }
            XCTAssertEqual(s.relics, old.relics); XCTAssertEqual(s.codex, old.codex); XCTAssertEqual(s.secrets, old.secrets); XCTAssertEqual(s.combos, old.combos)
            XCTAssertEqual(s.depthRecord, 14); XCTAssertEqual(s.arenaWins, 5); XCTAssertEqual(s.everCleared, old.everCleared); XCTAssertGreaterThan(s.revision, old.revision)
            XCTAssertEqual(Set(s.inventory.map(\.id)).count, s.inventory.count)
            for x in Slot.allCases { XCTAssertEqual(s.equippedItem(x).definition().slot, x) }
            XCTAssertTrue(s.isUnlocked(zone: d.zones[0].id, difficulty: "scanteie")); XCTAssertFalse(s.isUnlocked(zone: d.zones[0].id, difficulty: "flacara")); XCTAssertFalse(s.canRebirth)
        }
    }
    /// I3: puterea păstrată scade și revine odată cu obiectele noi.
    func testKeptItemsSleepAndWakeUp() {
        var s = ready(); s.apply(Reward.xp(10)); s.resetRunes(item: "a"); s.rebirth(keep: ["a", "b", "c"], seed: 1)
        XCTAssertEqual(s.item("a")?.power, def.startPower); XCTAssertEqual(s.item("a")?.full, 18); XCTAssertEqual(s.runePointsSpent, 0)
        s.apply(Reward.item(item("n", "arc", 9))); XCTAssertEqual(s.item("a")?.power, 9); XCTAssertEqual(s.upgradeCap >= 9, true)
        s.apply(Reward.item(item("m", "arc", 30))); XCTAssertEqual(s.item("a")?.power, 18); XCTAssertNil(s.item("a")?.full); XCTAssertEqual(s.item("c")?.power, 16)
    }
    /// I4: arborele se poate umple, iar Cenușa se poate reașeza fără pierderi.
    func testTree() {
        XCTAssertGreaterThanOrEqual(def.nodes.count, 30); XCTAssertEqual(def.branches.count, 3); XCTAssertEqual(Set(def.nodes.map(\.id)).count, def.nodes.count)
        XCTAssertEqual(Set(def.nodes.map { "\($0.branch) \($0.col) \($0.row)" }).count, def.nodes.count, "două noduri în același loc")
        for b in def.branches { XCTAssertGreaterThanOrEqual(def.nodes.filter { $0.branch == b.id }.count, 10) }
        for n in def.nodes { for k in n.needs { XCTAssertEqual(def.node(k)?.branch, n.branch); XCTAssertLessThan(def.node(k)!.row, n.row) }; XCTAssertFalse(n.text(rank: 1).contains("{")); XCTAssertTrue((0..<3).contains(n.col)) }
        var s = SaveGame(); s.ashEarned = def.nodes.reduce(0) { $0 + $1.cost * $1.ranks }
        XCTAssertFalse(s.investAsh(def.nodes.first { !$0.needs.isEmpty }!.id))
        var moved = true; while moved { moved = false; for n in def.nodes { while s.investAsh(n.id) { moved = true } } }
        XCTAssertEqual(s.ashFree, 0); for n in def.nodes { XCTAssertEqual(s.ashRank(n.id), n.ranks, n.id); XCTAssertNotNil(s.ashFX[n.fx]) }
        let a = HeroStats(SaveGame().loadout), b = HeroStats(s.loadout); XCTAssertGreaterThan(b.maxHP, a.maxHP); XCTAssertLessThan(b.potionCooldown, a.potionCooldown); XCTAssertGreaterThan(b.speed, a.speed)
        s.resetAsh(); XCTAssertEqual(s.ashFree, s.ashEarned)
    }
    /// I6: fiecare renaștere aduce altceva, iar regulile se simt în luptă.
    func testEveryLifeChangesTheGame() {
        let m = { MissionConfig(zone: "galerii", difficulty: "scanteie", threat: 1, seed: 5, rebirth: $0) }
        for n in 1...4 { XCTAssertTrue(m(n).rules().isStrictSuperset(of: m(n - 1).rules()), "viața \(n + 1)") }
        XCTAssertGreaterThan(m(3).enemies(d).count, m(0).enemies(d).count)
        func arena(_ n: Int) -> GameSim { let s = GameSim(mode: .mission, mission: m(n), loadout: .starter); s.enemies.removeAll(); s.hero.invulnerable = 1e9; return s }
        // umbrele se ridică o singură dată
        let s = arena(1); for _ in 0..<60 { let e = s.spawn("muced", at: s.hero.pos + Vec2(1, 0), room: 0, elite: nil, asleep: false); s.hurt(e, 1e9, .melee); s.removeDead() }
        XCTAssertGreaterThan(s.rising.count, 2); let n = s.rising.count
        for _ in 0..<240 { s.step(1.0 / 60, Input()) }
        let shades = s.enemies.filter(\.shade); XCTAssertGreaterThan(shades.count, 0); XCTAssertLessThanOrEqual(shades.count, n)
        for k in s.enemies.indices where s.enemies[k].shade { s.hurt(k, 1e9, .melee) }; XCTAssertTrue(s.rising.isEmpty)
        // elitele au două firi
        let t = arena(2), e = t.spawn("muced", at: t.hero.pos + Vec2(2, 0), room: 0, elite: d.elites[0], asleep: false); XCTAssertNotNil(t.enemies[e].elite2); XCTAssertNotEqual(t.enemies[e].elite2?.id, d.elites[0].id)
        let hp = { (n: Int) in let s = arena(n), e = s.spawn("muced", at: s.hero.pos + Vec2(2, 0), room: 0, elite: nil, asleep: false); return s.enemies[e].maxHP }; XCTAssertGreaterThan(hp(2), hp(0))
    }

    // MARK: Ceasul rămas în urmă
    /// I7: renaștere pe telefon cu ceasul offline. Nimic pierdut, nimic dublat, nimic care să sară peste viața nouă.
    func testRebirthWhileWatchIsOffline() {
        var p = ready(), w = WatchState(device: "c"); p.revision += 1; w.receive(p)
        w.record([.xp(def.ash.xpPerAsh * 2 + 5), .coins(def.ash.coinsPerAsh + 7), .item(item("w", "barda", 20)), .relic("clopot")]); w.record(.purchase(cost: 90, item: item("cumparat", "arc", 19)))
        w.record(.equip(itemID: "w", at: 1)); w.record(.arena(won: true, kills: 12)); w.record(.depth(33))
        p.rebirth(keep: ["a", "b", "c"], seed: 1); let ash = p.ashEarned, relics = p.relics.count
        XCTAssertEqual(p.apply(batch: w.pending), w.pending.count)
        XCTAssertEqual(p.xp, 0); XCTAssertEqual(p.coins, 0); XCTAssertEqual(p.ashEarned, ash + 3); XCTAssertEqual(p.ashDustXP, 5); XCTAssertEqual(p.ashDustCoins, 7)
        XCTAssertEqual(p.item("w")?.power, def.startPower); XCTAssertEqual(p.item("w")?.full, 20); XCTAssertEqual(p.item("cumparat")?.full, 19)
        XCTAssertEqual(p.relics.count, relics + 1); XCTAssertEqual(p.arenaWins, 6); XCTAssertEqual(p.depthRecord, 33); XCTAssertEqual(p.bestPower, 1, "un obiect vechi nu trezește echipamentul")
        let once = p; XCTAssertEqual(p.apply(batch: w.pending), 0); XCTAssertEqual(p, once)
        w.receive(p); XCTAssertTrue(w.pending.isEmpty); XCTAssertEqual(w.view, p)
        w.record(.reward(.xp(50))); p.apply(batch: w.pending); XCTAssertEqual(p.xp, 50, "după sincronizare ceasul joacă în viața nouă")
    }
    /// Evenimentele de dinaintea actualizării nu au viață notată: se aplică normal până la prima renaștere.
    func testEventsWithoutLife() throws {
        let j = #"{"device":"c","seq":1,"action":{"reward":{"_0":{"xp":{"_0":40}}}}}"#, e = try JSONDecoder().decode(SyncEvent.self, from: Data(j.utf8))
        XCTAssertNil(e.life); var s = SaveGame(); s.apply(e); XCTAssertEqual(s.xp, 40)
        var r = ready(); r.rebirth(keep: ["a", "b", "c"], seed: 1); r.apply(e); XCTAssertEqual(r.xp, 0); XCTAssertEqual(r.ashDustXP, 40)
    }
    /// I7: mii de amestecuri de joc, mesaje pierdute, dublate, întârziate și renașteri.
    func testRandomRebirthsConserveEverything() {
        var rng = SeededRNG(seed: 8), lives = 0
        for _ in 0..<150 {
            var phone = ready(), watch = WatchState(device: "c"); phone.revision += 1; watch.receive(phone)
            var made: Set<String> = [], up: [[SyncEvent]] = [], down: [SaveGame] = [], n = 0, wins = 0, xpWatch = 0, xpSeen = 0
            func take(_ b: [SyncEvent]) {
                let a = phone.xp, dust = phone.ashDustXP, ash = phone.ashEarned; phone.apply(batch: b)
                xpSeen += phone.xp - a + phone.ashDustXP - dust + (phone.ashEarned - ash) * def.ash.xpPerAsh
            }
            for _ in 0..<100 {
                switch rng.int(9) {
                case 0: let v = 1 + rng.int(900); watch.record(.reward(.xp(v))); xpWatch += v
                case 1: n += 1; watch.record(.reward(.item(item("w\(n)")))); made.insert("w\(n)")
                case 2: watch.record(.arena(won: true, kills: 1)); wins += 1
                case 3, 4: up.append(watch.pending)
                case 5: down.append(phone)
                case 6 where rng.chance(0.3):
                    phone.xp = max(phone.xp, Formula.totalXP(toReach: def.level)); for t in d.zones { phone.completed["\(t.id)-flacara-1"] = 1 }
                    let keep = Array(phone.inventory.prefix(3).map(\.id)), before = Set(phone.inventory.map(\.id))
                    XCTAssertTrue(phone.rebirth(keep: keep, seed: rng.next())); lives += 1; made.subtract(before.subtracting(keep))
                default:
                    if !up.isEmpty { let k = rng.int(up.count); take(up[k]); if rng.chance(0.6) { up.remove(at: k) } }
                    if !down.isEmpty { let k = rng.int(down.count); watch.receive(down[k]); if rng.chance(0.6) { down.remove(at: k) } }
                }
            }
            take(watch.pending); for b in up { take(b) }; watch.receive(phone)
            XCTAssertEqual(xpSeen, xpWatch, "XP-ul ajunge o singură dată: în nivel sau în Cenușă"); XCTAssertEqual(phone.arenaWins, 5 + wins)
            XCTAssertEqual(Set(phone.inventory.map(\.id).filter { $0.hasPrefix("w") }), made); XCTAssertEqual(Set(phone.inventory.map(\.id)).count, phone.inventory.count)
            XCTAssertTrue(watch.pending.isEmpty); XCTAssertEqual(watch.view, phone)
        }
        XCTAssertGreaterThan(lives, 100)
    }

    // MARK: Copia și versiunea nouă a salvării
    /// I5: copia dinaintea renașterii se poate pune la loc, iar ceasul o acceptă.
    func testSnapshotBringsTheOldLifeBack() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString); defer { try? FileManager.default.removeItem(at: dir) }
        let st = SaveStore(directory: dir); var s = ready(), w = WatchState(device: "c"); let old = s
        XCTAssertNil(st.readSnapshot()); try st.write(s); try st.snapshot(s)
        s.rebirth(keep: ["a", "b", "c"], seed: 1); for k in 0..<5 { s.coins = k; try st.write(s) }; w.receive(s)
        var back = try XCTUnwrap(st.restoreSnapshot(over: s)); XCTAssertGreaterThan(back.revision, s.revision)
        XCTAssertTrue(w.receive(back)); XCTAssertEqual(w.view.level, old.level); back.revision = old.revision; XCTAssertEqual(back, old)
        try Data("stricat".utf8).write(to: dir.appendingPathComponent("renastere.copie.json")); XCTAssertNil(st.restoreSnapshot(over: s), "o copie stricată nu înlocuiește nimic")
    }
    /// I8: progresul de dinainte se păstrează întreg, cu dificultățile deja deschise.
    func testMigrationFromV4() throws {
        let j = #"{"version":4,"xp":9000,"coins":55,"bestPower":17,"relics":["corn","ochi"],"completed":{"bolta-scanteie-2":1,"galerii-flacara-1":3},"inventory":[{"i":"a","d":"barda","r":"unic","p":17,"s":[],"n":false}],"equipped":{"melee":"a"},"marks":{"c":{"upTo":9,"extra":[]}}}"#
        let s = try Migration.decode(Data(j.utf8))
        XCTAssertEqual(s.version, SaveGame.currentVersion); XCTAssertEqual(s.xp, Migration.rescaledXP(9000)); XCTAssertEqual(s.coins, 55); XCTAssertEqual(s.bestPower, 17); XCTAssertEqual(s.relics, ["corn", "ochi"]); XCTAssertEqual(s.item("a")?.power, 17); XCTAssertNil(s.item("a")?.full)
        XCTAssertEqual(s.rebirths, 0); XCTAssertEqual(s.ashEarned, 0); XCTAssertEqual(s.everCleared, ["bolta", "galerii"]); XCTAssertEqual(s.codex, ["barda!unic"]); XCTAssertEqual(s.marks["c"]?.upTo, 9)
        XCTAssertTrue(s.isUnlocked(zone: "galerii", difficulty: "flacara")); XCTAssertFalse(s.isUnlocked(zone: "galerii", difficulty: "infern"))
    }
}
