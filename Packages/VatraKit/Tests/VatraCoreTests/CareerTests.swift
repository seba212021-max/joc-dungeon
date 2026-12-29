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
    /// Un paznic plecat departe de camera lui îl făcea pe bot să se răzgândească la nesfârșit pe prag.
    func testBotDoesNotHesitateOnTheDoorstep() throws {
        let m = try JSONDecoder().decode(MissionConfig.self, from: Data(#"{"rebirth":3,"floor":0,"seed":11084321843553231361,"threat":1,"risks":[],"kind":"drum","difficulty":"bezna","zone":"stup"}"#.utf8))
        let l = try JSONDecoder().decode(Loadout.self, from: Data(#"{"relics":["samanta","corn","inima"],"melee":{"s":[{"o":["venin","unda","vanat"],"c":"venin","t":4},{"o":["slabire","calau","magnet"],"c":"slabire","t":4},{"o":["sete","hrana","licurici"],"c":"sete","t":2}],"p":73,"n":false,"i":"BA0ED280-D59F-4CA4-A21F-932C36CC27B6","d":"secere","r":"unic"},"armor":{"s":[{"t":1,"c":"suflu","o":["suflu","bolid","ghimpi"]},{"t":0,"o":["alchimie","platosa","stavila"]},{"t":0,"o":["invatatura","clepsidra","radacina"]}],"p":73,"n":false,"i":"F32535BA-F612-4A80-8445-5BC3456F3A6B","d":"zale","r":"unic"},"bonus":{"essence":0.36,"rollCooldown":0.21000000000000002,"luck":0.18,"relicDamage":0.1,"moveSpeed":0.09,"discount":0.18,"reduction":0.06,"xp":0.18,"coins":0.30000000000000004,"damage":0.15000000000000002,"arrows":20,"arrowDamage":0.21000000000000002,"crit":0.09,"maxHP":0.18,"attackSpeed":0.12,"potionHeal":0.2,"potionCooldown":0.24,"critDamage":0.36},"rebirths":3,"ranged":{"s":[{"o":["venin","navala","ger"],"t":1,"c":"venin"},{"o":["coarda","licurici","tais"],"t":0},{"o":["arsura","tolba","praf"],"t":0}],"p":73,"n":false,"i":"94FA565B-E2BB-4398-BFDA-057784917EDB","d":"teava","r":"unic"}}"#.utf8))
        XCTAssertEqual(BotRun.play(m, loadout: l, skill: 0.75, limit: 900).0.outcome, .victory)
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
