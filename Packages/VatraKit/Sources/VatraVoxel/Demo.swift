import Foundation
import VatraCore

/// Scene regizate pentru capturi (CI) și previzualizări: botul joacă până când se îndeplinește condiția.
public enum Demo {
    public static func scene(_ name: String, zone: String = "galerii", quality: Quality = .high) -> (GameSim, SceneComposer) {
        let camp = ["inceput": 0, "final": 5, "viata2": 5, "viata4": 5, "viata6": 5, "zece": 10], life = name == "viata" ? 4 : zone.hasPrefix("viata") ? (Int(zone.dropFirst(5)) ?? 2) - 1 : 0 // „tabara:viata4” = tabăra în a patra viață
        let m = MissionConfig(zone: zone.hasPrefix("viata") ? "galerii" : zone, difficulty: "scanteie", threat: 3, seed: 21, rebirth: life, kind: name.hasPrefix("misiune-") ? MissionKind(rawValue: String(name.dropFirst(8))) ?? .drum : .drum)
        var l = BotRun.gear(power: m.power() + 3, seed: 8)
        l.melee = Item(id: "d", def: ["galerii": "sabia", "cisterne": "lantul", "ocna": "coasa", "forja": "facla", "bolta": "spada", "ghetar": "halebarda", "stup": "bici", "arhiva": "rapiera", "orologiu": "buzdugan", "inima": "ancora", "gradina": "samburele"][zone] ?? "sabia", rarity: .unic, power: 9)
        l.armor = Item(id: "e", def: ["galerii": "straie", "cisterne": "zale", "ocna": "sare", "forja": "placi", "bolta": "mantie", "ghetar": "blana", "stup": "pene", "arhiva": "strajer", "orologiu": "clopotar", "inima": "oase", "gradina": "neatins"][zone] ?? "straie", rarity: .rar, power: 9)
        l.rebirths = life
        // „echip-solzi-ancora”: lupta cu un anumit echipament, Mitic
        let gear = name.split(separator: "-").map(String.init)
        if gear[0] == "echip" { for id in gear.dropFirst() { guard let x = GameData.shared.item(id) else { continue }; let i = Item(id: id, def: id, rarity: .mitic, power: 9); switch x.slot { case .melee: l.melee = i; case .ranged: l.ranged = i; case .armor: l.armor = i } } }
        l.relics = ["samanta", "corn", "toiag"]
        if name.hasPrefix("efect-") { l.melee = Item(id: "d", def: "sabia", rarity: .comun, power: 9); l.ranged.slots = []; l.ranged.rarity = .comun; l.relics = ["corn", nil, nil] } // doar efectul cerut, fără focul armei
        let s = GameSim(mode: name == "tabara" ? .camp : name == "arena" ? .arena : .mission, mission: m, loadout: l, tuning: name == "arena" ? .watch() : SimTuning(), campChest: true)
        let c = SceneComposer(s); c.quality = quality
        var bot = Bot(seed: 4, skill: 0.95); let dt = 1.0 / 60
        c.framing = SceneComposer.fightFraming
        let effect = name.split(separator: "-").map(String.init)
        if name == "tabara" { c.campStage = camp[zone] ?? 3 }
        var seen = -1, bossT = 0, facing = false
        // eroul stă lângă pietrele cu semne sau lângă o stelă, cu dușmanii adormiți
        if name == "pietre" || name == "stela" {
            s.lightStones(2)
            if let q = s.props.first(where: { name == "stela" ? $0.kind == .stela && $0.tag < 100 : $0.kind == .runestone }) { s.hero.pos = q.pos + Vec2(1.25, 0.25); s.hero.facing = 1.2 }
            for _ in 0..<40 { s.step(dt, Input()); c.consume(s.drainEvents(), s); c.update(dt, s) }
            return (s, c)
        }
        for k in 0..<60000 {
            let i = name == "tabara" ? Input() : bot.input(s, dt)
            s.step(dt, i); let ev = s.drainEvents(); c.consume(ev, s); c.update(dt, s); _ = c.consumeHitStop(1)
            if s.hero.hp < s.stats.maxHP * 0.6 { s.hero.hp = s.stats.maxHP * 0.8 }
            let foes = s.enemies.filter { $0.state != .asleep && $0.pos.distance(s.hero.pos) < 5 }.count
            if seen < 0 { for e in ev { if case .chestOpened(_, let r) = e, r != nil, r != .comun, name == "cufar" { seen = k } } }
            if s.bossActive { bossT += 1 }
            // eroul stă în fața dușmanilor, spre cameră, ca nimeni să nu fie ascuns
            facing = !s.enemies.contains { $0.state != .asleep && $0.pos.distance(s.hero.pos) < 4 && $0.pos.x + $0.pos.y > s.hero.pos.x + s.hero.pos.y + ($0.boss == nil ? 0.9 : -0.8) }
            let ready: Bool = switch effect[0] {
            case "tabara": k > 90
            case "boss": s.bossActive && s.bossPhaseIndex >= 1 && !s.enemies.contains { $0.boss != nil && ($0.invulnerable > 0 || $0.freezeT > 0 || $0.frostT > 0) } && s.telegraphs.contains { $0.t > $0.duration * 0.55 } && (facing || bossT > 4500)
            case "start": k > 60
            // o misiune anume, la momentul care o arată: însoțitorul în pericol, vânatul în față, mecanica pornită
            case "misiune": k > 400 && foes >= 1 && facing && (s.ally.map { $0.alive && $0.pos.distance(s.hero.pos) < 4 } ?? true) && (effect.last != "vanatoare" || s.enemies.contains { $0.target2 && $0.pos.distance(s.hero.pos) < 4 }) && (effect.last != "bosi" || s.bossActive) || k > 20000
            case "mecanica": k > 200 && foes >= 1 && facing && mechanicShown(s) || k > 24000
            case "cufar": seen >= 0 && k > seen + 26
            case "nivel", "efect", "relicva", "vatra", "vindecare": foes >= 1 && k > 300 && facing && !s.hero.swinging
            default: foes >= 3 && s.hero.swinging && s.hero.swingT > s.hero.swingDuration * 0.4 && !s.telegraphs.isEmpty && (facing || k > 9000)
            }
            if ready { break }
            if s.outcome != .running { break }
        }
        if effect[0] == "efect" { c.clearEffects() }
        // momente cerute anume: se pornește efectul și se lasă să ajungă la vârf
        func play(_ e: [SimEvent], _ sec: Double) { c.consume(e, s); for _ in 0..<Int(sec * 60) { c.update(dt, s) }; _ = c.consumeHitStop(1) }
        // în fața eroului, pe podea liberă, spre cameră dacă se poate
        let ahead = s.hero.pos + ([Vec2(1.7, 1.1), Vec2(1.8, -0.8), Vec2(-0.8, 1.8), Vec2(-1.7, 0.4), Vec2(0.4, -1.7), Vec2(-1.5, -0.6)].first { o in (1...6).allSatisfy { s.dungeon.walkable(s.hero.pos + o * (Double($0) / 5)) } } ?? Vec2(0, 0))
        switch effect[0] {
        case "nivel": c.celebrate(s); play([], 0.55)
        case "vatra": play([.hearthLit(pos: ahead, count: 1)], 0.5)
        case "efect": let el: Element = switch effect.last { case "gheata": .frost; case "otrava": .poison; case "fulger": .lightning; case "umbra": .shadow; case "lumina": .light; case "izbitura": .physical; default: .fire }; play([.explosion(pos: ahead, radius: 1.9, element: el)], el == .lightning ? 0.1 : el == .poison ? 0.45 : 0.22)
        case "vindecare": play([.potion], 0.3)
        case "relicva": play([.relic(id: effect.count > 1 ? effect[1] : "corn", pos: s.hero.pos, radius: 2.6)], 0.25)
        default: break
        }
        return (s, c)
    }
    private static func mechanicShown(_ s: GameSim) -> Bool {
        let p = s.hero.pos
        return switch s.mechanic.kind {
        case .gheata, .miere: s.dungeon.cover(p) > 0
        case .maree: s.tide > 0.9 && s.dungeon.cover(p) == 3
        case .spori, .guri, .stalactite, .glife: s.telegraphs.contains { $0.wild && $0.t > $0.duration * 0.5 && $0.pos.distance(p) < 4 }
        case .ecou: s.echo.map { $0.live && $0.pos.distance(p) > 1.2 && $0.pos.distance(p) < 4 } ?? false
        case .limbi: s.hands.contains { $0.pos.distance(p) < 4.5 }
        case .puls: s.pulses.contains { $0.r > 1.2 && $0.r < 4 && $0.pos.distance(p) < 5 }
        case .sigilii: s.enemies.contains { $0.cut > 0 && $0.pos.distance(p) < 4 }
        }
    }
}
