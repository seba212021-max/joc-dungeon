import Foundation

public enum Reward: Codable, Equatable, Sendable {
    case xp(Int), coins(Int), item(Item), relic(String)
}

/// Generarea prăzii. Tot ce ține de șanse vine din JSON.
public struct LootRoller: Sendable {
    public var rng: SeededRNG
    public let power: Double, rarity: [Rarity: Double], luck: Double
    let d: GameData
    public init(mission: MissionConfig, luck: Double = 0, seed: UInt64, data: GameData = .shared) {
        d = data; rng = SeededRNG(seed: seed); self.luck = luck; power = mission.power(data)
        rarity = Self.weights(mission, luck: luck, data)
    }
    public init(power: Double, rarity: [Rarity: Double], seed: UInt64, data: GameData = .shared) {
        d = data; rng = SeededRNG(seed: seed); luck = 0; self.power = power; self.rarity = rarity
    }
    /// Amenințarea mută greutate de la Comun spre Rar și Unic.
    public static func weights(_ m: MissionConfig, luck: Double, _ d: GameData = .shared) -> [Rarity: Double] {
        let b = d.difficulty(m.difficulty).rarity
        let shift = min((b[.comun] ?? 0) * 0.9, (b[.comun] ?? 0) * (d.threat.rarityShiftPerThreat * Double(m.threat - 1) * d.rules.stock.threatRarity + luck + d.rebirth.lootPerRebirth * Double(m.rebirth)))
        return [.comun: (b[.comun] ?? 0) - shift, .rar: (b[.rar] ?? 0) + shift * d.rules.stock.threatToRare, .unic: (b[.unic] ?? 0) + shift * (1 - d.rules.stock.threatToRare)]
    }
    public mutating func item(minRarity: Rarity = .comun, slot: Slot? = nil, bonusPower: Int = 0, id: String? = nil) -> Item {
        let w = rarity.filter { $0.key >= minRarity }
        let r = w.values.reduce(0, +) > 0 ? rng.pick(weighted: w) : minRarity
        let pool = slot == nil ? { let s = rng.pick(Slot.allCases); return d.items.filter { $0.slot == s } }() : d.items.filter { $0.slot == slot }
        let def = rng.pick(pool)
        let l = d.progression.loot
        let p = max(1, Int((power + rng.range(-l.powerSpread, l.powerSpread * 0.75)).rounded()) + (l.rarityPower[r] ?? 0) + bonusPower)
        let n = rng.weighted(l.slotWeights[r] ?? [1])
        return Item(id: id ?? Self.uniqueID(&rng), def: def.id, rarity: r, power: p, slots: runeSlots(n, def.slot))
    }
    mutating func runeSlots(_ n: Int, _ slot: Slot) -> [RuneSlot] {
        var pool = rng.shuffled(d.runes.filter { $0.slots.contains(slot) }.map(\.id))
        return (0..<n).map { _ in
            let k = min(pool.count, 3)
            let o = Array(pool.prefix(k)); pool.removeFirst(k)
            return RuneSlot(options: o)
        }.filter { !$0.options.isEmpty }
    }
    /// ID aleator pe 128 de biți; combină RNG-ul cu entropie reală, ca două dispozitive să nu genereze același ID.
    static func uniqueID(_ rng: inout SeededRNG) -> String { UUID().uuidString }
    public mutating func coins(_ base: Double) -> Int { max(1, Int((base * rng.range(1 - d.progression.loot.coinSpread, 1 + d.progression.loot.coinSpread)).rounded())) }
}
