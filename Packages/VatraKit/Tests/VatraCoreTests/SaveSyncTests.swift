import XCTest
@testable import VatraCore

final class SaveTests: XCTestCase {
    var dir: URL!
    override func setUp() { dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString) }
    override func tearDown() { try? FileManager.default.removeItem(at: dir) }
    func full() -> SaveGame {
        var s = SaveGame(); s.xp = 5000; s.coins = 321; s.refreshMerchant(seed: 3); s.apply(Reward.relic("ochi"))
        var l = LootRoller(power: 5, rarity: [.unic: 1], seed: 1); for _ in 0..<20 { s.apply(Reward.item(l.item())) }
        s.investRune(item: s.inventory[5].id, slot: 0, rune: s.inventory[5].slots[0].options[0]); s.apply(SyncEvent(device: "c", seq: 3, action: .reward(.coins(1)))); return s
    }
    /// Copia de rezervă primește o revizie mai mare, ca ceasul să o accepte; restul e identic.
    func same(_ s: SaveGame) -> SaveGame { var s = s; if s.revision >= 10_000 { s.revision -= 10_000 }; return s }
    /// G5
    func testRoundTrip() throws { let st = SaveStore(directory: dir), s = full(); try st.write(s); XCTAssertEqual(try st.load(), s) }
    /// Fișier scris de versiunea dinaintea redesignului: se deschide întreg, cu toate obiectele, runele și monedele.
    func testSaveFromBeforeTheRedesignOpens() throws {
        let src = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/salvare-1d4a8bd.dat"), st = SaveStore(directory: dir)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true); try FileManager.default.copyItem(at: src, to: st.main)
        let s = try st.load(); XCTAssertEqual(s.inventory.count, 23); XCTAssertEqual(s.xp, Migration.rescaledXP(5000)); XCTAssertEqual(s.level, 7); XCTAssertEqual(s.coins, 322); XCTAssertGreaterThan(s.runePointsSpent, 0)
    }
    func testCorruptMainFallsBackToBackup() throws {
        let st = SaveStore(directory: dir); var s = full(); try st.write(s); let old = s; s.coins = 999; try st.write(s)
        XCTAssertEqual(try st.load().coins, 999)
        var d = try Data(contentsOf: st.main); d[d.count / 2] ^= 0x01; try d.write(to: st.main)
        XCTAssertEqual(try same(st.load()), old)
        try Data("tăiat".utf8).write(to: st.main); XCTAssertEqual(try same(st.load()), old)
        // o scriere nouă peste un fișier stricat nu distruge copia bună
        try st.write(s); XCTAssertEqual(try st.load(), s); try Data().write(to: st.main); XCTAssertEqual(try same(st.load()), old)
    }
    func testUnreadableSaveIsKeptAside() throws {
        let st = SaveStore(directory: dir); try Data("x".utf8).write(to: st.main)
        XCTAssertEqual(st.loadOrNew().coins, 0)
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: dir.path).contains { $0.hasPrefix("deteriorat") })
    }
    func testNewerVersionIsRefused() { XCTAssertThrowsError(try Migration.decode(Data(#"{"version":99}"#.utf8))) }
    func testMigrationFromV1() throws {
        let j = #"{"version":1,"gold":250,"level":4,"xpInto":17,"tutorialDone":true,"relics":["corn","ochi"],"inventory":[{"id":"a","def":"barda","rarity":"rar","power":6,"rune":"arsura","runeTier":2},{"id":"b","def":"arc","rarity":"comun","power":2}],"equipped":{"melee":"a"}}"#
        let s = try Migration.decode(Data(j.utf8))
        XCTAssertEqual(s.version, SaveGame.currentVersion); XCTAssertEqual(s.coins, 250); XCTAssertEqual(s.level, 4)
        XCTAssertEqual(s.xp, Migration.rescaledXP(Migration.oldTotalXP(toReach: 4) + 17)); XCTAssertTrue(s.tutorialDone); XCTAssertEqual(s.relics, ["corn", "ochi"])
        XCTAssertEqual(s.item("a")?.slots.first?.tier, 2); XCTAssertEqual(s.runePointsSpent, 3); XCTAssertEqual(s.equippedItem(.melee).id, "a"); XCTAssertEqual(s.equippedItem(.armor).def, "straie")
    }
    /// Nivelurile cer mai mult XP decât înainte: o salvare veche păstrează nivelul, progresul spre următorul și punctele de rune.
    func testOldXPCurveKeepsLevelAndProgress() throws {
        for l in [1, 2, 9, 20, 47, 99] { for part in [0.0, 0.5, 0.99] {
            let old = Migration.oldTotalXP(toReach: l) + Int(Double(Migration.oldXP(forLevel: l)) * part)
            let s = try Migration.decode(Data(#"{"version":4,"xp":\#(old),"inventory":[]}"#.utf8)), n = Formula.level(xp: s.xp)
            XCTAssertEqual(n.level, l, "nivel \(l) + \(part)"); XCTAssertEqual(Double(n.into) / Double(n.need), part, accuracy: 0.02)
        } }
        XCTAssertEqual(try Migration.decode(Data(#"{"version":4,"xp":99999999,"inventory":[]}"#.utf8)).level, 100)
        XCTAssertEqual(try Migration.decode(Data(#"{"version":5,"xp":5000,"inventory":[]}"#.utf8)).xp, 5000)
    }
    func testMigrationFromV3RemembersBestPower() throws {
        let s = try Migration.decode(Data(#"{"version":3,"xp":0,"inventory":[{"i":"a","d":"arc","r":"rar","p":7,"s":[],"n":false},{"i":"b","d":"barda","r":"rar","p":4,"s":[],"n":false}]}"#.utf8))
        XCTAssertEqual(s.bestPower, 7)
    }
    /// Întărirea unui obiect nu ridică și limita de întărire.
    func testUpgradeCapDoesNotFollowUpgrades() {
        var s = SaveGame(); s.coins = 1_000_000; s.xp = Formula.totalXP(toReach: 5); s.apply(Reward.item(Item(id: "a", def: "barda", rarity: .rar, power: 4)))
        var n = 0; while s.upgrade("a"), n < 50 { n += 1 }
        XCTAssertEqual(s.item("a")?.power, 5); XCTAssertEqual(s.upgradeCap, 5)
        s.apply(Reward.item(Item(id: "b", def: "arc", rarity: .rar, power: 9))); XCTAssertEqual(s.upgradeCap, 10)
    }
    /// O salvare făcută de o versiune mai nouă nu e tratată ca stricată și nu se înlocuiește cu copia veche.
    func testMigrationFromV5() throws {
        let want = full(); var o = try JSONSerialization.jsonObject(with: JSONEncoder().encode(want)) as! [String: Any]; o["version"] = 5; o["relicsAt"] = nil
        let s = try Migration.decode(JSONSerialization.data(withJSONObject: o)); XCTAssertEqual(s.version, 6); XCTAssertEqual(s.relicSlots, want.relicSlots); XCTAssertEqual(s.coins, want.coins); XCTAssertEqual(s.inventory, want.inventory)
    }
    func testNewerFileOpensReadOnly() throws {
        let st = SaveStore(directory: dir); var s = full(); try st.write(s); s.version = 99; try st.write(s)
        XCTAssertTrue(st.open().readOnly); XCTAssertThrowsError(try st.load())
    }
    func testClockSetBackStillEquips() {
        var s = SaveGame(); for k in ["a", "b"] { s.apply(Reward.item(Item(id: k, def: "barda", rarity: .rar, power: 4))) }
        XCTAssertTrue(s.equip("a", at: 9_999_999_999)); XCTAssertTrue(s.equip("b")); XCTAssertEqual(s.equippedItem(.melee).id, "b")
    }
    func testMerchantCannotSellAnOwnedRelic() {
        var s = SaveGame(); s.coins = 999; s.merchant.relic = "ochi"; s.apply(Reward.relic("ochi"))
        XCTAssertNil(s.merchant.relic); s.merchant.relic = "ochi"; XCTAssertFalse(s.buyRelic()); XCTAssertEqual(s.coins, 999)
    }
    func testMigrationFromV2KeepsAppliedEvents() throws {
        let j = #"{"version":2,"coins":40,"xp":100,"inventory":[{"i":"a","d":"arc","r":"unic","p":3,"s":[],"n":false}],"appliedEvents":["ceas#1","ceas#2","ceas#5"]}"#
        var s = try Migration.decode(Data(j.utf8))
        for k in [1, 2, 5] { XCTAssertFalse(s.apply(SyncEvent(device: "ceas", seq: k, action: .reward(.coins(100))))) }
        XCTAssertTrue(s.apply(SyncEvent(device: "ceas", seq: 3, action: .reward(.coins(1))))); XCTAssertEqual(s.coins, 41)
        s.marks["ceas"]!.insert(4); XCTAssertEqual(s.marks["ceas"]!.upTo, 5); XCTAssertTrue(s.marks["ceas"]!.extra.isEmpty)
    }
}

final class SyncTests: XCTestCase {
    func item(_ id: String, _ def: String = "barda", _ p: Int = 4) -> Item { Item(id: id, def: def, rarity: .rar, power: p) }
    /// G1, F5: offline mult timp, repornire, apoi sincronizare.
    func testOfflineThenSync() throws {
        var w = WatchState(device: "c"), p = SaveGame(); p.coins = 10; w.receive(p)
        for k in 0..<50 { w.record([.xp(10), .coins(3)]); if k % 10 == 0 { w.record(.reward(.item(item("i\(k)")))) } }
        w = try JSONDecoder().decode(WatchState.self, from: JSONEncoder().encode(w)) // repornire
        XCTAssertEqual(w.pending.count, 105); XCTAssertEqual(w.view.coins, 160); XCTAssertEqual(w.view.xp, 500)
        XCTAssertEqual(p.apply(batch: w.pending), 105); w.receive(p)
        XCTAssertTrue(w.pending.isEmpty); XCTAssertEqual(w.view, p); XCTAssertEqual(p.coins, 160); XCTAssertEqual(p.inventory.count, 8)
    }
    /// G2: duplicate, ordine greșită, loturi suprapuse, cu mii de combinații.
    func testDuplicatesAndAnyOrderGiveSameResult() {
        var rng = SeededRNG(seed: 11)
        for round in 0..<200 {
            var w = WatchState(device: "c"), l = LootRoller(power: 3, rarity: [.comun: 1], seed: UInt64(round))
            for _ in 0..<30 {
                switch rng.int(4) {
                case 0: w.record(.reward(.xp(1 + rng.int(50))))
                case 1: w.record(.reward(.coins(1 + rng.int(50))))
                case 2: w.record(.reward(.item(l.item())))
                default: w.record(.purchase(cost: 90, item: l.item()))
                }
            }
            var a = SaveGame(); a.saveID = "s"; var b = a
            a.apply(batch: w.pending)
            var q = w.pending + w.pending.shuffled(using: &rng).prefix(20); q.shuffle(using: &rng)
            while !q.isEmpty { let n = min(q.count, 1 + rng.int(6)); b.apply(batch: Array(q.prefix(n))); q.removeFirst(n) }
            XCTAssertEqual(a.xp, b.xp); XCTAssertEqual(a.coins, b.coins); XCTAssertEqual(Set(a.inventory.map(\.id)), Set(b.inventory.map(\.id))); XCTAssertEqual(a.marks, b.marks)
            XCTAssertEqual(b.apply(batch: w.pending), 0)
        }
    }
    /// G2: joc simultan pe ambele dispozitive, cu mesaje pierdute, întârziate și dublate.
    func testSimultaneousPlayConservesEverything() {
        var rng = SeededRNG(seed: 3)
        for _ in 0..<100 {
            var phone = SaveGame(), watch = WatchState(device: "c"); watch.receive(phone)
            var xp = 0, coins = 0, items = Set(phone.inventory.map(\.id)), up: [[SyncEvent]] = [], down: [SaveGame] = [], n = 0
            for _ in 0..<120 {
                switch rng.int(7) {
                case 0: let v = 1 + rng.int(20); phone.apply(Reward.xp(v)); phone.revision += 1; xp += v
                case 1: let v = rng.int(30) - 12; phone.coins += v; phone.revision += 1; coins += v
                case 2: let v = 1 + rng.int(20); watch.record([.xp(v), .coins(v)]); xp += v; coins += v
                case 3: n += 1; watch.record(.purchase(cost: 25, item: item("w\(n)"))); coins -= 25; items.insert("w\(n)")
                case 4: up.append(watch.pending)
                case 5: down.append(phone)
                default:
                    if !up.isEmpty { let k = rng.int(up.count); phone.apply(batch: up[k]); if rng.chance(0.6) { up.remove(at: k) } }
                    if !down.isEmpty { let k = rng.int(down.count); watch.receive(down[k]); if rng.chance(0.6) { down.remove(at: k) } }
                }
            }
            phone.apply(batch: watch.pending); watch.receive(phone)
            XCTAssertEqual(phone.xp, xp); XCTAssertEqual(phone.coins, coins); XCTAssertEqual(Set(phone.inventory.map(\.id)), items)
            XCTAssertEqual(phone.inventory.count, items.count); XCTAssertTrue(watch.pending.isEmpty); XCTAssertEqual(watch.view, phone)
        }
    }
    /// G3
    func testDeathOrAbandonOnWatchNeverReducesProgress() {
        var w = WatchState(device: "c"); w.base.coins = 500; w.base.xp = 900
        let before = w.view
        let s = GameSim(mode: .arena, mission: MissionConfig(zone: "galerii", difficulty: "scanteie", threat: 1, seed: 2), loadout: w.view.loadout, tuning: .watch())
        for _ in 0..<900 { s.step(1.0 / 30, Input()); w.record(s.drainRewards()) }
        s.hero.invulnerable = 0; s.damageHero(1e9, from: .zero); for _ in 0..<90 { s.step(1.0 / 30, Input()) }
        XCTAssertEqual(s.outcome, .defeat); w.record(s.drainRewards()); w.record(.arena(won: false, kills: s.kills))
        XCTAssertGreaterThanOrEqual(w.view.coins, before.coins); XCTAssertGreaterThanOrEqual(w.view.xp, before.xp); XCTAssertGreaterThanOrEqual(w.view.inventory.count, before.inventory.count)
        let t = GameSim(mode: .arena, mission: s.mission, loadout: w.view.loadout, tuning: .watch()); t.reward(.coins(5)); t.abandon(); XCTAssertEqual(t.drainRewards(), [.coins(5)])
    }
    /// G4
    func testOldSnapshotNeverOverwritesNew() {
        var p = SaveGame(); let old = p; p.coins = 50; p.revision = 5
        var w = WatchState(device: "c"); w.receive(p); XCTAssertFalse(w.receive(old)); XCTAssertEqual(w.view.coins, 50)
    }
    func testSpendingTheSameCoinsOnBothDevices() {
        var p = SaveGame(); p.coins = 100; p.revision = 1; var w = WatchState(device: "c"); w.receive(p)
        w.record(.purchase(cost: 90, item: item("w"))); p.coins -= 80; p.inventory.append(item("p")); p.revision += 1
        p.apply(batch: w.pending); w.receive(p)
        XCTAssertNotNil(p.item("w")); XCTAssertNotNil(p.item("p")); XCTAssertEqual(p.coins, -70, "datoria se acoperă din câștigurile următoare")
    }
    /// S2: relicva, întărirea și runa puse pe ceas ajung o singură dată, în orice ordine, și offline, și dublate.
    func testNewWatchActionsInAnyOrder() {
        var phone = SaveGame(); phone.xp = Formula.totalXP(toReach: 6); phone.coins = 900; phone.bestPower = 6; phone.relics = ["corn", "samanta", "inima"]
        let i = Item(id: "nou", def: "sabia", rarity: .rar, power: 3, slots: [RuneSlot(options: ["precizie", "graba"])])
        var w = WatchState(device: "c"); w.base = phone
        w.record(.reward(.item(i))); w.record(.equip(itemID: "nou", at: 50)); w.record(.upgrade(itemID: "nou", cost: 40)); w.record(.upgrade(itemID: "nou", cost: 60))
        w.record(.rune(itemID: "nou", slot: 0, rune: "graba")); w.record(.rune(itemID: "nou", slot: 0, rune: "graba")); w.record(.relics(["inima", "corn", nil], at: 10)); w.record(.relics(["samanta", "corn", "inima"], at: 11))
        let want = w.view; XCTAssertEqual(want.item("nou")?.power, 5); XCTAssertEqual(want.item("nou")?.slots[0].tier, 2); XCTAssertEqual(want.coins, 800); XCTAssertEqual(want.relicSlots, ["samanta", "corn", "inima"])
        var g = SeededRNG(seed: 4)
        for _ in 0..<200 {
            var p = phone; let e = g.shuffled(w.pending + w.pending.prefix(5)); var k = 0
            while k < e.count { let n = 1 + g.int(3); p.apply(batch: Array(e[k..<min(e.count, k + n)])); k += n }
            p.apply(batch: w.pending) // ceasul retrimite ce nu i s-a confirmat
            XCTAssertEqual(p.coins, want.coins); XCTAssertEqual(p.item("nou"), want.item("nou")); XCTAssertEqual(p.relicSlots, want.relicSlots); XCTAssertEqual(p.equipped[.melee], "nou")
            var x = w; XCTAssertTrue(x.receive(p)); XCTAssertTrue(x.pending.isEmpty)
        }
    }
    /// Conflictele: alegere mai nouă pe telefon, obiect reciclat, renaștere între timp.
    func testNewWatchActionsInConflict() {
        var phone = SaveGame(); phone.coins = 500; phone.bestPower = 6; phone.relics = ["corn", "samanta"]; phone.inventory.append(Item(id: "x", def: "sabia", rarity: .rar, power: 3, slots: [RuneSlot(options: ["precizie", "graba"])]))
        var w = WatchState(device: "c"); w.base = phone; w.record(.relics([nil, nil, "corn"], at: 5)); w.record(.upgrade(itemID: "x", cost: 40)); w.record(.rune(itemID: "x", slot: 0, rune: "graba"))
        var a = phone; a.setRelic("samanta", slot: 1); a.recycle("x"); let c = a.coins; a.apply(batch: w.pending)
        XCTAssertEqual(a.relicSlots, ["corn", "samanta", nil]); XCTAssertEqual(a.coins, c); XCTAssertNil(a.item("x")); var x = w; x.receive(a); XCTAssertTrue(x.pending.isEmpty)
        // renaștere pe telefon: treapta plătită se păstrează în puterea adormită, monedele vieții noi rămân neatinse
        var r = phone; r.rebirths = 1; r.inventory = r.inventory.map { r.dormant($0, best: 1) }; let coins = r.coins; r.apply(batch: w.pending)
        XCTAssertEqual(r.coins, coins); XCTAssertEqual(r.item("x")?.full, 4); XCTAssertEqual(r.item("x")?.slots[0].tier, 0); XCTAssertEqual(r.apply(batch: w.pending), 0)
    }
    func testBestGear() {
        var s = SaveGame(); XCTAssertTrue(s.better.isEmpty); s.inventory.append(Item(id: "a", def: "arc", rarity: .rar, power: 4)); s.inventory.append(Item(id: "b", def: "arc", rarity: .comun, power: 4)); XCTAssertEqual(s.better.map(\.id), ["a"])
        s.equip("a"); XCTAssertTrue(s.better.isEmpty)
    }
    func testEquipIsLastWriterWinsAndWaitsForItsItem() {
        var p = SaveGame(); let d = "c"
        let get = SyncEvent(device: d, seq: 1, action: .reward(.item(item("n")))), eq = SyncEvent(device: d, seq: 2, action: .equip(itemID: "n", at: 100))
        p.apply(batch: [eq]); XCTAssertFalse(p.hasApplied(eq), "obiectul nu a ajuns încă")
        p.apply(batch: [eq, get]); XCTAssertEqual(p.equippedItem(.melee).id, "n")
        p.equip("start-melee", at: 200); p.apply(SyncEvent(device: d, seq: 3, action: .equip(itemID: "n", at: 150))); XCTAssertEqual(p.equippedItem(.melee).id, "start-melee")
        p.recycle("n"); p.apply(batch: [SyncEvent(device: d, seq: 4, action: .equip(itemID: "n", at: 300))]); XCTAssertEqual(p.marks[d]!.upTo, 4); XCTAssertEqual(p.equippedItem(.melee).id, "start-melee")
    }
    /// Un obiect care nu mai există nicăieri nu ține evenimentul în coadă la nesfârșit.
    func testOrphanEquipIsConfirmed() {
        var w = WatchState(device: "c"), p = SaveGame(); w.receive(p)
        w.record(.equip(itemID: "dispărut", at: 5)); p.apply(batch: w.pending); p.revision += 1; w.receive(p)
        XCTAssertEqual(w.pending.count, 1); XCTAssertEqual(p.apply(batch: w.pending), 1); w.receive(p); XCTAssertTrue(w.pending.isEmpty)
    }
    /// După restaurarea din copia de rezervă, ceasul acceptă starea telefonului.
    func testWatchAcceptsRestoredBackup() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString); defer { try? FileManager.default.removeItem(at: dir) }
        let st = SaveStore(directory: dir); var p = SaveGame(), w = WatchState(device: "c")
        p.revision = 4; try st.write(p); p.revision = 5; p.coins = 50; try st.write(p); w.receive(p)
        try Data("stricat".utf8).write(to: st.main); let r = try st.load()
        XCTAssertTrue(w.receive(r)); XCTAssertEqual(w.base.coins, 0)
    }
    func testTwoWatchesDoNotCollide() {
        var p = SaveGame(); p.apply(batch: [SyncEvent(device: "a", seq: 1, action: .reward(.coins(5))), SyncEvent(device: "b", seq: 1, action: .reward(.coins(7)))]); XCTAssertEqual(p.coins, 12)
    }
    func testWatchStateSurvivesOldBase() throws {
        var w = WatchState(device: "c"); w.base.coins = 70; w.record(.reward(.coins(5))); w.record(.arena(won: true, kills: 9))
        XCTAssertEqual(WatchState.decode(try JSONEncoder().encode(w)), w)
        // o salvare de bază ilizibilă nu pierde evenimentele
        var o = try JSONSerialization.jsonObject(with: JSONEncoder().encode(w)) as! [String: Any]
        o["base"] = ["version": 99]; o["nextSeq"] = nil
        let r = WatchState.decode(try JSONSerialization.data(withJSONObject: o))
        XCTAssertEqual(r?.pending, w.pending); XCTAssertEqual(r?.nextSeq, 3)
        XCTAssertNil(WatchState.decode(Data("nimic".utf8)))
    }
}
