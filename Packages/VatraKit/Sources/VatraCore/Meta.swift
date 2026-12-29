import Foundation

/// Serviciile din tabără și regulile de deblocare.
public extension SaveGame {
    private static var eco: EconomyDef { GameData.shared.progression.economy }

    // Fierar
    static func recycleValue(_ i: Item) -> Int { Int((eco.recycleCoins[i.rarity] ?? 5) * pow(eco.priceGrowth, Double(i.power - 1))) }
    /// Reciclează un obiect neechipat. Punctele din rune redevin libere, integral.
    @discardableResult
    mutating func recycle(_ id: String) -> Int? {
        guard let i = item(id), !isEquipped(i), !i.definition().isSecret else { return nil }
        inventory.removeAll { $0.id == id }; recycled = Array((recycled + [id]).suffix(200))
        let v = Self.recycleValue(i); coins += v
        return v
    }
    static func upgradeCost(_ i: Item) -> Int { Int(eco.upgradeBase * pow(eco.upgradeGrowth, Double(i.power - 1)) * (eco.upgradeRarity[i.rarity] ?? 1)) }
    /// Prețul din tabără, după reducerea din arborele de Cenușă.
    func discounted(_ v: Int) -> Int { max(1, Int((Double(v) * (1 - min(0.5, ashFX[.discount] ?? 0))).rounded())) }
    func upgradeCost(of i: Item) -> Int { discounted(Self.upgradeCost(i)) }
    func price(of i: Item) -> Int { discounted(Self.price(i)) }
    var relicCost: Int { discounted(Self.relicPrice) }
    /// Întărirea nu poate depăși cel mai puternic obiect găsit vreodată (plus unu). Obiectele întărite nu ridică limita.
    var upgradeCap: Int { let r = GameData.shared.rules.stock; return max(1, bestPower) + (level >= r.upgradeOverLevel ? r.upgradeOverBest : 0) }
    func canUpgrade(_ i: Item) -> Bool { i.power < upgradeCap && coins >= upgradeCost(of: i) }
    @discardableResult
    mutating func upgrade(_ id: String) -> Bool {
        guard let k = inventory.firstIndex(where: { $0.id == id }), canUpgrade(inventory[k]) else { return false }
        coins -= upgradeCost(of: inventory[k]); inventory[k].power += 1
        if let f = inventory[k].full, inventory[k].power >= f { inventory[k].full = nil }
        return true
    }

    // Negustor
    static func price(_ i: Item) -> Int { Int((eco.merchantPrice[i.rarity] ?? 50) * pow(eco.priceGrowth, Double(i.power - 1))) }
    static var relicPrice: Int { Int(eco.relicPrice) }
    static var rerollPrice: Int { eco.merchantReroll }
    /// Puterea celei mai grele misiuni terminate în viața aceasta.
    var reach: Double {
        let d = GameData.shared
        return completed.keys.compactMap { k -> Double? in
            let p = k.split(separator: "-").map(String.init); guard p.count == 3, let t = Int(p[2]), d.zones.contains(where: { $0.id == p[0] }) else { return nil }
            return MissionConfig(zone: p[0], difficulty: p[1], threat: t, seed: 1).power()
        }.max() ?? 1
    }
    /// Ce se vinde ține pasul cu eroul, dar nu trece de locurile în care a ajuns: banii nu pot sări peste zone.
    var shopPower: Double { max(1, min(loadout.power, reach + 1)) }
    mutating func refreshMerchant(seed: UInt64) {
        let d = GameData.shared
        var l = LootRoller(power: shopPower, rarity: d.rules.stock.merchant, seed: seed)
        merchant = MerchantStock()
        merchant.items = (0..<Self.eco.merchantSlots).map { k in l.item(slot: k < 3 ? Slot.allCases[k] : nil) }
        let missing = d.relics.map(\.id).filter { !relics.contains($0) }
        merchant.relic = missing.isEmpty ? nil : l.rng.pick(missing)
    }
    @discardableResult
    mutating func buy(_ id: String) -> Bool {
        guard let i = merchant.items.first(where: { $0.id == id }), !merchant.sold.contains(id), coins >= price(of: i) else { return false }
        coins -= price(of: i); merchant.sold.insert(id); inventory.append(i); found(i)
        return true
    }
    @discardableResult
    mutating func buyRelic() -> Bool {
        guard let r = merchant.relic, !relics.contains(r), coins >= relicCost else { return false }
        coins -= relicCost; merchant.relic = nil; apply(Reward.relic(r))
        return true
    }
    @discardableResult
    mutating func rerollMerchant(seed: UInt64) -> Bool {
        guard coins >= Self.rerollPrice else { return false }
        coins -= Self.rerollPrice; let n = merchant.rerolls + 1; refreshMerchant(seed: seed); merchant.rerolls = n
        return true
    }

    // Hartă
    func isUnlocked(zone: String, difficulty: String) -> Bool {
        if zone == GameData.shared.secrets.zone { return hiddenZoneOpen && isUnlocked(zone: GameData.shared.zones[0].id, difficulty: difficulty) }
        let d = GameData.shared, z = d.zoneIndex(zone), k = d.difficulties.firstIndex { $0.id == difficulty } ?? 0
        if k > legacyDifficulty, !cleared(zone: d.zones.last!.id, difficulty: d.difficulties[k - 1].id) { return false }
        // după prima renaștere drumul e cunoscut: o zonă terminată le deschide pe următoarele două
        let step = rebirths > 0 ? d.rebirth.zoneStep : 1
        return z < step || (1...step).contains { cleared(zone: d.zones[z - $0].id, difficulty: difficulty) }
    }
    /// Tipurile de misiuni se deschid după numărul de zone terminate vreodată și rămân deschise după renaștere.
    func isUnlocked(_ k: MissionKind) -> Bool { everCleared.count >= GameData.shared.mission(k).after }
    var risksUnlocked: Bool { !everCleared.isEmpty }
    /// Etajele de la care poate începe coborârea: 1, 11, 21… până la record.
    var depthStarts: [Int] { stride(from: 1, through: max(1, depthRecord + 1), by: Int(GameData.shared.mission(.adancul).every ?? 10)).map { $0 } }
    /// Un etaj terminat: recordul se ține minte pe loc, chiar dacă următorul e pierdut.
    mutating func floorCleared(_ n: Int) { depthRecord = max(depthRecord, n) }
    var campChestReady: Bool { missionsDone >= campChestAt }
    mutating func missionCompleted(_ m: MissionConfig, seed: UInt64) {
        missionsDone += 1
        if m.kind == .drum { completed[m.key, default: 0] += 1; if GameData.shared.zones.contains(where: { $0.id == m.zone }) { everCleared.insert(m.zone) } } else { missionTypes[m.kind.rawValue, default: 0] += 1 }
        if m.kind == .adancul { depthRecord = max(depthRecord, m.floor) }
        refreshMerchant(seed: seed)
    }
    mutating func campChestOpened() { campChestAt = missionsDone + Self.eco.campChestEvery }

    /// Cufărul ascuns din tabără.
    func campChest(seed: UInt64) -> Item {
        let r = GameData.shared.rules.stock
        var l = LootRoller(power: shopPower + r.campChestPower, rarity: r.campChest, seed: seed)
        return l.item()
    }

    // Magazinul ceasului
    static func arenaChest(power: Double, seed: UInt64) -> Item {
        var l = LootRoller(power: max(1, power), rarity: GameData.shared.rules.stock.arenaChest, seed: seed)
        return l.item()
    }
}

// MARK: Modurile ceasului
public extension SaveGame {
    /// Modurile se deschid după câteva victorii pe ceas; progresul de pe telefon le deschide mai repede.
    func isUnlocked(_ m: WatchMode, _ d: GameData = .shared) -> Bool {
        guard let g = d.outings.gates[m.rawValue] else { return false }
        return arenaWins >= g.wins || g.zones > 0 && everCleared.count >= g.zones
    }
    /// Câte victorii mai trebuie.
    func winsLeft(_ m: WatchMode, _ d: GameData = .shared) -> Int { isUnlocked(m, d) ? 0 : max(0, (d.outings.gates[m.rawValue]?.wins ?? 0) - arenaWins) }
}

// MARK: Echipament ales singur
public extension SaveGame {
    /// Cel mai bun obiect pentru un loc: putere și raritate, apoi runele deja puse. La egalitate rămâne cel purtat.
    func best(_ s: Slot) -> Item {
        let on = equippedItem(s); func score(_ i: Item) -> Double { i.scale() * (1 + 0.01 * Double(i.investedPoints())) }
        return inventory.filter { $0.definition().slot == s }.reduce(on) { score($1) > score($0) + 1e-9 ? $1 : $0 }
    }
    /// Obiectele care ar înlocui ce porți acum.
    var better: [Item] { Slot.allCases.compactMap { let b = best($0); return b.id == equippedItem($0).id ? nil : b } }
}
