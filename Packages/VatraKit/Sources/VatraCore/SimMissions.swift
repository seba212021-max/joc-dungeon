import Foundation

/// Tipurile de misiuni: ce trebuie făcut, ce apare pe parcurs și cum se termină.
extension GameSim {
    var missionDef: MissionDef { data.mission(mission.kind) }
    /// Rândul de sub hartă; aplicațiile îl arată cum e.
    public var objective: Objective? {
        guard mode == .mission else { return nil }
        let hearths = props.filter { $0.kind == .hearth }.count
        if props.contains(where: { $0.kind == .exit }) { return Objective(text: mission.kind == .adancul ? "Go deeper" : "Leave through the portal", count: 1, total: 1, time: nil) }
        switch mission.kind {
        case .drum: return hearthsLit < hearths ? Objective(text: "Light the hearths", count: hearthsLit, total: hearths, time: nil) : Objective(text: "Defeat the boss", count: 0, total: 1, time: nil)
        case .supravietuire: return hearthsLit == 0 ? Objective(text: "Light the hearth in the middle", count: 0, total: 1, time: nil) : Objective(text: "Hold out", count: 0, total: 0, time: max(0, goalTime))
        case .escorta: return Objective(text: ally?.threatened == true ? "Defend the apprentice" : "Escort the apprentice", count: Int(100 * max(0, ally?.hp ?? 0) / max(1, ally?.maxHP ?? 1)), total: 100, time: nil)
        case .vanatoare: return Objective(text: "Marked elites", count: goalCount, total: goalTotal, time: nil)
        case .labirint: return Objective(text: "Find the hearths", count: hearthsLit, total: hearths, time: nil)
        case .bosi: return hearthsLit < hearths ? Objective(text: "Light the hearth", count: 0, total: 1, time: nil) : Objective(text: "Bosses defeated", count: goalCount, total: goalTotal, time: nil)
        case .adancul: return Objective(text: hearthsLit < hearths ? "Light the hearth" : mission.isBossFloor ? "Defeat the boss" : "Clear the last hall", count: 0, total: 1, time: nil)
        }
    }
    func setupMission() {
        guard mode == .mission else { return }
        switch mission.kind {
        case .vanatoare: goalTotal = enemies.filter(\.target2).count
        case .bosi:
            goalTotal = missionDef.count ?? 3
            // ultimul e al zonei, ceilalți sunt trași la sorți dintre cei cunoscuți
            let own = data.zone(mission.zone).boss, k = max(goalTotal, data.zoneIndex(mission.zone) + 1)
            bossQueue = Array(rng.shuffled(data.zones.prefix(k).map(\.boss).filter { $0 != own }).prefix(goalTotal - 1)) + [own]
            if let b = enemies.firstIndex(where: { $0.boss != nil }) { let e = enemies[b]; enemies.remove(at: b); spawnBoss(at: e.pos, room: e.room, id: bossQueue.removeFirst()) }
        case .escorta:
            let hp = data.rules.modes.allyHP * dangerScale
            ally = Ally(pos: slide(dungeon.start, Vec2(-0.8, 0.4), 0.34, flying: false), hp: hp, maxHP: hp)
            if let h = dungeon.objects.last(where: { $0.kind == .hearth }) { allyFlow = dungeon.flood(from: h.pos); allyGoal = h.pos }
        case .drum, .supravietuire, .labirint, .adancul: break
        }
        goalClock = missionDef.every ?? 0
    }
    func updateMission(_ dt: Double) {
        guard mode == .mission, outcome == .running, hero.alive, !props.contains(where: { $0.kind == .exit }) else { return }
        let d = missionDef, awake = enemies.filter { $0.alive && $0.state != .asleep }.count
        switch mission.kind {
        case .drum: break
        case .supravietuire:
            guard hearthsLit > 0 else { return }
            if goalTime == 0 { goalTime = d.time ?? 150; goalClock = 1.5; goalTotal = Int(d.time ?? 150) }
            goalTime -= dt; goalClock -= dt
            if goalTime <= 0 {
                for e in enemies.indices where enemies[e].alive { enemies[e].ward = 0; kill(e, .zero) }
                clearHostiles = true; emit(.shockwave(pos: hero.pos, radius: 6, element: .light)); finale(props.first { $0.kind == .hearth }.map { $0.pos + Vec2(0, 2.4) } ?? hero.pos)
            } else if goalClock <= 0 || awake == 0, awake < data.rules.modes.siegeMax {
                goalClock = d.every ?? 9; wave += 1; emit(.wave(wave))
                let n = min(data.rules.modes.siegeMax - awake, (d.group ?? 3) + wave / 4)
                for k in 0..<n { ambush(elite: k == 0 && wave % 4 == 0, around: hero.pos, 5.5) }
            }
        case .escorta: updateAlly(dt, awake)
        case .vanatoare: if goalCount >= goalTotal { finale(hero.pos) }
        case .labirint:
            goalClock -= dt
            if goalClock <= 0, awake < 6 {
                goalClock = d.every ?? 40
                if let e = ambush(elite: true, around: hero.pos, 9) { enemies[e].hp *= data.rules.modes.stalkerHP; enemies[e].maxHP = enemies[e].hp }
            }
            if hearthsLit >= props.filter({ $0.kind == .hearth }).count { finale(hero.pos) }
        case .bosi:
            guard restT > 0 else { return }
            restT -= dt
            if restT <= 0, !bossQueue.isEmpty, let r = dungeon.rooms.firstIndex(where: { $0.kind == "boss" }) { spawnBoss(at: dungeon.objects.first { $0.kind == .boss }?.pos ?? hero.pos, room: r, id: bossQueue.removeFirst()) }
        case .adancul:
            guard !mission.isBossFloor, hearthsLit > 0, let r = dungeon.rooms.lastIndex(where: { $0.onMainPath && $0.kind == "fight" }) else { return }
            if dungeon.rooms[r].contains(hero.pos, margin: 1), !enemies.contains(where: { $0.room == r && $0.alive }) { finale(hero.pos) }
        }
    }
    /// Sfârșit bun: prada și portalul de ieșire.
    func finale(_ p: Vec2) {
        let at = safeSpot(near: p, 1.8), d = missionDef
        for k in 0..<d.rewards { drop(.item(loot.item(minRarity: mission.kind != .adancul && k == 0 ? .rar : .comun, bonusPower: mission.kind == .adancul ? 0 : 1)), at) }
        if mission.kind != .adancul, rng.chance(data.rules.world.bossRelicChance) { dropRelic(at) }
        dropCoins(at, data.rules.world.bossCoins * diff.coins * mission.bonus(data).coins)
        drop(.heart, at)
        setGate(open: true)
        props.append(Prop(id: newID(), kind: .exit, pos: at, room: 0)); emit(.gateOpened(pos: at))
    }
    /// Cel mai apropiat loc liber la o distanță mică.
    func safeSpot(near p: Vec2, _ r: Double) -> Vec2 {
        for q in [r, r * 0.6, r * 1.5] { for k in 0..<8 { let c = p + Vec2.fromAngle(Double(k) * .pi / 4 + 0.6) * q; if open(c, false), dungeon.clear(p, c, shots: false), !props.contains(where: { $0.pos.distance(c) < 1 }) { return c.tile.center } } }
        return p
    }
    /// Un dușman trimis pe urmele eroului, dintr-un loc aflat la câțiva pași.
    @discardableResult
    func ambush(elite: Bool, around c: Vec2, _ want: Double) -> Int? {
        let f = dungeon.flood(from: c, limit: Int(want * 2.4)), room = dungeon.rooms.firstIndex { $0.contains(c) }
        var best: Vec2?, score = -Double.infinity
        for _ in 0..<60 {
            let p = c + Vec2.fromAngle(rng.range(0, 6.283)) * rng.range(want * 0.7, want * 1.5), t = p.tile
            guard t.x >= 0, t.y >= 0, t.x < dungeon.width, t.y < dungeon.height, dungeon.walkable(p), f[t.y * dungeon.width + t.x] > 3 else { continue }
            let s = -abs(p.distance(c) - want) - (room.map { dungeon.rooms[$0].contains(p) ? 0 : 3 } ?? 0) + rng.unit()
            if s > score { score = s; best = p.tile.center }
        }
        guard let p = best else { return nil }
        var id = rng.pick(weighted: mission.enemies(data))
        if data.enemy(id)?.behavior.still == true { id = data.zone(mission.zone).enemies.keys.sorted().first { data.enemy($0)?.behavior.still != true } ?? "muced" }
        let e = spawn(id, at: p, room: room ?? 0, elite: elite ? rng.pick(data.elites) : nil, asleep: false)
        return e >= 0 ? e : nil
    }

    // MARK: Escorta
    private func updateAlly(_ dt: Double, _ awake: Int) {
        guard var a = ally, a.alive else { return }
        let R = data.rules.modes
        a.flash = max(0, a.flash - dt * 4)
        let threat = enemies.contains { $0.alive && $0.state != .asleep && $0.pos.distance(a.pos) < 6 }
        a.threatened = threat; a.waiting = threat || a.pos.distance(hero.pos) > R.allyNear
        if !threat { a.hp = min(a.maxHP, a.hp + a.maxHP * R.allyHeal * dt) }
        let t = a.pos.tile, c = allyFlow.isEmpty ? 0 : allyFlow[t.y * dungeon.width + t.x]
        a.vel = .zero
        if !a.waiting, c > 1 {
            for v in IPoint.dirs { let n = t + v; if n.x >= 0, n.y >= 0, n.x < dungeon.width, n.y < dungeon.height { let f = allyFlow[n.y * dungeon.width + n.x]; if f >= 0, f < c { a.vel = (n.center - a.pos).normalized * R.allySpeed; break } } }
            a.pos = slide(a.pos, a.vel * dt, 0.3, flying: false); if a.vel.length > 0.1 { a.facing += angleDelta(a.facing, a.vel.angle) * min(1, dt * 8) }
            goalClock -= dt
            if goalClock <= 0, awake < 5 { goalClock = missionDef.every ?? 16; for _ in 0..<(missionDef.group ?? 2) { if let e = ambush(elite: false, around: a.pos, 5) { enemies[e].hunts = true } } }
        } else { a.facing += angleDelta(a.facing, (hero.pos - a.pos).angle) * min(1, dt * 4) }
        ally = a
        // la ultima vatră jarul e predat
        if c <= 2, let k = props.lastIndex(where: { $0.kind == .hearth && $0.pos.distance(allyGoal) < 0.5 }), !enemies.contains(where: { $0.alive && $0.room == props[k].room }) {
            if !props[k].used { props[k].used = true; props[k].t = 0; hearthsLit += 1; emit(.hearthLit(pos: props[k].pos, count: hearthsLit)) }
            finale(a.pos)
        }
    }
    func hurtAlly(_ v: Double) {
        guard mission.kind == .escorta, let a = ally, a.alive, outcome == .running, !props.contains(where: { $0.kind == .exit }) else { return }
        ally!.hp -= v * tuning.enemyDamage; ally!.flash = 1; emit(.allyHit(pos: a.pos, amount: v))
        if ally!.hp <= 0 { emit(.allyDied(pos: a.pos)); collectRemaining(); outcome = .defeat; emit(.missionFailed) }
    }
    /// Pe cine urmărește un dușman.
    func prey(_ i: Int) -> (pos: Vec2, vel: Vec2, ally: Bool) {
        if enemies[i].hunts, let a = ally, a.alive { return (a.pos, a.vel, true) }
        return (hero.pos, hero.vel, false)
    }

    // MARK: Adâncul
    /// Etajul următor, cu eroul așa cum este acum.
    public func descend() -> GameSim {
        let m = MissionConfig.depth(mission.floor + 1, seed: mission.seed, rebirth: mission.rebirth, data), s = GameSim(mode: mode, mission: m, loadout: loadout, tuning: tuning, data: data)
        s.carry(from: self); return s
    }
    /// Eroul vine din lupta dinainte: viața, relicvele și prada rămân.
    func carry(from o: GameSim) {
        hero.hp = max(o.hero.hp, 1); hero.essence = o.hero.essence; hero.arrows = max(o.hero.arrows, 0); hero.potionCD = o.hero.potionCD; hero.relicCD = o.hero.relicCD; hero.light = 1
        lives = o.lives; ownedRelics = o.ownedRelics; knownCombos = o.knownCombos; knownSecrets = o.knownSecrets; track.dryFloors = o.track.dryFloors; earned = o.earned; kills = o.kills; earlier = o.earlier + o.time
    }
}
