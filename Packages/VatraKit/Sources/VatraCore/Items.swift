import Foundation

/// Un loc de rună pe un obiect: câteva opțiuni, cel mult una aleasă.
public struct RuneSlot: Codable, Equatable, Sendable {
    public var options: [String]
    public var chosen: String?
    public var tier: Int
    public init(options: [String], chosen: String? = nil, tier: Int = 0) { self.options = options; self.chosen = chosen; self.tier = tier }
    enum CodingKeys: String, CodingKey { case options = "o", chosen = "c", tier = "t" }
    /// Puncte investite: nivelul n costă cost*n, cumulat.
    public func invested(_ d: GameData = .shared) -> Int {
        guard let c = chosen, let r = d.rune(c) else { return 0 }
        return tier > 0 ? (1...tier).reduce(0) { $0 + r.cost * $1 } : 0
    }
}

public struct Item: Codable, Equatable, Identifiable, Sendable {
    public var id: String, def: String, rarity: Rarity, power: Int, slots: [RuneSlot], isNew: Bool
    /// Puterea dinaintea renașterii, cât timp obiectul nu și-a recâștigat-o.
    public var full: Int?
    public init(id: String, def: String, rarity: Rarity, power: Int, slots: [RuneSlot] = [], isNew: Bool = true) {
        self.id = id; self.def = def; self.rarity = rarity; self.power = power; self.slots = slots; self.isNew = isNew
    }
    enum CodingKeys: String, CodingKey { case id = "i", def = "d", rarity = "r", power = "p", slots = "s", isNew = "n", full = "f" }
    public func definition(_ d: GameData = .shared) -> ItemDef { d.item(def) ?? d.items[0] }
    public func name(_ d: GameData = .shared) -> String { let x = definition(d); return rarity == .mitic ? x.mythicName ?? x.uniqueName : rarity == .unic ? x.uniqueName : x.name }
    public func flavor(_ d: GameData = .shared) -> String { let x = definition(d); return rarity == .mitic ? x.mythicDesc ?? x.uniqueDesc : rarity == .unic ? x.uniqueDesc : x.desc }
    /// Runele care au măcar o treaptă investită.
    public var activeRunes: [String] { slots.compactMap { $0.tier > 0 ? $0.chosen : nil } }
    public func tierCap(_ r: RuneDef, _ d: GameData = .shared) -> Int { min(r.values.count, d.progression.loot.tierCap[rarity] ?? r.values.count) }
    public func investedPoints(_ d: GameData = .shared) -> Int { slots.reduce(0) { $0 + $1.invested(d) } }

    /// Efectele obiectului: de bază, unice și rune.
    public func effects(_ d: GameData = .shared) -> FXMap {
        let x = definition(d)
        var m = x.fx ?? [:]
        if rarity >= .unic { m.merge(x.uniqueFX, uniquingKeysWith: +) }
        if rarity == .mitic, let f = x.mythicFX { m.merge(f, uniquingKeysWith: +) }
        for s in slots { if let c = s.chosen, s.tier > 0, let r = d.rune(c) { m[r.fx, default: 0] += r.values[min(s.tier, r.values.count) - 1]; if let p = r.price { m.merge(p, uniquingKeysWith: +) } } }
        return m
    }
    /// Multiplicator din putere și raritate.
    public func scale(_ d: GameData = .shared) -> Double { Formula.powerScale(Double(power), d) * (d.progression.loot.rarityStat[rarity] ?? 1) }
}

public enum Formula {
    public static func powerScale(_ p: Double, _ d: GameData = .shared) -> Double { pow(d.progression.growth, max(0, p - 1)) }
    /// Damage final: bază × scală × combo × (1+bonusuri) × critic.
    public static func damage(base: Double, scale: Double, combo: Double = 1, bonus: Double = 0, crit: Double = 1, weaken: Double = 0) -> Double {
        max(1, base * scale * combo * max(0.1, 1 + bonus) * crit * (1 - clamp(weaken, 0, 0.9)))
    }
    public static func mitigated(_ dmg: Double, reduction: Double) -> Double { max(1, dmg * (1 - clamp(reduction, 0, 0.75))) }
    public static func xpForLevel(_ level: Int, _ d: GameData = .shared) -> Int { Int(d.progression.xpBase * pow(Double(level), d.progression.xpExponent)) }
    /// XP total necesar pentru a ajunge la nivelul dat.
    public static func totalXP(toReach level: Int, _ d: GameData = .shared) -> Int { level <= 1 ? 0 : (1..<level).reduce(0) { $0 + xpForLevel($1, d) } }
    public static func level(xp: Int, _ d: GameData = .shared) -> (level: Int, into: Int, need: Int) {
        var l = 1, x = xp
        while l < d.progression.maxLevel { let n = xpForLevel(l, d); if x < n { return (l, x, n) }; x -= n; l += 1 }
        return (l, 0, 1)
    }
}

/// Echipamentul activ, copiat în simulare.
public struct Loadout: Codable, Equatable, Sendable {
    public var melee: Item, ranged: Item, armor: Item, relics: [String?]
    /// Bonusuri permanente, din arborele de Cenușă.
    public var bonus: FXMap = [:]
    /// Câte renașteri are eroul: îi schimbă înfățișarea.
    public var rebirths = 0
    public init(melee: Item, ranged: Item, armor: Item, relics: [String?], bonus: FXMap = [:], rebirths: Int = 0) { self.melee = melee; self.ranged = ranged; self.armor = armor; self.relics = relics; self.bonus = bonus; self.rebirths = rebirths }
    public var power: Double { Double(melee.power + ranged.power + armor.power) / 3 }
    /// Combinațiile de rune active acum, pe toate piesele purtate.
    public func combos(_ d: GameData = .shared) -> [ComboDef] { let on = Set([melee, ranged, armor].flatMap(\.activeRunes)); return d.combos.filter { on.isSuperset(of: $0.runes) } }
    /// Seturile din care porți cel puțin două piese.
    public func sets(_ d: GameData = .shared) -> [(set: SetDef, pieces: Int)] {
        let on = [melee.def, ranged.def, armor.def]
        return d.sets.compactMap { s in let n = on.filter(s.items.contains).count; return n > 1 ? (s, n) : nil }
    }
    /// Efectele date de seturi și combinații.
    public func synergy(_ d: GameData = .shared) -> FXMap {
        var m: FXMap = [:]
        for c in combos(d) { m.merge(c.fx, uniquingKeysWith: +) }
        for s in sets(d) { m.merge(s.set.two, uniquingKeysWith: +); if s.pieces > 2 { m.merge(s.set.three, uniquingKeysWith: +) } }
        return m
    }
    public static var starter: Loadout {
        Loadout(melee: Item(id: "start-melee", def: "sabia", rarity: .comun, power: 1, slots: [RuneSlot(options: ["precizie", "graba"])], isNew: false),
                ranged: Item(id: "start-ranged", def: "arc", rarity: .comun, power: 1, isNew: false),
                armor: Item(id: "start-armor", def: "straie", rarity: .comun, power: 1, isNew: false), relics: ["corn", nil, nil])
    }
}

/// Valori calculate din echipament.
public struct HeroStats: Sendable {
    public var maxHP: Double, reduction: Double, speed: Double
    public var meleeDamage: Double, meleeRate: Double, rangedDamage: Double, rangedRate: Double
    public var maxArrows: Int, rollCooldown: Double, potionCooldown: Double, relicScale: Double
    public var meleeFX: FXMap, rangedFX: FXMap, all: FXMap
    public init(_ l: Loadout, _ d: GameData = .shared) {
        let h = d.progression.hero, m = l.melee.definition(d), r = l.ranged.definition(d), a = l.armor.definition(d)
        let af = l.armor.effects(d).merging(l.bonus, uniquingKeysWith: +).merging(l.synergy(d), uniquingKeysWith: +)
        meleeFX = l.melee.effects(d).merging(af, uniquingKeysWith: +)
        rangedFX = l.ranged.effects(d).merging(af, uniquingKeysWith: +)
        let total = l.melee.effects(d).merging(l.ranged.effects(d), uniquingKeysWith: +).merging(af, uniquingKeysWith: +)
        all = total
        func g(_ f: FX) -> Double { total[f] ?? 0 }
        maxHP = (h.hp + (a.hp ?? 0) * (d.progression.loot.rarityStat[l.armor.rarity] ?? 1)) * Formula.powerScale(Double(l.armor.power), d) * (1 + g(.maxHP))
        reduction = clamp((a.reduction ?? 0) * (0.9 + 0.1 * (d.progression.loot.rarityStat[l.armor.rarity] ?? 1)) + g(.reduction), 0, 0.75)
        speed = h.speed * (1 + g(.moveSpeed))
        meleeDamage = (m.damage ?? 1) * l.melee.scale(d)
        meleeRate = (m.speed ?? 1) * (1 + (meleeFX[.attackSpeed] ?? 0))
        rangedDamage = (r.damage ?? 1) * l.ranged.scale(d) * (1 + g(.arrowDamage))
        rangedRate = (r.speed ?? 1) * (1 + (rangedFX[.attackSpeed] ?? 0))
        maxArrows = h.arrowsMax + Int(g(.arrows))
        rollCooldown = h.rollCooldown * (1 - min(0.6, g(.rollCooldown)))
        potionCooldown = h.potionCooldown * (1 - min(0.6, g(.potionCooldown)))
        relicScale = Formula.powerScale(l.power, d) * (1 + g(.relicDamage))
    }
}
