import XCTest
@testable import VatraCore

func parallel(_ n: Int, _ f: @escaping @Sendable (Int) -> String?) -> [String] {
    let lock = NSLock(); nonisolated(unsafe) var out: [String] = []
    DispatchQueue.concurrentPerform(iterations: n) { k in if let e = f(k) { lock.lock(); out.append(e); lock.unlock() } }
    return out
}

final class ContentTests: XCTestCase {
    let d = GameData.shared
    /// B1, C1, C4, C5
    func testMinimumContent() {
        XCTAssertGreaterThanOrEqual(d.items.filter { $0.slot == .melee }.count, 8)
        XCTAssertGreaterThanOrEqual(d.items.filter { $0.slot == .ranged }.count, 5)
        XCTAssertGreaterThanOrEqual(d.items.filter { $0.slot == .armor }.count, 6)
        XCTAssertGreaterThanOrEqual(d.relics.count, 10)
        XCTAssertGreaterThanOrEqual(d.runes.count, 20)
        XCTAssertEqual(d.zones.count, 10)
        XCTAssertGreaterThanOrEqual(d.elites.count, 5)
        let real = d.enemies.filter { $0.behavior != .dummy }
        XCTAssertGreaterThanOrEqual(real.count, 12)
        XCTAssertGreaterThanOrEqual(Set(real.map(\.behavior)).count, 12, "comportamente diferite")
        XCTAssertEqual(Set(d.zones.map(\.boss)).count, 10)
        XCTAssertEqual(d.difficulties.count, 5)
    }
    func testReferencesAreValid() {
        for z in d.zones { XCTAssertNotNil(d.boss(z.boss)); for e in z.enemies.keys { XCTAssertNotNil(d.enemy(e), e) } }
        for e in d.enemies { if let s = e.summon { XCTAssertNotNil(d.enemy(s)) } }
        for b in d.bosses { for p in b.phases { for a in p.attacks { if let s = a.summon { XCTAssertNotNil(d.enemy(s)) } } } }
        for s in Slot.allCases { XCTAssertGreaterThanOrEqual(d.runes.filter { $0.slots.contains(s) }.count, 9) }
        for i in d.items { XCTAssertFalse(i.uniqueFX.isEmpty, i.id); XCTAssertNotEqual(i.name, i.uniqueName) }
        for r in d.runes { XCTAssertEqual(r.values.count, 5, r.id); XCTAssertEqual(r.values, r.values.sorted()); XCTAssertFalse(r.text(tier: 1).contains("{")) }
        for z in d.zones { XCTAssertGreaterThanOrEqual(d.rooms.filter { $0.zone == z.id && $0.kind == "fight" }.count, 2); XCTAssertEqual(d.rooms.filter { $0.zone == z.id && $0.kind == "boss" }.count, 1) }
    }
    /// C5: trei faze, fiecare cu alt set de atacuri.
    func testBossesHaveThreeDistinctPhases() {
        for b in d.bosses {
            XCTAssertGreaterThanOrEqual(b.phases.count, 3)
            XCTAssertEqual(b.phases.map(\.below), b.phases.map(\.below).sorted(by: >))
            let sets = b.phases.map { Set($0.attacks.map { "\($0.kind)-\($0.size ?? 0)-\($0.count ?? 0)" }) }
            XCTAssertNotEqual(sets[0], sets[1]); XCTAssertNotEqual(sets[1], sets[2])
            for p in b.phases { for a in p.attacks { XCTAssertGreaterThanOrEqual(a.windup, 0.6, "avertizare prea scurtă la \(b.id)") } }
        }
    }
}

final class DungeonTests: XCTestCase {
    /// C2, C3, K3: 500 de seed-uri pentru fiecare zonă, pe toate dificultățile, amenințările și tipurile de misiuni.
    func testFiveHundredSeedsAreCompletable() {
        let d = GameData.shared
        let bad = parallel(500 * (d.zones.count + 1)) { s in
            let all = d.zones + d.hiddenZones, q = s / all.count, m = MissionConfig(zone: all[s % all.count].id, difficulty: d.difficulties[q % 5].id, threat: q % 6 + 1, seed: UInt64(s) &* 2654435761, kind: MissionKind.allCases[q % 6])
            let g = Dungeon.generate(m)
            if !g.isCompletable(for: m) { return "\(m): neterminabil" }
            if m.kind == .drum, !g.objects.contains(where: { $0.kind == .secretChest }) || !g.objects.contains(where: { $0.kind == .chest }) { return "\(m): fără cufăr sau secret" }
            if m.kind == .drum, g.objects.filter({ $0.enemy != nil }).count < 12 { return "\(m): prea puțini inamici" }
            if let o = g.objects.first(where: { !g.walkable($0.pos) }) { return "\(m): obiect în perete \(o)" }
            return nil
        }
        XCTAssertEqual(bad, [])
    }
    func testGenerationIsDeterministic() {
        let m = MissionConfig(zone: "ocna", difficulty: "infern", threat: 4, seed: 99)
        let a = Dungeon.generate(m), b = Dungeon.generate(m)
        XCTAssertEqual(a.tiles, b.tiles); XCTAssertEqual(a.objects.map(\.pos), b.objects.map(\.pos))
        XCTAssertNotEqual(a.tiles, Dungeon.generate(MissionConfig(zone: "ocna", difficulty: "infern", threat: 4, seed: 100)).tiles)
    }
    /// D1: tabăra are toate serviciile, iar cufărul e în spatele unui perete crăpat.
    func testCampHasEverything() {
        let g = Dungeon.fixed("tabara", zone: "tabara")
        for k in [ObjectKind.blacksmith, .merchant, .dummy, .campChest, .map, .start] { XCTAssertTrue(g.objects.contains { $0.kind == k }, "\(k)") }
        let c = g.objects.first { $0.kind == .campChest }!.pos.tile
        XCTAssertLessThan(g.flood(from: g.start)[c.y * g.width + c.x], 0)
        XCTAssertGreaterThan(g.flood(from: g.start, openCracked: true)[c.y * g.width + c.x], 0)
    }
}

final class ItemTests: XCTestCase {
    let d = GameData.shared
    /// B5
    func testDamageFormula() {
        XCTAssertEqual(Formula.damage(base: 10, scale: 2, combo: 1.7, bonus: 0.5, crit: 2), 102, accuracy: 0.001)
        XCTAssertEqual(Formula.damage(base: 10, scale: 1, weaken: 0.2), 8, accuracy: 0.001)
        XCTAssertEqual(Formula.damage(base: 0.1, scale: 1), 1)
        XCTAssertEqual(Formula.mitigated(100, reduction: 0.3), 70, accuracy: 0.001)
        XCTAssertEqual(Formula.mitigated(100, reduction: 5), 25, accuracy: 0.001, "reducerea e plafonată")
        XCTAssertEqual(Formula.powerScale(1), 1)
        for p in 1..<60 { XCTAssertGreaterThan(Formula.powerScale(Double(p + 1)), Formula.powerScale(Double(p))) }
    }
    func testPowerAndRarityRaiseStats() {
        var l = Loadout.starter; let a = HeroStats(l)
        l.melee.power = 5; l.armor.rarity = .rar; let b = HeroStats(l)
        XCTAssertGreaterThan(b.meleeDamage, a.meleeDamage); XCTAssertGreaterThan(b.maxHP, a.maxHP)
    }
    /// B2, C6
    func testLootQualityGrowsWithDifficultyAndThreat() {
        func sample(_ diff: String, _ t: Int) -> (power: Double, rare: Double, unique: Double) {
            var l = LootRoller(mission: MissionConfig(zone: "ocna", difficulty: diff, threat: t, seed: 1), seed: 7)
            let i = (0..<4000).map { _ in l.item() }
            return (Double(i.map(\.power).reduce(0, +)) / 4000, Double(i.filter { $0.rarity != .comun }.count) / 4000, Double(i.filter { $0.rarity == .unic }.count) / 4000)
        }
        let a = sample("scanteie", 1), b = sample("scanteie", 6), c = sample("infern", 1), e = sample("infern", 6)
        XCTAssertGreaterThan(b.power, a.power); XCTAssertGreaterThan(b.rare, a.rare)
        XCTAssertGreaterThan(c.power, b.power); XCTAssertGreaterThan(c.unique, a.unique * 2)
        XCTAssertGreaterThan(e.unique, c.unique)
    }
    func testLootIsValid() {
        var l = LootRoller(mission: MissionConfig(zone: "bolta", difficulty: "infern", threat: 6, seed: 1), seed: 3)
        for _ in 0..<2000 {
            let i = l.item()
            XCTAssertTrue((0...3).contains(i.slots.count)); XCTAssertGreaterThan(i.power, 0)
            for s in i.slots { XCTAssertFalse(s.options.isEmpty); for o in s.options { XCTAssertTrue(d.rune(o)!.slots.contains(i.definition().slot)) } }
            if i.rarity == .unic { XCTAssertGreaterThanOrEqual(i.slots.count, 2); XCTAssertFalse(i.effects().isEmpty) }
        }
        XCTAssertEqual(Set((0..<500).map { _ in l.item().id }).count, 500)
    }
    func testLevelCurveRoundTrips() {
        for l in 1...60 { let x = Formula.totalXP(toReach: l); XCTAssertEqual(Formula.level(xp: x).level, l); if l > 1 { XCTAssertEqual(Formula.level(xp: x - 1).level, l - 1) } }
    }
    /// B3, B4
    func testRunesInvestAndRecycleReturnsEverything() {
        var s = SaveGame(); s.xp = Formula.totalXP(toReach: 21)
        XCTAssertEqual(s.runePointsFree, 20)
        let it = Item(id: "x", def: "barda", rarity: .unic, power: 9, slots: [RuneSlot(options: ["fulger", "arsura"]), RuneSlot(options: ["precizie"]), RuneSlot(options: ["ecou"])])
        s.apply(Reward.item(it))
        XCTAssertFalse(s.investRune(item: "x", slot: 0, rune: "sete"), "runa nu e printre opțiuni")
        for _ in 0..<3 { XCTAssertTrue(s.investRune(item: "x", slot: 0, rune: "fulger")) } // 2+4+6
        s.inventory[s.inventory.count - 1].rarity = .rar
        XCTAssertFalse(s.investRune(item: "x", slot: 0, rune: "fulger"), "nivel maxim")
        XCTAssertFalse(s.investRune(item: "x", slot: 0, rune: "arsura"), "locul e ocupat")
        XCTAssertTrue(s.investRune(item: "x", slot: 1, rune: "precizie"))
        XCTAssertEqual(s.runePointsSpent, 13); XCTAssertEqual(s.runePointsFree, 7)
        XCTAssertEqual(s.item("x")!.effects()[.chain], 0.35); s.inventory[s.inventory.count - 1].rarity = .unic
        s.equip("x"); XCTAssertNil(s.recycle("x"), "obiectul echipat nu se reciclează")
        s.equip("start-melee"); let c = s.coins
        XCTAssertNotNil(s.recycle("x"))
        XCTAssertEqual(s.runePointsFree, 20); XCTAssertGreaterThan(s.coins, c); XCTAssertNil(s.item("x"))
    }
    func testRandomRuneRecyclingNeverLosesPoints() {
        var r = SeededRNG(seed: 5), s = SaveGame(); s.xp = Formula.totalXP(toReach: 41)
        var l = LootRoller(power: 10, rarity: [.unic: 1], seed: 2)
        for _ in 0..<300 {
            let i = l.item(); s.apply(Reward.item(i))
            for _ in 0..<6 { let k = r.int(max(1, i.slots.count)); if k < i.slots.count { s.investRune(item: i.id, slot: k, rune: r.pick(i.slots[k].options)) } }
            XCTAssertGreaterThanOrEqual(s.runePointsTotal, s.runePointsSpent)
            if r.chance(0.7) { let before = s.runePointsFree, inv = s.item(i.id)!.investedPoints(); s.recycle(i.id); XCTAssertEqual(s.runePointsFree, before + inv) }
        }
        for i in s.inventory where !s.isEquipped(i) { s.recycle(i.id) }
        XCTAssertEqual(s.runePointsFree, 40)
    }
    func testCampServices() {
        var s = SaveGame(); s.refreshMerchant(seed: 4)
        XCTAssertEqual(s.merchant.items.count, d.progression.economy.merchantSlots)
        let i = s.merchant.items[0]
        XCTAssertFalse(s.buy(i.id)); s.coins = 100_000
        XCTAssertTrue(s.buy(i.id)); XCTAssertFalse(s.buy(i.id)); XCTAssertNotNil(s.item(i.id))
        let old = s.merchant.items.map(\.id); XCTAssertTrue(s.rerollMerchant(seed: 9)); XCTAssertNotEqual(old, s.merchant.items.map(\.id))
        XCTAssertTrue(s.buyRelic()); XCTAssertEqual(s.relics.count, 2)
        s.apply(Reward.item(Item(id: "p", def: "arc", rarity: .rar, power: 6)))
        let c = s.coins; XCTAssertTrue(s.upgrade("start-melee")); XCTAssertEqual(s.item("start-melee")!.power, 2); XCTAssertLessThan(s.coins, c)
    }
    func testUnlocks() {
        var s = SaveGame()
        XCTAssertTrue(s.isUnlocked(zone: "galerii", difficulty: "scanteie")); XCTAssertFalse(s.isUnlocked(zone: "cisterne", difficulty: "scanteie")); XCTAssertFalse(s.isUnlocked(zone: "galerii", difficulty: "flacara"))
        for z in d.zones { XCTAssertTrue(s.isUnlocked(zone: z.id, difficulty: "scanteie")); s.missionCompleted(MissionConfig(zone: z.id, difficulty: "scanteie", threat: 1, seed: 0), seed: 1) }
        XCTAssertTrue(s.isUnlocked(zone: "galerii", difficulty: "flacara")); XCTAssertFalse(s.isUnlocked(zone: "galerii", difficulty: "infern"))
    }
}
