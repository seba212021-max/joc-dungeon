import Foundation

public enum Rarity: String, Codable, CaseIterable, Comparable, CodingKeyRepresentable, Sendable {
    case comun, rar, unic, mitic
    public var name: String { switch self { case .comun: "Comun"; case .rar: "Rar"; case .unic: "Unic"; case .mitic: "Mitic" } }
    public var rank: Int { Self.allCases.firstIndex(of: self)! }
    public static func < (a: Rarity, b: Rarity) -> Bool { a.rank < b.rank }
}

public enum Slot: String, Codable, CaseIterable, CodingKeyRepresentable, Sendable {
    case melee, ranged, armor
    public var name: String { switch self { case .melee: "Armă"; case .ranged: "Arc"; case .armor: "Armură" } }
}

/// Efecte cumulabile, folosite de obiecte unice și rune. Valorile vin din JSON.
public enum FX: String, Codable, CaseIterable, CodingKeyRepresentable, Sendable {
    case burn, poison, chain, frost, lifesteal, crit, critDamage, execute, opener, shockwave, echo, weaken, explode
    case attackSpeed, arrowReturn, pierce, multishot, blastArrow, arrowDamage, arrows
    case maxHP, thorns, aura, rollCooldown, rollFire, potionCooldown, relicCooldown, relicDamage
    case essence, luck, moveSpeed, dodge, fury, killHeal
    // bonusuri generale, folosite mai ales de arborele de Cenușă
    case damage, reduction, bossDamage, xp, coins, lives, potionHeal, regen, lastStand, drops, mythicLuck, discount, runePoints, headstart, ash
    /// Descriere scurtă pentru efectele de bază ale obiectelor.
    public func describe(_ v: Double) -> String {
        let p = "\(v >= 0 ? "+" : "")\(Int((v * 100).rounded()))%"
        switch self {
        case .burn: return "Arde: \(p) daune în timp"
        case .poison: return "Otrăvește: \(p) daune în timp"
        case .chain: return "Fulger în lanț: \(p) șansă"
        case .frost: return "Încetinește: \(p) șansă"
        case .lifesteal: return "Fură viață: \(p) din daune"
        case .crit: return "\(p) șansă critică"
        case .critDamage: return "\(p) daune critice"
        case .execute: return "\(p) daune la dușmani răniți"
        case .opener: return "\(p) daune la viață plină"
        case .shockwave: return "Undă la a treia lovitură: \(p)"
        case .echo: return "Lovitură dublă: \(p) șansă"
        case .weaken: return "Slăbește dușmanii: \(p)"
        case .explode: return "Dușmanii uciși explodează: \(p)"
        case .attackSpeed: return "\(p) viteză de atac"
        case .arrowReturn: return "Păstrează săgeata: \(p) șansă"
        case .pierce: return "Străpunge +\(Int(v))"
        case .multishot: return "+\(Ro.count(Int(v), "săgeată", "săgeți")) pe tragere"
        case .blastArrow: return "Săgeți explozive: \(p)"
        case .arrowDamage: return "\(p) daune cu arcul"
        case .arrows: return "+\(Ro.count(Int(v), "săgeată", "săgeți")) în tolbă"
        case .maxHP: return "\(p) viață maximă"
        case .thorns: return "Întoarce \(p) din daune"
        case .aura: return "Aură de jar: \(p) pe secundă"
        case .rollCooldown: return "Rostogolire mai deasă: \(p)"
        case .rollFire: return "Rostogolire cu foc: \(p)"
        case .potionCooldown: return "Poțiune mai deasă: \(p)"
        case .relicCooldown: return "Relicve mai dese: \(p)"
        case .relicDamage: return "\(p) putere pentru relicve"
        case .essence: return "\(p) esență"
        case .luck: return "\(p) noroc la pradă"
        case .moveSpeed: return "\(p) viteză de mișcare"
        case .dodge: return "\(p) șansă de eschivă"
        case .fury: return "\(p) daune sub jumătate de viață"
        case .killHeal: return "Vindecă \(p) la fiecare dușman ucis"
        case .damage: return "\(p) la toate daunele"
        case .reduction: return "\(p) daune evitate"
        case .bossDamage: return "\(p) daune la elite și boși"
        case .xp: return "\(p) experiență"
        case .coins: return "\(p) monede"
        case .lives: return "\(v >= 0 ? "+" : "−")\(Ro.count(Int(abs(v)), "viață", "vieți")) pe misiune"
        case .potionHeal: return "\(p) la vindecarea poțiunii"
        case .regen: return "\(p) viață pe secundă în afara luptei"
        case .lastStand: return "O lovitură mortală te lasă în viață, o dată la fiecare vatră"
        case .drops: return "\(p) șansă de obiecte de la dușmani"
        case .mythicLuck: return "\(p) șansă de obiecte Mitice"
        case .discount: return "Prețuri mai mici: \(p)"
        case .runePoints: return "+\(Ro.count(Int(v), "punct", "puncte")) de rune"
        case .headstart: return "Obiectele păstrate pornesc cu \(Int(v)) mai sus"
        case .ash: return "\(p) Cenușă"
        }
    }
}
public typealias FXMap = [FX: Double]

public struct ItemDef: Codable, Identifiable, Sendable {
    public let id: String, slot: Slot, name: String, desc: String, style: String
    public let damage: Double?, speed: Double?, range: Double?, arc: Double?, finisher: Double?, knock: Double?
    public let projectile: Double?, count: Int?, spread: Double?, pierce: Int?
    public let hp: Double?, reduction: Double?
    public let fx: FXMap?
    public let uniqueName: String, uniqueDesc: String, uniqueFX: FXMap
}

public struct RuneDef: Codable, Identifiable, Sendable {
    public let id: String, name: String, desc: String, fx: FX, slots: [Slot], values: [Double], cost: Int
    public func text(tier: Int) -> String {
        let v = values[clamp(tier, 1, values.count) - 1]
        return desc.replacingOccurrences(of: "{%}", with: "\(Int((v * 100).rounded()))%").replacingOccurrences(of: "{n}", with: "\(Int(v))")
    }
}

public enum RelicKind: String, Codable, Sendable { case push, lightning, haste, shield, bomb, freeze, heal, wisp, quiver, dash, whirl, beam }
public struct RelicDef: Codable, Identifiable, Sendable {
    public let id: String, name: String, desc: String, kind: RelicKind
    public let cooldown: Double, essence: Double, power: Double, radius: Double, duration: Double, count: Int?
}

public enum Behavior: String, Codable, CaseIterable, Sendable {
    case chaser, bomber, archer, brute, flyer, splitter, lunger, shielded, caster, burrower, charger, shaman, summoner, teleporter, turret, dummy, boss
}
public enum HazardKind: String, Codable, Sendable { case fire, frost, poison, heal }
public struct EnemyDef: Codable, Identifiable, Sendable {
    public let id: String, name: String, behavior: Behavior
    public let hp: Double, damage: Double, speed: Double, radius: Double, range: Double, windup: Double, recover: Double, cooldown: Double
    public let xp: Double, coins: Double, essence: Double, knock: Double
    public let area: Double?, projectile: Double?, count: Int?, summon: String?, hazard: HazardKind?
}
public struct EliteDef: Codable, Identifiable, Sendable {
    public let id: String, name: String, hp: Double, damage: Double, speed: Double, windup: Double
    public let trail: HazardKind?, leech: Double?, storm: Double?, blast: Double?
}
public enum BossAttackKind: String, Codable, Sendable { case slam, cone, rain, summon, charge, volley, ring, pools, leap, line, cross, beam, blink }
public struct BossAttack: Codable, Sendable {
    public let kind: BossAttackKind, windup: Double
    public let size: Double?, width: Double?, angle: Double?, count: Int?, projectile: Double?, damage: Double?, summon: String?, hazard: HazardKind?
}
public struct BossPhase: Codable, Sendable { public let below: Double, cooldown: Double, speed: Double, attacks: [BossAttack] }
public struct BossDef: Codable, Identifiable, Sendable {
    public let id: String, name: String, title: String, hp: Double, damage: Double, speed: Double, radius: Double, xp: Double, coins: Double, phases: [BossPhase]
}
public struct ZoneDef: Codable, Identifiable, Sendable { public let id: String, name: String, desc: String, enemies: [String: Double], boss: String }
public struct DifficultyDef: Codable, Identifiable, Sendable {
    public let id: String, name: String, basePower: Double, enemyHP: Double, enemyDamage: Double, coins: Double, xp: Double, density: Double, eliteChance: Double, rarity: [Rarity: Double]
    public let rules: [GameRule]?, desc: String?
}
public struct ThreatDef: Codable, Sendable {
    public let powerPerThreat: Double, powerPerZone: Double, hpPerThreat: Double, damagePerThreat: Double, elitePerThreat: Double, rarityShiftPerThreat: Double, coinsPerThreat: Double, xpPerThreat: Double, densityPerThreat: Double
}
public struct HeroDef: Codable, Sendable {
    public let hp, speed, radius, regenDelay, regenPerSecond, rollCooldown, rollTime, rollSpeed, rollInvulnerable: Double
    public let potionHeal, potionCooldown, potionTime: Double
    public let arrowsStart: Int, arrowsMax: Int
    public let essenceMax, comboWindow: Double
    public let comboDamage: [Double]
    public let lives: Int
    public let hurtInvulnerable, critChance, critDamage, assistRange: Double
}
public struct LootDef: Codable, Sendable {
    public let enemyItemChance, eliteItemChance, relicChance, arrowChance, heartChance, coinSpread, powerSpread: Double
    public let slotWeights: [Rarity: [Double]], rarityStat: [Rarity: Double], rarityPower: [Rarity: Int]
}
public struct EconomyDef: Codable, Sendable {
    public let recycleCoins: [Rarity: Double], upgradeBase, upgradeGrowth: Double, upgradeRarity: [Rarity: Double]
    public let merchantSlots: Int, merchantPrice: [Rarity: Double], relicPrice: Double, merchantReroll: Int, duplicateRelicCoins: Int, campChestEvery: Int, priceGrowth: Double
}
public struct ProgressionDef: Codable, Sendable {
    public let growth: Double, maxLevel: Int, xpBase: Double, xpExponent: Double, runePointsPerLevel: Int
    public let hero: HeroDef, loot: LootDef, economy: EconomyDef
}
public struct WatchDef: Codable, Sendable {
    public let enemySpeed, enemyDamage, windup, enemyCooldown, projectileSpeed, enemyHP, heroSpeed: Double
    public let maxEnemies: Int
    public let coins, xp, minDuration, maxDuration: Double
    public let waves: [Int]
    public let restBetweenWaves, rewardItemChance, hapticLead: Double
    public let chestPrice: Int
    public let autoShootMin, autoPotion: Double
}

/// O cameră scrisă manual, ca text.
public struct RoomTemplate: Sendable {
    public let id: String, kind: String, zone: String
    public let rows: [[Character]]
    public var width: Int { rows.first?.count ?? 0 }
    public var height: Int { rows.count }
}

/// Toate datele de echilibrare, încărcate o singură dată din resurse.
public struct GameData: Sendable {
    public let items: [ItemDef], runes: [RuneDef], relics: [RelicDef], enemies: [EnemyDef], elites: [EliteDef], bosses: [BossDef]
    public let zones: [ZoneDef], difficulties: [DifficultyDef], threat: ThreatDef, progression: ProgressionDef, watch: WatchDef, rules: RulesDef, rebirth: RebirthDef
    public let rooms: [RoomTemplate], maps: [RoomTemplate]
    private let itemIndex: [String: ItemDef], runeIndex: [String: RuneDef], relicIndex: [String: RelicDef], enemyIndex: [String: EnemyDef], bossIndex: [String: BossDef]

    public static let shared = GameData()

    init() {
        func load<T: Decodable>(_ n: String) -> T {
            guard let u = Bundle.module.url(forResource: n, withExtension: "json"), let d = try? Data(contentsOf: u) else { fatalError("Lipsește \(n).json") }
            do { return try JSONDecoder().decode(T.self, from: d) } catch { fatalError("\(n).json invalid: \(error)") }
        }
        items = load("items"); runes = load("runes"); relics = load("relics"); enemies = load("enemies"); elites = load("elites"); bosses = load("bosses")
        zones = load("zones"); difficulties = load("difficulties"); threat = load("threat"); progression = load("progression"); watch = load("watch"); rules = load("rules"); rebirth = load("rebirth")
        rooms = Self.parse("rooms"); maps = Self.parse("maps")
        itemIndex = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
        runeIndex = Dictionary(uniqueKeysWithValues: runes.map { ($0.id, $0) })
        relicIndex = Dictionary(uniqueKeysWithValues: relics.map { ($0.id, $0) })
        enemyIndex = Dictionary(uniqueKeysWithValues: enemies.map { ($0.id, $0) })
        bossIndex = Dictionary(uniqueKeysWithValues: bosses.map { ($0.id, $0) })
    }
    public func item(_ id: String) -> ItemDef? { itemIndex[id] }
    public func rune(_ id: String) -> RuneDef? { runeIndex[id] }
    public func relic(_ id: String) -> RelicDef? { relicIndex[id] }
    public func enemy(_ id: String) -> EnemyDef? { enemyIndex[id] }
    public func boss(_ id: String) -> BossDef? { bossIndex[id] }
    public func elite(_ id: String) -> EliteDef? { elites.first { $0.id == id } }
    public func zone(_ id: String) -> ZoneDef { zones.first { $0.id == id } ?? zones[0] }
    public func zoneIndex(_ id: String) -> Int { zones.firstIndex { $0.id == id } ?? 0 }
    public func difficulty(_ id: String) -> DifficultyDef { difficulties.first { $0.id == id } ?? difficulties[0] }
    public func map(_ id: String) -> RoomTemplate { maps.first { $0.id == id }! }

    static func parse(_ name: String) -> [RoomTemplate] {
        guard let u = Bundle.module.url(forResource: name, withExtension: "txt"), let s = try? String(contentsOf: u, encoding: .utf8) else { fatalError("Lipsește \(name).txt") }
        var out: [RoomTemplate] = [], head: [String] = [], rows: [[Character]] = []
        func flush() { if head.count == 3 { out.append(RoomTemplate(id: head[0], kind: head[1], zone: head[2], rows: rows)) }; rows = [] }
        for l in s.split(separator: "\n") where !l.hasPrefix(";") {
            if l.hasPrefix("@") { flush(); head = l.dropFirst().split(separator: " ").map(String.init) } else { rows.append(Array(l)) }
        }
        flush()
        return out
    }
}

/// Alegerea unei misiuni și scalarea ei.
public struct MissionConfig: Codable, Equatable, Hashable, Sendable {
    public var zone: String, difficulty: String, threat: Int, seed: UInt64
    /// A câta viață a eroului: renașterile aduc reguli și dușmani noi.
    public var rebirth = 0
    public init(zone: String, difficulty: String, threat: Int, seed: UInt64, rebirth: Int = 0) { self.zone = zone; self.difficulty = difficulty; self.threat = clamp(threat, 1, 6); self.seed = seed; self.rebirth = rebirth }
    /// Toate regulile active: ale dificultății și ale renașterilor.
    public func rules(_ d: GameData = .shared) -> Set<GameRule> { Set((d.difficulty(difficulty).rules ?? []) + d.rebirth.active(rebirth).flatMap(\.rules)) }
    /// Dușmanii zonei, plus cei aduși de renașteri.
    public func enemies(_ d: GameData = .shared) -> [String: Double] { d.rebirth.active(rebirth).reduce(into: d.zone(zone).enemies) { $0.merge($1.enemies, uniquingKeysWith: +) } }
    public var key: String { "\(zone)-\(difficulty)-\(threat)" }
    public func power(_ d: GameData = .shared) -> Double {
        d.difficulty(difficulty).basePower + d.threat.powerPerThreat * Double(threat - 1) + d.threat.powerPerZone * Double(d.zoneIndex(zone))
    }
}
