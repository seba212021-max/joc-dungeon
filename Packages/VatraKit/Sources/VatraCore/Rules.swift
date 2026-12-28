import Foundation

/// Valorile de luptă, pradă și comerț din `rules.json`.
public struct RulesDef: Codable, Sendable {
    public struct Combat: Codable, Sendable {
        public let steamRadius, plagueRadius, novaRadius, rollReach, frenzyMax, frenzyTime, momentumTime, stillTime: Double
        public let warp, warpCooldown, killShieldMax, killShieldTime, wispLife, homingRange, bloodFloor, rageCost, boomerangTime: Double, wispMax: Int
        public let shieldLeak, executeBelow, openerAbove, furyBelow, eliteKnock, bossKnock: Double
        public let burnTime, poisonTime, frostTime, weakenTime, weakenMax, leechCap, leechBurst, leechPerSecond, echoDamage, chainDamage: Double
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
        // mecanici de zonă, purtări noi și tipuri de misiuni
        public let wildShare, wetSlow, wetBoost, iceSpeed, iceKnock, honeyFoe, handTick, pulseReach, pulseWidth, pulseSafe, yankTime, yankSpeed, spinSpeed, spinTime, spinDizzy: Double
        public let trapLife, trapArm, trapReach, trapFuse, allyHP, allySpeed, allyNear, allyHeal, huntShare, stalkerHP, restHeal, rushHP: Double
        public let trapMax, riskMax, siegeMax: Int
    }
    public let combat: Combat, enemies: Enemies, world: World, stock: Stock, modes: Modes
}

/// Numere în română: „1 monedă”, „5 monede”, „25 de monede”.
public enum Ro {
    /// Înlocuiește {%} și {n} dintr-o descriere cu valoarea dată.
    public static func fill(_ s: String, _ v: Double) -> String {
        s.replacingOccurrences(of: "{%}", with: decimal(abs(v) * 100) + "%").replacingOccurrences(of: "{n}", with: "\(Int(abs(v).rounded()))")
    }
    /// Număr cu cel mult o zecimală, scris românește: 1,4.
    public static func decimal(_ v: Double) -> String { let r = (v * 10).rounded() / 10; return r == r.rounded() ? "\(Int(r))" : "\(r)".replacingOccurrences(of: ".", with: ",") }
    public static func count(_ n: Int, _ one: String, _ many: String) -> String {
        if n == 1 { return "1 \(one)" }
        let r = abs(n) % 100
        return n == 0 || (r >= 1 && r <= 19) ? "\(n) \(many)" : "\(n) de \(many)"
    }
}
