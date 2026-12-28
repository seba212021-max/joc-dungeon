import Foundation
import VatraCore

/// Scene regizate pentru capturi (CI) și previzualizări: botul joacă până când se îndeplinește condiția.
public enum Demo {
    public static func scene(_ name: String, zone: String = "galerii", quality: Quality = .high) -> (GameSim, SceneComposer) {
        let m = MissionConfig(zone: zone, difficulty: "scanteie", threat: 3, seed: 21)
        var l = BotRun.gear(power: m.power() + 3, seed: 8)
        l.melee = Item(id: "d", def: ["galerii": "sabia", "cisterne": "lantul", "ocna": "coasa", "forja": "facla", "bolta": "spada"][zone] ?? "sabia", rarity: .unic, power: 9)
        l.armor = Item(id: "e", def: ["galerii": "straie", "cisterne": "zale", "ocna": "sare", "forja": "placi", "bolta": "mantie"][zone] ?? "straie", rarity: .rar, power: 9)
        l.relics = ["samanta", "corn", "toiag"]
        let s = GameSim(mode: name == "tabara" ? .camp : name == "arena" ? .arena : .mission, mission: m, loadout: l, tuning: name == "arena" ? .watch() : SimTuning(), campChest: true)
        let c = SceneComposer(s); c.quality = quality
        var bot = Bot(seed: 4, skill: 0.95); let dt = 1.0 / 60
        var settle = 0
        for k in 0..<60000 {
            let i = name == "tabara" ? Input() : bot.input(s, dt)
            s.step(dt, i); c.consume(s.drainEvents(), s); c.update(dt, s); _ = c.consumeHitStop(1)
            if s.hero.hp < s.stats.maxHP * 0.6 { s.hero.hp = s.stats.maxHP * 0.8 }
            let foes = s.enemies.filter { $0.state != .asleep && $0.pos.distance(s.hero.pos) < 5 }.count
            let ready: Bool = switch name {
            case "tabara": k > 90
            case "boss": s.bossActive && s.bossPhaseIndex >= 1 && s.telegraphs.contains { $0.big && $0.t > $0.duration * 0.6 } && s.hero.swinging && s.hero.swingT > s.hero.swingDuration * 0.4
            case "start": k > 60
            default: foes >= 3 && s.hero.swinging && s.hero.swingT > s.hero.swingDuration * 0.4 && !s.telegraphs.isEmpty
            }
            if ready { settle += 1; if settle >= 1 { break } }
            if s.outcome != .running { break }
        }
        return (s, c)
    }
}
