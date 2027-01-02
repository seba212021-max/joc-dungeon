import Foundation

/// Jucător automat pentru teste, echilibrare și capturile din CI. Folosește doar informații vizibile și butoanele jucătorului.
public struct Bot {
    var flow: [Int] = [], goal = IPoint(-1, -1), flowVersion = -1, think = 0.0, strafe = 1.0
    var rng: SeededRNG
    public var skill: Double // 0..1: cât de des evită atacurile
    var dodged: Set<Int> = [], seen: Set<Int> = [], missed: Set<Int> = []
    /// Dacă bate pasul pe loc (două dorințe opuse), o vreme merge drept la obiectiv.
    var anchor = Vec2.zero, anchorT = 0.0, commit = 0.0
    /// Cât îi trebuie până observă un pericol nou; se ferește de unul chiar acum?
    public var reaction = 0.0
    public private(set) var fleeing = false
    var noticed: [Int: Double] = [:]
    public init(seed: UInt64 = 1, skill: Double = 0.75, reaction: Double = 0) { rng = SeededRNG(seed: seed); self.skill = skill; self.reaction = reaction }
    private mutating func sees(_ id: Int, _ now: Double) -> Bool { if reaction <= 0 { return true }; if let t = noticed[id] { return now - t >= reaction }; noticed[id] = now; return false }

    public mutating func input(_ s: GameSim, _ dt: Double) -> Input {
        var i = Input(); fleeing = false
        guard s.hero.alive else { return i }
        let h = s.hero
        if h.hp < s.stats.maxHP * 0.45 { i.potion = h.potionCD <= 0 }
        // 1. pericol
        var fresh = Set<Int>(); if reaction > 0 { for t in s.telegraphs where sees(t.id, s.time) { fresh.insert(t.id) }; for p in s.projectiles where p.hostile && sees(p.id, s.time) { fresh.insert(p.id) } }
        let threats = s.telegraphs.filter { !$0.harmless && $0.contains(h.pos, radius: 0.5) && (reaction <= 0 || fresh.contains($0.id)) }
        for t in threats where t.duration - t.t < 0.45 && !dodged.contains(t.id) {
            dodged.insert(t.id)
            if rng.chance(skill) { i.roll = h.rollCD <= 0 }
        }
        var escape = Vec2.zero
        for t in threats where !seen.contains(t.id) { seen.insert(t.id); if !rng.chance(0.15 + 0.85 * skill) { missed.insert(t.id) } }
        for t in threats where !missed.contains(t.id) {
            switch t.shape {
            case .rect: let u = Vec2.fromAngle(t.angle).perpendicular; escape += u * ((h.pos - t.pos).dot(u) >= 0 ? 1 : -1)
            default: escape += (h.pos - t.pos).normalized
            }
        }
        for z in s.zones where z.hostile && z.pos.distance(h.pos) < z.radius + 0.3 { escape += (h.pos - z.pos).normalized }
        for p in s.projectiles where p.hostile && p.pos.distance(h.pos) < 2.2 && p.vel.dot(h.pos - p.pos) > 0 && !missed.contains(p.id) && (reaction <= 0 || fresh.contains(p.id)) {
            if !seen.contains(p.id) { seen.insert(p.id); if !rng.chance(0.1 + 0.8 * skill) { missed.insert(p.id); continue } }
            let u = p.vel.normalized.perpendicular; escape += u * ((h.pos - p.pos).dot(u) >= 0 ? 0.7 : -0.7); if p.pos.distance(h.pos) < 0.9 && rng.chance(skill * 0.15) { i.roll = true } }
        for b in s.beams { let d = h.pos - b.pos, rel = angleDelta(b.angle, d.angle); if rel * b.rate > -0.2 && abs(rel) < 0.9 { escape += Vec2.fromAngle(b.angle + (b.rate > 0 ? 1.4 : -1.4)) } }

        // limbile ceasului: ieși din calea lor; cercurile: rostogolire prin ele
        for q in s.hands where q.pos.distance(h.pos) < q.length + 0.6 {
            let d = h.pos - q.pos, rel = angleDelta(q.angle, d.angle) * (q.rate > 0 ? 1 : -1)
            if rel > -0.15, rel < 0.55 + skill * 0.5 { escape += d.normalized + Vec2.fromAngle(q.angle + (q.rate > 0 ? 1.5 : -1.5)) * 0.8 }
        }
        for q in s.pulses where q.r > 0 && !dodged.contains(q.id) {
            let d = h.pos.distance(q.pos) - q.r
            if d > 0, d < 0.95 { dodged.insert(q.id); if rng.chance(skill) { i.roll = true; escape += (q.pos - h.pos).normalized * 3 } }
        }
        for q in s.traps where q.pos.distance(h.pos) < 1.7 { escape += (h.pos - q.pos).normalized }

        // 2. țintă
        let foes = s.enemies.filter { $0.alive && $0.state != .asleep && $0.def.behavior != .dummy }
        // pecețile și coconii apropiați se sparg întâi
        let near = foes.filter { $0.targetable }.min { a, b in func v(_ e: Enemy) -> Double { e.pos.distance(h.pos) - (e.def.aura != nil || e.def.behavior == .cocoon ? 1.6 : 0) }; return v(a) < v(b) }
        let range = (s.loadout.melee.definition().range ?? 1.7)
        if let e = near, e.pos.distance(h.pos) < (s.dungeon.clear(h.pos, e.pos, shots: true) ? 9 : 5) {
            let d = e.pos.distance(h.pos) - e.radius, clear = s.dungeon.clear(h.pos, e.pos, shots: true)
            if d < range && clear { i.attack = true }
            else if clear && h.arrows > 0 && d > 2.2 && (d < 9) { i.shoot = h.shootCD <= 0; }
            if s.mode != .tutorial || s.tutorial == .relic { for k in 0..<3 where s.canUseRelic(k) && d < 4.5 && rng.chance(dt * 2) { i.relic = k } }
            if escape.length < 0.1 {
                if d > range * 0.75 { i.move = clear && s.dungeon.bodyClear(h.pos, e.pos, radius: 0.34) ? (e.pos - h.pos).normalized : route(s, e.pos.tile) }
                if i.shoot && foes.count > 2 && d < 4 { i.move = -(e.pos - h.pos).normalized }
            }
        } else if let g = objective(s) { i.move = route(s, g) }
        fleeing = escape.length > 0.1
        if escape.length > 0.1 {
            var e = escape.normalized
            if !s.dungeon.walkable(h.pos + e * 0.8) { let l = e.perpendicular; e = s.dungeon.walkable(h.pos + l * 0.8) ? l : -l }
            i.move = e
        }
        commit -= dt
        if h.pos.distance(anchor) > 1.2 || h.swinging { anchor = h.pos; anchorT = 0 } else { anchorT += dt }
        if anchorT > 2.5, s.mode == .mission { anchorT = 0; commit = 1.5 }
        if commit > 0, s.mode == .mission, let g = objective(s) { i.move = route(s, g) }
        if s.mode == .tutorial { tutorial(s, &i) }
        if s.nearby?.kind == .exit { i.interact = true }
        return i
    }
    private func tutorial(_ s: GameSim, _ i: inout Input) {
        switch s.tutorial {
        case .move: i.move = Vec2(1, 0.02)
        case .roll: i.move = route2(s, Vec2(22, 4.5)); i.roll = s.hero.pos.x > 17 && s.hero.rollCD <= 0
        case .bow: i.move = s.hero.pos.x < 24.5 ? route2(s, Vec2(25.2, 4)) : .zero; i.shoot = s.hero.pos.x > 23.5; i.attack = false; if s.hero.pos.x > 23.5, i.move.length < 0.3 { i.move = Vec2(0.3, -0.04) }
        case .potion: i.potion = true
        case .relic: if s.hero.pos.x < 34 { i.move = route2(s, Vec2(36, 4.5)) }
        default: break
        }
    }
    private func route2(_ s: GameSim, _ p: Vec2) -> Vec2 { var b = self; return b.route(s, p.tile) }

    /// Următorul obiectiv: vetre nestinse (cu paznicii lor), cufere apropiate, boss, ieșire.
    public func objective(_ s: GameSim) -> IPoint? {
        if let x = s.props.first(where: { $0.kind == .exit }) { return x.pos.tile }
        let d = s.dungeon.flood(from: s.hero.pos)
        func dist(_ p: Vec2) -> Int { let t = p.tile; let v = d[t.y * s.dungeon.width + t.x]; return v < 0 ? .max : v }
        func reach(_ e: Enemy) -> IPoint {
            var best = e.pos.tile, bd = Double.infinity; let t = e.pos.tile
            for y in (t.y - 5)...(t.y + 5) { for x in (t.x - 5)...(t.x + 5) where x >= 0 && y >= 0 && x < s.dungeon.width && y < s.dungeon.height && d[y * s.dungeon.width + x] >= 0 { let q = IPoint(x, y).center.distance(e.pos); if q < bd { bd = q; best = IPoint(x, y) } } }
            return best
        }
        switch s.mission.kind {
        case .escorta: if let a = s.ally {
            let last = s.dungeon.objects.last { $0.kind == .hearth }
            // ucenicul nu pornește cât are dușmani lângă el
            if let e = s.enemies.filter({ $0.alive && $0.state != .asleep && $0.pos.distance(a.pos) < 6.2 }).min(by: { $0.pos.distance(s.hero.pos) < $1.pos.distance(s.hero.pos) }) { return reach(e) }
            // camera ultimei vetre se curăță înainte de întoarcerea la ucenic, altfel botul se răzgândește la fiecare pas între cei doi
            if let l = last, a.pos.distance(l.pos) < 5, let e = s.enemies.filter({ $0.room == l.room }).min(by: { $0.pos.distance(s.hero.pos) < $1.pos.distance(s.hero.pos) }) { return reach(e) }
            if a.pos.distance(s.hero.pos) > 4.5 { return a.pos.tile }
            if let l = last { return l.pos.distance(s.hero.pos) < 2 ? a.pos.tile : l.pos.tile }
        }
        case .vanatoare: if let e = s.enemies.filter({ $0.target2 }).min(by: { dist($0.pos) < dist($1.pos) }) { return reach(e) }
        case .supravietuire where s.hearthsLit > 0:
            if let e = s.enemies.filter({ $0.alive }).min(by: { $0.pos.distance(s.hero.pos) < $1.pos.distance(s.hero.pos) }) { return reach(e) }
        case .adancul where s.hearthsLit > 0 && !s.mission.isBossFloor:
            if let r = s.dungeon.rooms.lastIndex(where: { $0.onMainPath && $0.kind == "fight" }) {
                if let e = s.enemies.filter({ $0.room == r && $0.alive }).min(by: { $0.pos.distance(s.hero.pos) < $1.pos.distance(s.hero.pos) }) { return reach(e) }
                let b = s.dungeon.rooms[r]; var best: IPoint?; for y in (b.y + 2)..<(b.y + b.h - 2) { for x in (b.x + 2)..<(b.x + b.w - 2) where best == nil && s.dungeon[x, y].walkable { best = IPoint(x, y) } }; return best
            }
        default: break
        }
        let chests = s.props.filter { ($0.kind == .chest || $0.kind == .secretChest) && !$0.used && dist($0.pos) < 30 }
        if let c = chests.min(by: { dist($0.pos) < dist($1.pos) }) { return c.pos.tile }
        let hearths = s.props.filter { $0.kind == .hearth && !$0.used && dist($0.pos) < .max }
        if let h = hearths.min(by: { dist($0.pos) < dist($1.pos) }) {
            // camera trebuie curățată înainte
            // și un paznic ieșit pe hol se urmărește, altfel botul ezită la nesfârșit pe prag
            if let e = s.enemies.filter({ $0.room == h.room }).min(by: { $0.pos.distance(s.hero.pos) < $1.pos.distance(s.hero.pos) }), s.dungeon.rooms[h.room].contains(s.hero.pos) || (e.state != .asleep && (e.pos.distance(s.hero.pos) < 8 || !s.dungeon.rooms[h.room].contains(e.pos))) {
                return reach(e) // pe lichid nu se poate merge: țintește cel mai apropiat tile accesibil
            }
            return h.pos.tile
        }
        if let b = s.enemies.first(where: { $0.boss != nil }) { return b.pos.tile }
        if s.mode == .arena, let e = s.enemies.filter({ $0.alive }).min(by: { $0.pos.distance(s.hero.pos) < $1.pos.distance(s.hero.pos) }) { return reach(e) }
        return nil
    }
    mutating func route(_ s: GameSim, _ g: IPoint) -> Vec2 {
        if g != goal || flowVersion != s.dungeon.version { goal = g; flowVersion = s.dungeon.version; flow = s.dungeon.flood(from: g.center) }
        let t = s.hero.pos.tile, w = s.dungeon.width
        let c = flow[t.y * w + t.x]
        if c == 0 { return (g.center - s.hero.pos).limited(1) }
        for v in IPoint.dirs { let n = t + v; if n.x >= 0, n.y >= 0, n.x < w, n.y < s.dungeon.height, flow[n.y * w + n.x] >= 0, flow[n.y * w + n.x] < c { return (n.center - s.hero.pos).normalized } }
        return Vec2.fromAngle(s.time)
    }
}

/// Rulează o misiune întreagă cu botul.
public struct BotRun: Sendable {
    public var outcome: Outcome, time: Double, kills: Int, livesLeft: Int, xp: Int, coins: Int, items: Int, bossTime: Double
    public static func play(_ m: MissionConfig, loadout: Loadout, mode: SimMode = .mission, skill: Double = 0.75, limit: Double = 1500, dt: Double = 1.0 / 30, tuning: SimTuning = SimTuning()) -> (BotRun, GameSim) {
        let s = GameSim(mode: mode, mission: m, loadout: loadout, tuning: tuning)
        var b = Bot(seed: m.seed, skill: skill), bossT = 0.0
        while s.outcome == .running && s.time < limit { s.step(dt, b.input(s, dt)); if s.bossActive { bossT += dt }; s.events.removeAll(keepingCapacity: true) }
        return (BotRun(outcome: s.outcome, time: s.time, kills: s.kills, livesLeft: s.lives, xp: s.earned.xp, coins: s.earned.coins, items: s.earned.items.count, bossTime: bossT), s)
    }
    /// Echipament potrivit pentru puterea unei misiuni.
    public static func gear(power: Double, seed: UInt64 = 3) -> Loadout {
        var l = LootRoller(power: power, rarity: [.comun: 0.5, .rar: 0.5], seed: seed)
        return Loadout(melee: l.item(slot: .melee), ranged: l.item(slot: .ranged), armor: l.item(slot: .armor), relics: ["samanta", "corn", "inima"])
    }
}
