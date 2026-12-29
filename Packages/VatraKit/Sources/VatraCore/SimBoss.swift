import Foundation

extension GameSim {
    func bossWake(_ i: Int) {
        guard mode != .camp, hero.alive, enemies[i].room < dungeon.rooms.count, dungeon.rooms[enemies[i].room].contains(hero.pos, margin: 2) else { return }
        enemies[i].state = .spawning; enemies[i].t = 1.8; enemies[i].cooldown = 1.0; bossActive = true
        if rules.contains(.bosiTreji) { enemies[i].phase = max(1, enemies[i].phase) }
        setGate(open: false); checkpoint = hero.pos
        // punctul de revenire stă în afara porții
        if let g = gateTiles.first { let f = dungeon.flood(from: g.center, limit: 5); if let k = f.indices.first(where: { f[$0] == 4 && !dungeon.rooms[enemies[i].room].contains(IPoint($0 % dungeon.width, $0 / dungeon.width).center) }) { checkpoint = IPoint(k % dungeon.width, k / dungeon.width).center } }
        secretBossBegins(); emit(.bossIntro(id: enemies[i].def.id))
    }
    public var bossPhaseIndex: Int { enemies.first { $0.id == bossID }?.phase ?? 0 }

    func updateBoss(_ i: Int, _ dt: Double) {
        guard let b = enemies[i].boss else { return }
        // schimbarea fazei
        let f = enemies[i].hp / enemies[i].maxHP
        let ph = b.phases.lastIndex { f <= $0.below } ?? 0
        if ph > enemies[i].phase {
            enemies[i].phase = ph; enemies[i].invulnerable = data.rules.enemies.bossPhasePause; enemies[i].state = .stunned; enemies[i].t = data.rules.enemies.bossPhasePause; enemies[i].attack = -1; enemies[i].cooldown = 0.4
            telegraphs.removeAll { $0.owner == enemies[i].id }; beams.removeAll(); projectiles.removeAll { $0.hostile }
            if hero.pos.distance(enemies[i].pos) < 3.5 { hero.pos = slide(hero.pos, (hero.pos - enemies[i].pos).normalized * 1.8, 0.34, flying: false) }
            emit(.bossPhase(ph, pos: enemies[i].pos)); drop(.arrows(data.rules.world.chestArrows), enemies[i].pos); drop(.heart, enemies[i].pos)
            return
        }
        let p = b.phases[enemies[i].phase], to = hero.pos - enemies[i].pos, dist = to.length
        switch enemies[i].state {
        case .spawning, .stunned, .recover:
            enemies[i].t -= dt; enemies[i].vel = .zero; face(i, to.angle, dt * 3)
            if enemies[i].t <= 0 { enemies[i].state = .chase }
        case .chase:
            guard hero.alive else { enemies[i].vel = .zero; return }
            enemies[i].cooldown -= dt
            if dist > 2.0 { moveEnemy(i, pathDirection(enemies[i].pos, flying: false), dt, speed: enemies[i].speed * p.speed) } else { enemies[i].vel = .zero; face(i, to.angle, dt * 4) }
            if enemies[i].cooldown <= 0 { startBossAttack(i, p, dist, to) }
        case .windup:
            enemies[i].t -= dt
            if enemies[i].attack >= 0, p.attacks[enemies[i].attack].kind == .leap {
                let k = clamp(1 - enemies[i].t / max(0.01, p.attacks[enemies[i].attack].windup * enemies[i].windup), 0, 1)
                if k > 0.45 { enemies[i].pos = enemies[i].pos.lerp(enemies[i].target, min(1, dt * 9)) }
            } else { enemies[i].vel = .zero }
            // vântul trage sau împinge cât ține pregătirea
            if enemies[i].attack >= 0, p.attacks[enemies[i].attack].kind == .pull, hero.alive, !hero.rolling, dist > 0.9 { hero.pos = slide(hero.pos, -to.normalized * ((p.attacks[enemies[i].attack].projectile ?? 2.5) * (0.5 + 0.5 * tuning.enemySpeed) * dt), 0.34, flying: false) }
            if enemies[i].t <= 0 { finishBossAttack(i, p) }
        case .act:
            enemies[i].t -= dt
            if beams.contains(where: { $0.owner == enemies[i].id }) { enemies[i].vel = .zero; if let bm = beams.first(where: { $0.owner == enemies[i].id }) { enemies[i].facing = bm.angle } }
            else if enemies[i].attack >= 0, p.attacks[enemies[i].attack].kind == .spiral {
                let a = p.attacks[enemies[i].attack], n = a.count ?? 2
                enemies[i].vel = .zero; enemies[i].tick -= dt; enemies[i].facing += dt * 4
                if enemies[i].tick <= 0 {
                    enemies[i].tick = 0.2 * tuning.enemyCooldown; enemies[i].spin += 0.33
                    for k in 0..<n { fire(from: enemies[i].pos, angle: enemies[i].spin + Double(k) * 2 * .pi / Double(n), speed: a.projectile ?? 5.5, damage: enemies[i].damage * (a.damage ?? 0.7) * weakness(i), owner: enemies[i].id, element: b.element, radius: 0.24) }
                }
            }
            else if enemies[i].attack >= 0, p.attacks[enemies[i].attack].kind == .charge {
                let before = enemies[i].pos
                moveEnemy(i, enemies[i].actDir, dt, speed: data.rules.enemies.bossChargeSpeed * (0.5 + 0.5 * tuning.enemySpeed))
                if !enemies[i].actHit && enemies[i].pos.distance(hero.pos) < enemies[i].radius + 0.5 { enemies[i].actHit = true; damageHero(enemies[i].damage * (p.attacks[enemies[i].attack].damage ?? 1) * weakness(i), from: enemies[i].pos, source: enemies[i].id) }
                if enemies[i].pos.distance(before) < 0.02 { enemies[i].t = 0; emit(.shockwave(pos: enemies[i].pos, radius: 2, element: .physical)) }
            }
            if enemies[i].t <= 0 { enemies[i].state = .recover; enemies[i].t = 0.7 * tuning.enemyCooldown }
        case .asleep, .burrowed: break
        }
    }

    private func startBossAttack(_ i: Int, _ p: BossPhase, _ dist: Double, _ to: Vec2) {
        // nu repetă ultimul atac; evită atacurile scurte când eroul e departe
        var w = p.attacks.enumerated().map { k, a -> Double in
            var v = k == enemies[i].attack && p.attacks.count > 1 ? 0.0 : 1.0
            if dist > (a.size ?? 99) + 0.5 && [.slam, .cone].contains(a.kind) { v *= 0.15 }
            if a.kind == .summon && enemies.filter({ $0.alive && $0.boss == nil && $0.room == enemies[i].room }).count >= 3 { v = 0 }
            return v
        }
        if w.reduce(0, +) <= 0 { w = p.attacks.map { $0.kind == .summon ? 0 : 1 } }
        let k = rng.weighted(w), a = p.attacks[k]
        let id = enemies[i].id, pos = enemies[i].pos, ang = to.angle, wt = a.windup * enemies[i].windup, dmg = enemies[i].damage * (a.damage ?? 1) * weakness(i), size = a.size ?? 3
        enemies[i].attack = k; enemies[i].state = .windup; enemies[i].t = wt; enemies[i].facing = ang; enemies[i].actDir = to.normalized; enemies[i].actHit = false; enemies[i].target = hero.pos; enemies[i].vel = .zero
        let elem = enemies[i].boss?.element ?? .physical
        func tele(_ s: TelegraphShape, _ q: Vec2, _ an: Double = 0, _ extra: Double = 0, harmless: Bool = false, peaceful: Bool = false, hz: HazardKind? = nil) { telegraph(s, at: q, angle: an, windup: wt + extra, damage: dmg, owner: id, hazard: hz ?? (harmless ? nil : a.hazard), element: elem, big: true, harmless: harmless, peaceful: peaceful) }
        switch a.kind {
        case .slam: tele(.circle(size), pos)
        case .cone: tele(.cone(radius: size, angle: (a.angle ?? 70) * .pi / 180), pos, ang)
        case .line: tele(.rect(length: size, width: a.width ?? 1.6), pos, ang)
        case .cross: for q in 0..<4 { tele(.rect(length: size, width: a.width ?? 1.6), pos, ang + Double(q) * .pi / 2) }
        case .charge: tele(.rect(length: size, width: a.width ?? 2), pos, ang, harmless: true)
        case .leap: tele(.circle(size), hero.pos)
        case .blink: emit(.blink(pos: pos)); let q = slide(hero.pos, -to.normalized * 0.6, enemies[i].radius, flying: false); enemies[i].pos = q; emit(.blink(pos: q)); tele(.circle(size), q)
        case .rain, .pools:
            for n in 0..<(a.count ?? 6) {
                var q = n == 0 ? hero.pos + hero.vel * 0.3 : hero.pos + Vec2.fromAngle(rng.range(0, 6.283)) * rng.range(1.5, 6)
                if !dungeon.walkable(q) { q = hero.pos + Vec2.fromAngle(rng.range(0, 6.283)) * 1.2 }
                tele(.circle(size), q, 0, a.kind == .rain ? Double(n) * 0.09 : 0)
            }
        case .volley: tele(.cone(radius: 5.5, angle: (a.angle ?? 60) * .pi / 180), pos, ang, harmless: true)
        case .ring: tele(.circle(2.0), pos, harmless: true)
        case .beam: tele(.rect(length: size, width: a.width ?? 1), pos, ang - (a.angle ?? 120) * .pi / 360, harmless: true)
        case .summon: tele(.circle(1.6), pos, harmless: true, peaceful: true)
        case .spiral, .hands: tele(.circle(2.2), pos, harmless: true)
        case .pulse: tele(.circle(1.6), pos, harmless: true)
        case .pull: tele(.circle(size), pos)
        case .walls:
            // fâșii paralele cu goluri între ele, apoi golurile
            let w = a.width ?? 1.4, n = a.count ?? 5, u = Vec2.fromAngle((ang / (.pi / 2)).rounded() * .pi / 2), s = u.perpendicular, len = 13.0
            for k in 0..<n { let o = (Double(k) - Double(n - 1) / 2) * w * 2; tele(.rect(length: len, width: w), hero.pos + s * o - u * (len / 2), u.angle) }
            if enemies[i].phase > 0 { for k in 0..<(n - 1) { let o = (Double(k) - Double(n - 2) / 2) * w * 2; tele(.rect(length: len, width: w), hero.pos + s * o - u * (len / 2), u.angle, wt * 0.75 + 0.35) } }
        }
    }
    private func finishBossAttack(_ i: Int, _ p: BossPhase) {
        let a = p.attacks[enemies[i].attack], ang = enemies[i].actDir.angle, dmg = enemies[i].damage * (a.damage ?? 1) * weakness(i), id = enemies[i].id, pos = enemies[i].pos
        enemies[i].cooldown = p.cooldown * tuning.enemyCooldown * rng.range(0.85, 1.2)
        enemies[i].state = .recover; enemies[i].t = 0.65 * tuning.enemyCooldown
        let elem = enemies[i].boss?.element ?? .physical
        switch a.kind {
        case .volley:
            let n = a.count ?? 5, sp = (a.angle ?? 60) * .pi / 180
            for k in 0..<n { fire(from: pos, angle: ang + sp * (Double(k) / Double(max(1, n - 1)) - 0.5), speed: a.projectile ?? 7, damage: dmg, owner: id, element: elem, radius: 0.27) }
            emit(.shoot(pos: pos, angle: ang, hostile: true))
        case .ring:
            let n = a.count ?? 14, o = rng.range(0, 1)
            for k in 0..<n { fire(from: pos, angle: (Double(k) + o) / Double(n) * 2 * .pi, speed: a.projectile ?? 5.5, damage: dmg, owner: id, element: elem, radius: 0.27) }
            emit(.shockwave(pos: pos, radius: 2, element: elem))
        case .charge: enemies[i].state = .act; enemies[i].t = (a.size ?? 8) / (data.rules.enemies.bossChargeSpeed * (0.5 + 0.5 * tuning.enemySpeed))
        case .beam:
            let sweep = (a.angle ?? 120) * .pi / 180, dur = 2.4 * tuning.windup
            beams.append(SweepBeam(owner: id, angle: ang - sweep / 2, rate: sweep / dur, length: a.size ?? 9, width: a.width ?? 1, t: dur, damage: dmg, pos: pos))
            enemies[i].state = .act; enemies[i].t = dur
        case .hands:
            let n = a.count ?? 2, sweep = (a.angle ?? 180) * .pi / 180, dur = 3.0 * tuning.windup, dir = rng.chance(0.5) ? 1.0 : -1.0
            for k in 0..<n { beams.append(SweepBeam(owner: id, angle: ang + .pi / Double(n) + Double(k) * 2 * .pi / Double(n), rate: dir * sweep / dur, length: a.size ?? 9, width: a.width ?? 0.9, t: dur, damage: dmg, pos: pos)) }
            enemies[i].state = .act; enemies[i].t = dur
        case .spiral: enemies[i].state = .act; enemies[i].t = a.size ?? 2.5; enemies[i].tick = 0; enemies[i].spin = ang
        case .pulse: for k in 0..<(a.count ?? 1) { startPulse(pos, windup: Double(k) * 0.9 * tuning.windup, speed: a.projectile ?? 5.5, damage: dmg, owner: id, room: nil) }
        case .summon:
            for k in 0..<(a.count ?? 2) { if mode == .arena && enemies.filter(\.alive).count >= data.watch.maxEnemies { break }; let q = slide(pos, Vec2.fromAngle(Double(k) * 2.2 + rng.range(0, 1)) * 2.4, 0.4, flying: false); spawn(a.summon ?? "muced", at: q, room: enemies[i].room, elite: nil, asleep: false, summonedBy: id) }
        default: break
        }
    }

    func bossDied(_ b: BossDef, _ p: Vec2) {
        bossActive = false; clearHostiles = true // golirea se face la sfârșitul pasului, nu în mijlocul buclelor
        for k in enemies.indices where enemies[k].alive && enemies[k].boss == nil && (enemies[k].summonedBy != nil || enemies[k].room == dungeon.rooms.firstIndex { $0.kind == "boss" }) { enemies[k].hp = 0; enemies[k].dead = true; emit(.enemyDied(pos: enemies[k].pos, def: enemies[k].def.id, scale: enemies[k].scale, elite: false, boss: false, angle: 0)) }
        setGate(open: true)
        // prada bossului: un obiect rar garantat, plus unul din tabelul obișnuit
        drop(.item(loot.item(minRarity: .rar, bonusPower: 1)), p); drop(.item(loot.item(minRarity: rng.chance(data.rules.world.bossSecondRareChance) ? .rar : .comun)), p)
        if rng.chance(data.rules.world.bossRelicChance) { dropRelic(p) }
        dropCoins(p, data.rules.world.bossCoins * diff.coins)
        emit(.bossDefeated(id: b.id))
        goalCount += 1
        if mission.kind == .bosi, !bossQueue.isEmpty {
            // urmează altul: o pauză scurtă, cu puțină vindecare
            restT = 5; emit(.goal(goalCount, goalTotal)); emit(.nextBoss(restT)); hero.hp = min(stats.maxHP, hero.hp + stats.maxHP * data.rules.modes.restHeal); drop(.heart, p); return
        }
        if mode == .arena { return }
        props.append(Prop(id: newID(), kind: .exit, pos: dungeon.objects.first { $0.kind == .boss }?.pos ?? p, room: 0))
    }
}
