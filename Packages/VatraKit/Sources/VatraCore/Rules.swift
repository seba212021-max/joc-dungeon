import Foundation

/// Valorile de luptă, pradă și comerț din `rules.json`.
public struct RulesDef: Codable, Sendable {
    public struct Combat: Codable, Sendable {
        public let shieldLeak, executeBelow, openerAbove, furyBelow, eliteKnock, bossKnock: Double
        public let burnTime, poisonTime, frostTime, weakenTime, weakenMax, leechCap, echoDamage, chainDamage: Double
        public let chainCount: Int
        public let chainRange, explodeRadius, blastArrowRadius, hazardLife, hazardDamage, swingMove, drawMove, slow, auraRadius, whirlDamage, tutorialMinHP: Double
    }
    public struct Enemies: Codable, Sendable {
        public let minionShare, eliteShare, eliteScale, miniHP, miniDamage, miniSpeed, miniScale, lungeSpeed, chargeSpeed, bossChargeSpeed, chargeStun, shamanHeal, bossEssence, bossPhasePause: Double
    }
    public struct World: Codable, Sendable {
        public let heartHeal, crateCoins, crateCoinChance, crateArrowChance, crateHeartChance, chestCoins, secretCoins: Double
        public let chestArrows: Int
        public let hearthHeal: Double
        public let hearthArrows, respawnArrows, campArrows: Int
        public let eliteRareChance, bossSecondRareChance, bossRelicChance, bossCoins, arenaHeal, arenaRelicChance: Double
        public let tutorialCoins, tutorialArrows: Int
        public let tutorialEnemyHP: Double
    }
    public struct Stock: Codable, Sendable {
        public let merchant, arenaChest, campChest: [Rarity: Double]
        public let campChestPower: Double
        public let upgradeOverBest, upgradeOverLevel: Int
        public let threatRarity, threatToRare: Double
    }
    /// Valorile regulilor speciale (dificultăți, renașteri, riscuri).
    public struct Modes: Codable, Sendable {
        public let glassTaken, glassGiven, darkTime, darkDrain, darkKill, ashRadius, ashDamage, shadeChance, shadeDelay, shadeHP, wardChance, wardShare, hasteSpeed, hasteWindup, packDensity: Double
    }
    public let combat: Combat, enemies: Enemies, world: World, stock: Stock, modes: Modes
}

/// Numere în română: „1 monedă”, „5 monede”, „25 de monede”.
public enum Ro {
    /// Înlocuiește {%} și {n} dintr-o descriere cu valoarea dată.
    public static func fill(_ s: String, _ v: Double) -> String {
        s.replacingOccurrences(of: "{%}", with: "\(Int((abs(v) * 100).rounded()))%").replacingOccurrences(of: "{n}", with: "\(Int(abs(v).rounded()))")
    }
    public static func count(_ n: Int, _ one: String, _ many: String) -> String {
        if n == 1 { return "1 \(one)" }
        let r = abs(n) % 100
        return n == 0 || (r >= 1 && r <= 19) ? "\(n) \(many)" : "\(n) de \(many)"
    }
}
