import XCTest
@testable import VatraCore

/// M1, M2: botul joacă tot jocul, cu tabăra, prada, renașterile și arborele de Cenușă.
final class CareerTests: XCTestCase {
    func testWholeCareerStaysInsideTargetsWithoutWalls() {
        let d = GameData.shared, lock = NSLock(); var all: [Career] = []
        DispatchQueue.concurrentPerform(iterations: 3) { k in
            var c = Career(seed: UInt64(k * 101 + 5)); c.play(rebirths: 3, final: d.difficulties.count, limit: 40)
            lock.lock(); all.append(c); lock.unlock()
        }
        for c in all {
            XCTAssertEqual(c.save.rebirths, 3)
            for x in d.difficulties { for z in d.zones { XCTAssertTrue(c.save.cleared(zone: z.id, difficulty: x.id), "\(z.id) \(x.id)") } }
            XCTAssertTrue(c.blocked.isEmpty, "misiuni neterminate: \(c.blocked.map(\.mission))")
            XCTAssertLessThan(c.longestWall, 40, c.wallAt)
        }
        let r = all.map { c in c.marks.compactMap { m -> Double? in if case .rebirth = m.0 { return m.1 }; return nil } }
        func mean(_ v: [Double]) -> Double { v.reduce(0, +) / Double(v.count) }
        let first = mean(r.map { $0[0] }), next = mean(r.flatMap { [$0[1] - $0[0], $0[2] - $0[1]] }), story = mean(all.map(\.hours))
        XCTAssertTrue((4...6).contains(first), "prima renaștere \(first) h")
        XCTAssertTrue((2...4).contains(next), "următoarele \(next) h")
        XCTAssertTrue((12...20).contains(story), "povestea \(story) h")
    }
    /// M2: cele mai bune echipamente găsite de căutarea `vatra-tool combinatii` nu pot bate dușmani de patru ori mai puternici.
    func testStrongestBuildsAreNotInvincible() {
        let d = GameData.shared
        func piece(_ def: String, _ runes: [String], _ tiers: [Int]) -> Item {
            Item(id: def, def: def, rarity: .mitic, power: 1, slots: zip(runes, tiers).map { r, t in var s = RuneSlot(options: [r]); s.chosen = r; s.tier = t; return s })
        }
        let builds: [(Item, Item, Item, [String])] = [
            (piece("ciocan", ["precizie", "tais", "jertfa"], [4, 4, 3]), piece("arc", ["manunchi", "intoarcere", "praf"], [2, 2, 2]), piece("placi", ["elixir", "aura", "tolba"], [3, 3, 3]), ["ulcior", "samanta", "steaua"]),
            (piece("coasa", ["jertfa", "foame", "slabire"], [3, 3, 4]), piece("minutarul", ["manunchi", "intoarcere", "salt"], [2, 2, 2]), piece("setea", ["ghimpi", "scoarta", "alchimie"], [3, 3, 3]), ["ulcior", "samanta", "felinar"]),
        ]
        for b in builds {
            var wins = 0; let lock = NSLock()
            DispatchQueue.concurrentPerform(iterations: 8) { k in
                let m = MissionConfig(zone: d.zones[k].id, difficulty: "infern", threat: 1, seed: UInt64(k * 71 + 9)), p = Int(m.power()) - 20
                var l = Loadout(melee: b.0, ranged: b.1, armor: b.2, relics: b.3); l.melee.power = p; l.ranged.power = p; l.armor.power = p
                if BotRun.play(m, loadout: l, skill: 0.85, limit: 600).0.outcome == .victory { lock.lock(); wins += 1; lock.unlock() }
            }
            XCTAssertLessThan(wins, 6, "\(b.0.def) câștigă \(wins) din 8 cu 20 de puteri mai puțin")
        }
    }
    /// Furtul de viață are o rezervă pe secundă: o lovitură în mulțime nu mai umple toată viața.
    func testLifestealIsLimitedPerSecond() {
        let s = GameSim(mode: .camp, mission: MissionConfig(zone: "galerii", difficulty: "scanteie", threat: 1, seed: 5), loadout: .starter); s.enemies.removeAll()
        s.stats.meleeFX[.lifesteal] = 1; s.hero.hp = 1
        for k in 0..<10 { s.spawn("manechin", at: s.hero.pos + Vec2(1, Double(k) * 0.05), room: 0, elite: nil, asleep: false) }
        for e in s.enemies.indices { s.hurt(e, 500, .melee) }
        XCTAssertGreaterThan(s.hero.hp, 1); XCTAssertLessThan(s.hero.hp, 1 + s.stats.maxHP * (GameData.shared.rules.combat.leechBurst + 0.01))
    }
}
