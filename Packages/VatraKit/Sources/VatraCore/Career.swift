import Foundation

/// Un jucător obișnuit simulat de la început până la mai multe renașteri: joacă misiuni, se echipează, întărește, pune rune și Cenușă.
/// Folosit la calibrarea duratelor; nu e apelat de joc.
public struct Career: Sendable {
    public struct Style: Sendable {
        /// Cât de bine joacă botul (0–1).
        public var skill = 0.75
        /// Un om explorează, citește și se oprește: timpul misiunii se înmulțește cu atât.
        public var pace = 1.5
        /// Meniuri, tabără și încărcare între misiuni, în secunde.
        public var camp = 60.0
        public init(skill: Double = 0.75, pace: Double = 1.5, camp: Double = 60) { self.skill = skill; self.pace = pace; self.camp = camp }
    }
    public enum Mark: Equatable, Sendable { case zone(String, String), level(Int), rebirth(Int) }
    public var save = SaveGame(), hours = 0.0, missions = 0, defeats = 0
    /// Momentele importante și ora la care s-au întâmplat.
    public var marks: [(Mark, Double)] = []
    /// Cea mai lungă pauză, în minute, fără nivel, zonă, relicvă sau obiect mai bun.
    public var longestWall = 0.0, wallAt = ""
    /// Misiunile pe care botul nu le-a dus la capăt în 25 de minute.
    public var blocked: [(mission: MissionConfig, loadout: Loadout)] = []
    private var news = 0.0, rng: SeededRNG, style: Style, stuck = 0
    public init(seed: UInt64, style: Style = Style()) { rng = SeededRNG(seed: seed); self.style = style; save.tutorialDone = true; save.refreshMerchant(seed: seed) }

    private func strength() -> Double { save.loadout.power }
    /// Următoarea zonă de terminat din viața aceasta, de la cea mai ușoară dificultate în sus.
    private func goal(_ top: Int) -> (String, String)? {
        let d = GameData.shared
        if save.rebirths > 0 { // drumul e cunoscut: sare la cea mai grea zonă nouă care i se potrivește
            var far: (String, String)?
            for x in d.difficulties.prefix(top) { for z in d.zones where !save.cleared(zone: z.id, difficulty: x.id) && save.isUnlocked(zone: z.id, difficulty: x.id) && MissionConfig(zone: z.id, difficulty: x.id, threat: 1, seed: 1).power() <= strength() + 1 { far = (z.id, x.id) } }
            if let far { return far }
        }
        for x in d.difficulties.prefix(top) { for z in d.zones where !save.cleared(zone: z.id, difficulty: x.id) && save.isUnlocked(zone: z.id, difficulty: x.id) { return (z.id, x.id) } }
        return nil
    }
    private mutating func choose(_ top: Int) -> MissionConfig {
        let d = GameData.shared, mine = strength(); var m: MissionConfig
        func at(_ z: String, _ x: String, _ t: Int) -> MissionConfig { MissionConfig(zone: z, difficulty: x, threat: t, seed: 1, rebirth: save.rebirths) }
        // după două înfrângeri la rând jucătorul se întoarce să se întărească
        if let g = goal(top), stuck < 2, at(g.0, g.1, 1).power() <= mine + 2.5 {
            m = at(g.0, g.1, (1...6).last { at(g.0, g.1, $0).power() <= mine + 0.5 && $0 <= 3 } ?? 1)
        } else {
            stuck = 0
            let all = d.difficulties.flatMap { x in d.zones.filter { save.isUnlocked(zone: $0.id, difficulty: x.id) }.flatMap { z in (1...6).map { at(z.id, x.id, $0) } } }
            let fit = all.filter { $0.power() <= mine + 0.8 }.sorted { $0.power() > $1.power() }
            m = fit.isEmpty ? all[0] : rng.pick(Array(fit.prefix(6)))
        }
        m.seed = rng.next(); return m
    }
    /// O misiune, apoi tabăra. `top` = câte dificultăți urcă jucătorul.
    public mutating func step(top: Int) {
        let m = choose(top), before = save, (run, sim) = BotRun.play(m, loadout: save.loadout, skill: style.skill, limit: 1500)
        hours += (run.time * style.pace + style.camp) / 3600; missions += 1
        if run.outcome == .running { blocked.append((m, before.loadout)) }
        for r in sim.drainRewards() { save.apply(r) }
        save.kills += sim.kills
        if run.outcome == .victory { save.missionCompleted(m, seed: rng.next()); stuck = 0 } else { defeats += 1; stuck += 1 }
        manage()
        if save.level > before.level { mark(.level(save.level)) }
        if m.kind == .drum, !before.cleared(zone: m.zone, difficulty: m.difficulty), save.cleared(zone: m.zone, difficulty: m.difficulty) { mark(.zone(m.zone, m.difficulty)) }
        if save.level > before.level || save.relics.count > before.relics.count || save.loadout.power > before.loadout.power + 0.3 || save.completed.count > before.completed.count { news = hours }
        if (hours - news) * 60 > longestWall { longestWall = (hours - news) * 60; wallAt = "\(m.zone) \(m.difficulty), nivel \(save.level), viața \(save.rebirths + 1)" }
    }
    private mutating func mark(_ m: Mark) { marks.append((m, hours)) }

    /// Ce face jucătorul în tabără.
    private mutating func manage() {
        let d = GameData.shared
        if save.campChestReady { let i = save.campChest(seed: rng.next()); save.apply(Reward.item(i)); save.campChestOpened() }
        func worth(_ i: Item) -> Double { Double(i.power) + Double(i.rarity.rank) * 1.2 }
        for i in save.merchant.items where !save.merchant.sold.contains(i.id) && worth(i) > worth(save.equippedItem(i.definition().slot)) + 1.5 && Double(save.price(of: i)) < Double(save.coins) * 0.7 { save.buy(i.id) }
        for s in Slot.allCases {
            let now = save.equippedItem(s), best = save.inventory.filter { $0.definition().slot == s }.max { worth($0) < worth($1) }
            if let b = best, worth(b) > worth(now) + 0.3 { save.resetRunes(item: now.id); save.equip(b.id) }
        }
        for i in save.inventory where !save.isEquipped(i) && worth(i) < worth(save.equippedItem(i.definition().slot)) { save.recycle(i.id) }
        // întărește întâi piesa cea mai slabă
        while let i = Slot.allCases.map({ save.equippedItem($0) }).filter({ save.canUpgrade($0) }).min(by: { $0.power < $1.power }) { save.upgrade(i.id) }
        for s in Slot.allCases { let i = save.equippedItem(s); for (k, x) in i.slots.enumerated() { let r = x.chosen ?? x.options.first { d.rune($0)?.price == nil } ?? x.options.first; if let r { while save.investRune(item: i.id, slot: k, rune: r) {} } } }
        save.buyRelic()
        let like = ["samanta", "corn", "inima", "toiag"].filter(save.relics.contains) + save.relics
        for (k, r) in Array(NSOrderedSet(array: like)).compactMap({ $0 as? String }).prefix(3).enumerated() { save.setRelic(r, slot: k) }
        while let n = d.rebirth.nodes.filter({ save.canInvestAsh($0) }).min(by: { ($0.cost, $0.row, $0.id) < ($1.cost, $1.row, $1.id) }) { save.investAsh(n.id) }
    }
    /// Renaște cu cele mai bune trei obiecte.
    public mutating func rebirth() {
        let pick = save.choices.sorted { ($0.rarity.rank, $0.full ?? $0.power) > ($1.rarity.rank, $1.full ?? $1.power) }
        var keep: [String] = []; for s in Slot.allCases { if let i = pick.first(where: { $0.definition().slot == s }) { keep.append(i.id) } }
        for i in pick where keep.count < min(GameData.shared.rebirth.keep, pick.count) && !keep.contains(i.id) { keep.append(i.id) }
        guard save.rebirth(keep: keep, seed: rng.next(), at: 0) else { return }
        news = hours; stuck = 0; mark(.rebirth(save.rebirths)); manage()
    }
    /// Joacă până la `rebirths` renașteri, apoi termină toate zonele pe primele `final` dificultăți.
    public mutating func play(rebirths: Int, final: Int, limit: Double) {
        while hours < limit {
            if save.canRebirth, save.rebirths < rebirths { rebirth(); continue }
            if save.rebirths >= rebirths, goal(final) == nil { return }
            step(top: save.rebirths < rebirths ? 2 : final)
        }
    }
}
