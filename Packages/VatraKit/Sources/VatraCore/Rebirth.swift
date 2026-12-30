import Foundation

/// Reguli care schimbă jocul. Vin din dificultăți, din renașteri și din riscurile alese înainte de misiune.
public enum GameRule: String, Codable, CaseIterable, Sendable {
    /// Dușmanii uciși lasă foc în urmă.
    case cenusaVie
    /// Elitele au două firi.
    case firiDuble
    /// Unii dușmani uciși se ridică încă o dată.
    case umbre
    /// Boșii încep din a doua fază.
    case bosiTreji
    /// Lumina eroului scade între vetre; în întuneric își pierde viața.
    case bezna
    /// O singură viață pe misiune.
    case oViata
    /// Fără inimi și fără refacere în timp; vetrele vindecă pe jumătate.
    case faraInimi
    /// Dușmanii se mișcă și lovesc mai repede.
    case graba
    /// Grupuri mai mari.
    case haita
    /// Eroul dă și primește mult mai multe daune.
    case sticla
    /// Poțiunea revine de două ori mai greu.
    case secetaPotiunii
    /// Unii dușmani au un scut de jar.
    case scuturi
}

public struct AshNode: Codable, Identifiable, Sendable {
    public let id: String, branch: String, col: Int, row: Int, name: String, desc: String, fx: FX, value: Double, ranks: Int, cost: Int, needs: [String]
    public func text(rank: Int) -> String { Say.fill(desc, value * Double(max(1, rank))) }
}
public struct RebirthDef: Codable, Sendable {
    public struct Ash: Codable, Sendable { public let base, perLevel, perClear, perRebirth: Double, xpPerAsh, coinsPerAsh: Int }
    public struct Branch: Codable, Identifiable, Sendable { public let id: String, name: String }
    public struct Cycle: Codable, Sendable { public let at: Int, name: String, desc: String, rules: [GameRule], enemies: [String: Double] }
    public let level: Int, zoneDifficulty: String, keep: Int, startPower: Int, zoneStep: Int
    public let ash: Ash, hpPerRebirth, damagePerRebirth, lootPerRebirth: Double
    public let branches: [Branch], cycles: [Cycle], nodes: [AshNode]
    public func node(_ id: String) -> AshNode? { nodes.first { $0.id == id } }
    public func active(_ n: Int) -> [Cycle] { cycles.filter { $0.at <= n } }
}

/// Ce pierde, ce păstrează și ce primește jucătorul dacă renaște acum. Ecranul arată exact aceste valori.
public struct RebirthPreview: Equatable, Sendable {
    public var ash = 0, level = 1, coins = 0, itemsLost = 0, zonesLost = 0, relics = 0, secrets = 0, codex = 0
    public var kept: [Item] = [], next: Int = 1, cycleName: String?, cycleDesc: String?
}

public extension SaveGame {
    private static var def: RebirthDef { GameData.shared.rebirth }

    // MARK: Arborele de Cenușă
    /// Cenușa liberă e derivată, ca punctele de rune: câștigată minus investită.
    var ashSpent: Int { Self.def.nodes.reduce(0) { $0 + $1.cost * min($1.ranks, ash[$1.id] ?? 0) } }
    var ashFree: Int { max(0, ashEarned - ashSpent) }
    func ashRank(_ id: String) -> Int { ash[id] ?? 0 }
    func canInvestAsh(_ n: AshNode) -> Bool { ashRank(n.id) < n.ranks && ashFree >= n.cost && n.needs.allSatisfy { ashRank($0) > 0 } }
    @discardableResult
    mutating func investAsh(_ id: String) -> Bool {
        guard let n = Self.def.node(id), canInvestAsh(n) else { return false }
        ash[id, default: 0] += 1
        return true
    }
    /// Cenușa se poate reașeza oricând, fără pierderi.
    mutating func resetAsh() { ash = [:] }
    /// Bonusurile permanente, adunate din arbore.
    var ashFX: FXMap {
        var m: FXMap = [:]
        for n in Self.def.nodes { let r = min(n.ranks, ashRank(n.id)); if r > 0 { m[n.fx, default: 0] += n.value * Double(r) } }
        return m
    }

    // MARK: Renașterea
    /// Ultima zonă a fost terminată pe dificultatea cerută, în viața aceasta.
    var rebirthZoneDone: Bool { cleared(zone: GameData.shared.zones.last!.id, difficulty: Self.def.zoneDifficulty) }
    var canRebirth: Bool { level >= Self.def.level && rebirthZoneDone }
    func cleared(zone: String, difficulty: String) -> Bool { (1...6).contains { completed["\(zone)-\(difficulty)-\($0)"] != nil } }
    /// Perechi zonă + dificultate terminate în viața aceasta.
    var clears: Int { Set(completed.keys.map { $0.split(separator: "-").prefix(2).joined(separator: "-") }).count }
    var ashGain: Int {
        let a = Self.def.ash
        let v = a.base + a.perLevel * Double(max(0, level - Self.def.level)) + a.perClear * Double(clears) + a.perRebirth * Double(rebirths)
        return Int((v * (1 + (ashFX[.ash] ?? 0))).rounded())
    }
    /// Obiectele dintre care se aleg cele păstrate; cele secrete rămân oricum.
    var choices: [Item] { inventory.filter { !$0.definition().isSecret } }
    func rebirthPreview(keep ids: [String]) -> RebirthPreview {
        var p = RebirthPreview(ash: ashGain, level: level, coins: max(0, coins), zonesLost: clears, relics: relics.count, secrets: secrets.count, codex: codex.count, next: rebirths + 1)
        p.kept = ids.compactMap { item($0) }.map { dormant($0, best: 1) }
        p.itemsLost = choices.count - p.kept.count
        if let c = Self.def.cycles.first(where: { $0.at == rebirths + 1 }) { p.cycleName = c.name; p.cycleDesc = c.desc }
        return p
    }
    /// Un obiect dintr-o viață veche: puterea scade la început, runele se golesc, iar puterea veche rămâne ținută minte.
    func dormant(_ i: Item, best: Int? = nil) -> Item {
        var o = i
        let start = Self.def.startPower + Int(ashFX[.headstart] ?? 0)
        o.full = max(i.power, i.full ?? 0); o.power = min(o.full!, max(start, min(i.power, best ?? bestPower)))
        for k in o.slots.indices { o.slots[k].chosen = nil; o.slots[k].tier = 0 }
        o.isNew = false
        return o
    }
    /// Obiectele adormite țin pasul cu cel mai bun obiect găsit în viața aceasta, până la puterea lor veche.
    mutating func awaken() {
        for k in inventory.indices { if let f = inventory[k].full { inventory[k].power = max(inventory[k].power, min(f, bestPower)); if inventory[k].power >= f { inventory[k].full = nil } } }
    }
    @discardableResult
    mutating func rebirth(keep ids: [String], seed: UInt64, at now: Double = Date().timeIntervalSince1970) -> Bool {
        let picks = Array(Set(ids)).compactMap { item($0) }.filter { !$0.definition().isSecret }
        guard canRebirth, picks.count == min(Self.def.keep, choices.count) else { return false }
        ashEarned += ashGain
        let old = inventory
        rebirths += 1; bestPower = 1; xp = 0; coins = 0; completed = [:]; legacyDifficulty = 0; missionsDone = 0; campChestAt = 0
        let kept = old.filter { i in i.definition().isSecret || picks.contains { $0.id == i.id } }.map { dormant($0) }, st = Loadout.starter
        inventory = kept + [st.melee, st.ranged, st.armor].filter { s in !kept.contains { $0.id == s.id } }
        recycled = Array((recycled + old.map(\.id).filter { item($0) == nil }).suffix(400))
        for s in Slot.allCases {
            equipped[s] = (picks.last { $0.definition().slot == s } ?? kept.last { $0.definition().slot == s } ?? inventory.first { $0.definition().slot == s })!.id
            equippedAt[s] = max(now, (equippedAt[s] ?? 0) + 0.001)
        }
        refreshMerchant(seed: seed); revision += 1
        return true
    }

    // MARK: Regula „viața veche”
    /// Un eveniment de pe ceas dintr-o viață care s-a încheiat pe telefon. Nimic nu se pierde, dar nici nu sare progresul vieții noi:
    /// XP-ul și monedele devin Cenușă, obiectele intră adormite, iar relicvele, victoriile și secretele se adună ca de obicei.
    internal mutating func applyOldLife(_ a: SyncAction) {
        switch a {
        case .reward(.xp(let v)): ashDustXP += max(0, v); settleDust()
        case .reward(.coins(let v)): ashDustCoins += max(0, v); settleDust()
        case .reward(.item(let i)), .purchase(_, let i): if item(i.id) == nil && !recycled.contains(i.id) { inventory.append(dormant(i)); discover(i) } // plătit cu monedele vieții vechi
        case .reward(.relic(let id)): if relics.contains(id) { ashDustCoins += GameData.shared.progression.economy.duplicateRelicCoins; settleDust() } else { apply(Reward.relic(id)) }
        case .reward(.combo(let id)): apply(Reward.combo(id))
        case .reward(.secret(let id)): apply(Reward.secret(id))
        case .equip(let id, let at): equip(id, at: at)
        case .arena(let won, let k): if won { arenaWins += 1 }; kills += k
        case .depth(let n): depthRecord = max(depthRecord, n)
        case .relics(let r, let at): setRelics(r, at: at)
        // plătită cu monedele vieții vechi: obiectul adormit își recâștigă și treapta aceasta
        case .upgrade(let id, _): if let k = inventory.firstIndex(where: { $0.id == id }) { inventory[k].full = max(inventory[k].full ?? 0, inventory[k].power) + 1 }
        case .rune: break // punctele vieții vechi s-au întors toate la renaștere
        }
    }
    private mutating func settleDust() {
        let a = Self.def.ash
        ashEarned += ashDustXP / a.xpPerAsh + ashDustCoins / a.coinsPerAsh
        ashDustXP %= a.xpPerAsh; ashDustCoins %= a.coinsPerAsh
    }
    /// Ține minte în Codex tot ce a fost găsit vreodată.
    mutating func discover(_ i: Item) { codex.insert(i.codexKey) }
}
public extension Item {
    var codexKey: String { rarity == .unic ? def + "!unic" : rarity == .mitic ? def + "!mitic" : def }
}
