import Foundation

extension GameSim {
    @discardableResult
    func spawn(_ id: String, at p: Vec2, room: Int, elite: EliteDef?, asleep: Bool, mini: Bool = false, summonedBy: Int? = nil) -> Int {
        guard let d = data.enemy(id) else { return -1 }
        let th = Double(mission.threat - 1), dummy = d.behavior == .dummy, R = data.rules.enemies
        let extra = mission.bonus(data)
        let hpK = dummy ? 1 : growth * diff.enemyHP * (1 + data.threat.hpPerThreat * th) * tuning.enemyHP * lifeHP * extra.hp
        let dmgK = growth * diff.enemyDamage * (1 + data.threat.damagePerThreat * th) * lifeDamage * extra.damage, swift = rules.contains(.graba)
        let hp = d.hp * hpK * (elite?.hp ?? 1) * (mini ? R.miniHP : 1)
        var e = Enemy(id: newID(), def: d, boss: nil, elite: elite, pos: p, hp: hp, maxHP: hp, room: room,
                      damage: d.damage * dmgK * (elite?.damage ?? 1) * (mini ? R.miniDamage : 1), speed: d.speed * (elite?.speed ?? 1) * tuning.enemySpeed * (mini ? R.miniSpeed : 1) * (swift ? data.rules.modes.hasteSpeed : 1),
                      windup: d.windup * (elite?.windup ?? 1) * tuning.windup * (swift ? data.rules.modes.hasteWindup : 1))
        e.scale = (elite != nil ? R.eliteScale : 1) * (mini ? R.miniScale : 1); e.mini = mini
        e.state = asleep ? .asleep : .spawning; e.t = 0.55; e.facing = rng.range(0, 6.28)
        if dummy { e.state = .chase; e.facing = .pi / 4 }
        e.orbit = rng.chance(0.5) ? 1 : -1; e.summonedBy = summonedBy
        if elite != nil, rules.contains(.firiDuble) { e.elite2 = rng.pick(data.elites.filter { $0.id != elite!.id && ($0.trail != nil || $0.leech != nil || $0.storm != nil || $0.blast != nil) }) }
        if !dummy, !mini, summonedBy == nil, rules.contains(.scuturi), rng.chance(data.rules.modes.wardChance) { e.ward = hp * data.rules.modes.wardShare }
        if mission.kind == .escorta, mode == .mission, !d.behavior.still, rng.chance(data.rules.modes.huntShare) { e.hunts = true }
        enemies.append(e)
        if !asleep && !dummy { emit(.summon(pos: p)) }
        return enemies.count - 1
    }
    /// Dușmanii se întăresc puțin cu fiecare renaștere, ca bonusurile permanente să nu golească lupta.
    var lifeHP: Double { 1 + data.rebirth.hpPerRebirth * Double(mission.rebirth) }
    var lifeDamage: Double { 1 + data.rebirth.damagePerRebirth * Double(mission.rebirth) }
    func spawnBoss(at p: Vec2, room: Int, id: String? = nil) {
        guard let b = data.boss(id ?? data.zone(mission.zone).boss) else { return }
        let th = Double(mission.threat - 1)
        let hp = b.hp * growth * diff.enemyHP * (1 + data.threat.hpPerThreat * th) * tuning.enemyHP * lifeHP * mission.bonus(data).hp * (mission.kind == .bosi ? data.rules.modes.rushHP : 1)
        let base = EnemyDef(id: b.id, name: b.name, behavior: .boss, hp: b.hp, damage: b.damage, speed: b.speed, radius: b.radius, range: 3, windup: 1, recover: 0.8, cooldown: 1, xp: b.xp, coins: b.coins, essence: data.rules.enemies.bossEssence, knock: 0, area: nil, projectile: nil, count: nil, summon: nil, hazard: nil)
        var e = Enemy(id: newID(), def: base, boss: b, elite: nil, pos: p, hp: hp, maxHP: hp, room: room, damage: b.damage * growth * diff.enemyDamage * (1 + data.threat.damagePerThreat * th) * lifeDamage * mission.bonus(data).damage, speed: b.speed * tuning.enemySpeed, windup: tuning.windup)
        e.facing = .pi / 4
        bossID = e.id; enemies.append(e)
    }

    func updateEnemies(_ dt: Double) {
        if dummyTime > 0 { dummyTime += dt }
        for i in enemies.indices where enemies[i].alive {
            // efecte în timp
            enemies[i].flash = max(0, enemies[i].flash - dt * 6); enemies[i].lastHit += dt; enemies[i].invulnerable = max(0, enemies[i].invulnerable - dt)
            enemies[i].frostT = max(0, enemies[i].frostT - dt); enemies[i].weakT = max(0, enemies[i].weakT - dt)
            if enemies[i].burnT > 0 || enemies[i].poisonT > 0 {
                enemies[i].burnT -= dt; enemies[i].poisonT -= dt; enemies[i].dotTick -= dt
                if enemies[i].dotTick <= 0 {
                    enemies[i].dotTick = 0.5
                    if enemies[i].burnT > 0 { hurt(i, enemies[i].burnDPS * 0.5, .dot, element: .fire) }
                    if enemies[i].poisonT > 0 && enemies[i].alive { hurt(i, enemies[i].poisonDPS * 0.5, .dot, element: .poison) }
                    if !enemies[i].alive { continue }
                }
                if enemies[i].burnT <= 0 { enemies[i].burnDPS = 0 }; if enemies[i].poisonT <= 0 { enemies[i].poisonDPS = 0 }
            }
            if enemies[i].def.behavior == .dummy {
                if enemies[i].lastHit > 3 { enemies[i].hp = enemies[i].maxHP; dummyDamage = 0; dummyTime = 0 }
                continue
            }
            let q = prey(i), dist = enemies[i].pos.distance(q.pos)
            if enemies[i].state == .asleep {
                if enemies[i].boss != nil { bossWake(i) }
                else if mode != .tutorial, min(dist, enemies[i].pos.distance(hero.pos)) < 8.5, hero.alive, dungeon.clear(enemies[i].pos, hero.pos, shots: true) || (q.ally && dungeon.clear(enemies[i].pos, q.pos, shots: true)) { wake(i) }
                continue
            }
            if dist > 30 && enemies[i].boss == nil { continue }
            // împingere
            if enemies[i].knock.length > 0.05 {
                enemies[i].pos = slide(enemies[i].pos, enemies[i].knock * dt, enemies[i].radius, flying: enemies[i].flying)
                enemies[i].knock = enemies[i].knock * max(0, 1 - (dungeon.cover(enemies[i].pos) == 1 ? data.rules.modes.iceKnock : 7) * dt)
            }
            if enemies[i].freezeT > 0 { enemies[i].freezeT -= dt; enemies[i].vel = .zero; continue }
            eliteEffects(i, dt)
            if enemies[i].boss != nil { updateBoss(i, dt) } else { think(i, dt, dist) }
        }
        separate()
    }

    private func eliteEffects(_ i: Int, _ dt: Double) {
        guard enemies[i].elite != nil, enemies[i].state != .burrowed else { return }
        for e in enemies[i].natures {
        if let k = e.trail { enemies[i].trailT -= dt; if enemies[i].trailT <= 0 && enemies[i].vel.length > 0.5 { enemies[i].trailT = 0.45; addZone(enemies[i].pos, radius: 0.55, life: 2, dps: enemies[i].damage * 0.35, hostile: true, kind: k) } }
        if let r = e.storm { enemies[i].stormT -= dt; if enemies[i].stormT <= 0 { enemies[i].stormT = 4.5; telegraph(.circle(r * 0.5), at: hero.pos, windup: 1.0 * tuning.windup, damage: enemies[i].damage * 0.8, owner: enemies[i].id, element: .lightning) } }
        }
    }

    private func separate() {
        for i in enemies.indices where enemies[i].alive && enemies[i].state != .burrowed && enemies[i].state != .asleep && enemies[i].def.behavior != .dummy {
            for j in enemies.indices where j != i && enemies[j].alive && enemies[j].state != .burrowed && !enemies[i].def.behavior.still {
                let d = enemies[i].pos - enemies[j].pos, r = enemies[i].radius + enemies[j].radius
                // asimetric: cel mai nou cedează, ca grupurile să nu se blocheze în uși
                if d.lengthSquared < r * r && d.lengthSquared > 1e-6 && enemies[i].boss == nil && (enemies[i].id > enemies[j].id || enemies[j].boss != nil || enemies[j].state == .windup) {
                    enemies[i].pos = slide(enemies[i].pos, d.normalized * min(0.05, (r - d.length) * 0.25), enemies[i].radius, flying: enemies[i].flying)
                }
            }
            // nu se suprapune cu eroul
            let d = enemies[i].pos - hero.pos, r = enemies[i].radius + 0.3
            if d.length < r && d.length > 1e-3 && !hero.rolling && enemies[i].boss == nil && enemies[i].state != .act && !enemies[i].def.behavior.still { enemies[i].pos = slide(enemies[i].pos, d.normalized * min(0.06, r - d.length), enemies[i].radius, flying: enemies[i].flying) }
        }
    }

    func moveEnemy(_ i: Int, _ dir: Vec2, _ dt: Double, speed: Double? = nil) {
        var slow = enemies[i].frostT > 0 ? 0.5 : 1.0
        // gazdele mareei sunt mai iuți în apă; mierea îi ține și pe ei
        if !enemies[i].flying { switch dungeon.cover(enemies[i].pos) { case 2 where enemies[i].boss == nil: slow *= data.rules.modes.honeyFoe; case 3 where wet(enemies[i].pos): slow *= data.rules.modes.wetBoost; default: break } }
        let v = dir * ((speed ?? enemies[i].speed) * slow)
        enemies[i].vel = v
        enemies[i].pos = slide(enemies[i].pos, v * dt, enemies[i].radius, flying: enemies[i].flying)
        if dir.length > 0.1 { face(i, dir.angle, dt * 9) }
    }
    func face(_ i: Int, _ a: Double, _ k: Double) { enemies[i].facing += angleDelta(enemies[i].facing, a) * min(1, k) }
    private func windup(_ i: Int, _ shape: TelegraphShape, at p: Vec2, angle: Double, hazard: HazardKind? = nil, element: Element = .physical, harmless: Bool = false, peaceful: Bool = false) {
        enemies[i].state = .windup; enemies[i].t = enemies[i].windup; enemies[i].vel = .zero; enemies[i].facing = angle; enemies[i].actDir = Vec2.fromAngle(angle); enemies[i].target = p; enemies[i].actHit = false
        telegraph(shape, at: p, angle: angle, windup: enemies[i].windup, damage: enemies[i].damage, owner: enemies[i].id, hazard: hazard, element: element, harmless: harmless, peaceful: peaceful)
    }
    private func recover(_ i: Int, _ t: Double? = nil) {
        enemies[i].state = .recover; enemies[i].t = (t ?? enemies[i].def.recover) * tuning.enemyCooldown; enemies[i].cooldown = enemies[i].def.cooldown * tuning.enemyCooldown * rng.range(0.85, 1.25)
    }

    private func think(_ i: Int, _ dt: Double, _ dist: Double) {
        let d = enemies[i].def, prey = self.prey(i), to = prey.pos - enemies[i].pos, ang = to.angle
        enemies[i].cooldown -= dt
        let los = dungeon.clear(enemies[i].pos, prey.pos, shots: true)
        if enemies[i].cooldown <= 0, !mayStrike(i) { enemies[i].cooldown = 0.12 } // își așteaptă rândul
        switch enemies[i].state {
        case .spawning, .stunned, .recover:
            enemies[i].t -= dt; enemies[i].vel = .zero
            if enemies[i].t <= 0 { enemies[i].state = d.behavior == .burrower && enemies[i].state == .recover ? .burrowed : .chase; if enemies[i].state == .burrowed { emit(.burrow(pos: enemies[i].pos)); enemies[i].t = 1.2 } }
        case .burrowed:
            enemies[i].t -= dt
            let dir = pathDirection(enemies[i].pos, flying: false, to: prey)
            enemies[i].pos = slide(enemies[i].pos, dir * (enemies[i].speed * dt), 0.4, flying: false); enemies[i].vel = dir * enemies[i].speed
            if enemies[i].t <= 0 && dist < 1.1 || enemies[i].t < -6, mayStrike(i) {
                enemies[i].state = .windup; enemies[i].t = enemies[i].windup; enemies[i].vel = .zero; enemies[i].target = enemies[i].pos
                telegraph(.circle(d.area ?? 1.4), at: enemies[i].pos, windup: enemies[i].windup, damage: enemies[i].damage, owner: enemies[i].id)
            }
        case .windup:
            enemies[i].t -= dt; enemies[i].vel = .zero
            if d.behavior == .leaper, enemies[i].t < enemies[i].windup * 0.5 { enemies[i].pos = slide(enemies[i].pos, (enemies[i].target - enemies[i].pos) * min(1, dt * 9), 0.3, flying: true) }
            if enemies[i].t <= 0 { act(i) }
        case .act where d.behavior == .spinner:
            // se învârte spre erou, apoi amețește
            let R = data.rules.modes
            enemies[i].t -= dt; enemies[i].tick -= dt
            let want = to.normalized; enemies[i].actDir = enemies[i].actDir.lerp(want, min(1, dt * 2.2)).normalized
            moveEnemy(i, enemies[i].actDir, dt, speed: R.spinSpeed * (0.5 + 0.5 * tuning.enemySpeed)); enemies[i].facing += dt * 16
            if enemies[i].tick <= 0, enemies[i].pos.distance(prey.pos) < enemies[i].radius + 0.75 { enemies[i].tick = 0.6; if prey.ally { hurtAlly(enemies[i].damage) } else { damageHero(enemies[i].damage * weakness(i), from: enemies[i].pos, source: enemies[i].id) } }
            if enemies[i].t <= 0 { enemies[i].state = .stunned; enemies[i].t = R.spinDizzy; enemies[i].cooldown = d.cooldown }
        case .act:
            enemies[i].t -= dt
            let before = enemies[i].pos
            let sp = d.behavior == .charger ? data.rules.enemies.chargeSpeed : data.rules.enemies.lungeSpeed
            moveEnemy(i, enemies[i].actDir, dt, speed: sp * (0.5 + 0.5 * tuning.enemySpeed))
            if !enemies[i].actHit, let a = ally, a.alive, enemies[i].pos.distance(a.pos) < enemies[i].radius + 0.5 { enemies[i].actHit = true; hurtAlly(enemies[i].damage) }
            if !enemies[i].actHit && enemies[i].pos.distance(hero.pos) < enemies[i].radius + 0.55 { enemies[i].actHit = true; damageHero(enemies[i].damage * weakness(i), from: enemies[i].pos, source: enemies[i].id) }
            let blocked = enemies[i].pos.distance(before) < sp * dt * 0.15
            if enemies[i].t <= 0 || blocked { if blocked && d.behavior == .charger { enemies[i].state = .stunned; enemies[i].t = data.rules.enemies.chargeStun; enemies[i].cooldown = d.cooldown; emit(.shockwave(pos: enemies[i].pos, radius: 1, element: .physical)) } else { recover(i) } }
        case .chase:
            guard hero.alive else { enemies[i].vel = .zero; return }
            chase(i, d, dt, dist, to, ang, los)
        case .asleep: break
        }
    }
    /// Pe ceas, cel mult câțiva dușmani pregătesc un atac în același timp.
    private func mayStrike(_ i: Int) -> Bool {
        guard tuning.maxWindups > 0 else { return true }
        var n = 0; for k in enemies.indices where k != i && enemies[k].alive && (enemies[k].state == .windup && !enemies[k].def.behavior.still || enemies[k].boss != nil) { n += 1 } // bossul nu așteaptă, deci are mereu un loc
        return n < tuning.maxWindups
    }
    func weakness(_ i: Int) -> Double { enemies[i].weakT > 0 ? 1 - enemies[i].weak : 1 }

    private func chase(_ i: Int, _ d: EnemyDef, _ dt: Double, _ dist: Double, _ to: Vec2, _ ang: Double, _ los: Bool) {
        let prey = self.prey(i)
        let path = pathDirection(enemies[i].pos, flying: enemies[i].flying, to: prey), ready = enemies[i].cooldown <= 0
        let reach = d.range + (enemies[i].scale - 1) * 0.6
        switch d.behavior {
        case .chaser, .splitter, .shielded:
            if dist < reach && ready && los { windup(i, .cone(radius: reach + 0.45, angle: 1.5), at: enemies[i].pos, angle: ang) }
            else if dist > reach * 0.75 { moveEnemy(i, path, dt) } else { enemies[i].vel = .zero; face(i, ang, dt * 8) }
        case .bomber:
            if dist < d.range && los && mayStrike(i) { windup(i, .circle(d.area ?? 2), at: enemies[i].pos, angle: ang, element: .poison, harmless: true) } else { moveEnemy(i, path, dt) }
        case .brute:
            if dist < reach && ready && los { windup(i, .circle(d.area ?? 2), at: enemies[i].pos + to.normalized * min(dist, 1.1), angle: ang) } else if dist > 1.2 { moveEnemy(i, path, dt) } else { enemies[i].vel = .zero }
        case .archer, .shaman, .caster, .summoner, .mortar, .hooker, .trapper:
            if ready && los && dist < d.range { ranged(i, d, ang) ; return }
            let keep = d.range * 0.62
            if !los || dist > keep + 1 { moveEnemy(i, path, dt) }
            else if dist < keep - 1.6 { moveEnemy(i, -to.normalized, dt, speed: enemies[i].speed * 0.8); enemies[i].facing = ang }
            else { moveEnemy(i, to.normalized.perpendicular * enemies[i].orbit, dt, speed: enemies[i].speed * 0.4); enemies[i].facing = ang; if rng.chance(dt * 0.4) { enemies[i].orbit *= -1 } }
        case .flyer:
            if ready && los && dist < d.range { windup(i, .rect(length: dist + 1.8, width: 0.7), at: enemies[i].pos, angle: ang, harmless: true) }
            else if !los { moveEnemy(i, path, dt) }
            else { let r = to.normalized; let want = r * clamp((dist - 3) * 0.8, -1, 1) + r.perpendicular * (enemies[i].orbit * 0.8); moveEnemy(i, want.limited(1), dt); enemies[i].facing = ang }
        case .lunger, .charger:
            if ready && los && dist < d.range && dist > 1.0 { windup(i, .rect(length: d.behavior == .charger ? d.range + 1.5 : dist + 1.2, width: enemies[i].radius * 2 + 0.3), at: enemies[i].pos, angle: ang, harmless: true) }
            else if dist > 1.6 || !los { moveEnemy(i, path, dt) } else { moveEnemy(i, -to.normalized, dt, speed: enemies[i].speed * 0.6); enemies[i].facing = ang }
        case .burrower: enemies[i].state = .burrowed; enemies[i].t = 0.8; emit(.burrow(pos: enemies[i].pos))
        case .teleporter:
            if ready && dist < 8 && los {
                emit(.blink(pos: enemies[i].pos))
                let behind = hero.pos - Vec2.fromAngle(hero.facing) * 1.1
                if open(behind, false) && dungeon.clear(hero.pos, behind, shots: false) { enemies[i].pos = behind } else { enemies[i].pos = slide(hero.pos, to.normalized * 0.9, 0.35, flying: false) }
                emit(.blink(pos: enemies[i].pos))
                let a = (hero.pos - enemies[i].pos).angle
                windup(i, .cone(radius: 1.9, angle: 2.0), at: enemies[i].pos, angle: a, element: .shadow)
            } else if dist < 3 { moveEnemy(i, -to.normalized, dt, speed: enemies[i].speed * 0.7); enemies[i].facing = ang } else if dist > 6 { moveEnemy(i, path, dt) } else { moveEnemy(i, to.normalized.perpendicular * enemies[i].orbit, dt, speed: enemies[i].speed * 0.5); enemies[i].facing = ang }
        case .leaper:
            if ready && los && dist < d.range && dist > 1.3 { let p = prey.pos + prey.vel * 0.3; windup(i, .circle(d.area ?? 1.3), at: dungeon.walkable(p) ? p : prey.pos, angle: ang, hazard: d.hazard, element: d.hazard == .fire ? .fire : .physical) }
            else if dist > 2.6 || !los { moveEnemy(i, path, dt) } else { moveEnemy(i, (to.normalized.perpendicular * enemies[i].orbit - to.normalized * 0.5).normalized, dt, speed: enemies[i].speed * 0.7); enemies[i].facing = ang }
        case .guardian:
            // stă lângă ai lui, între ei și erou
            if dist < reach && ready && los { windup(i, .circle(d.area ?? 2), at: enemies[i].pos + to.normalized * min(dist, 1.1), angle: ang) } else if dist > 1.2 { moveEnemy(i, path, dt) } else { enemies[i].vel = .zero }
        case .spinner:
            if ready && los && dist < d.range { windup(i, .circle(enemies[i].radius + 0.9), at: enemies[i].pos, angle: ang, harmless: true) } else if dist > 1.8 || !los { moveEnemy(i, path, dt) } else { moveEnemy(i, -to.normalized, dt, speed: enemies[i].speed * 0.5); enemies[i].facing = ang }
        case .cocoon:
            enemies[i].vel = .zero
            if dist < d.range { windup(i, .circle(1.0), at: enemies[i].pos, angle: ang, element: .fire, harmless: true, peaceful: true) }
        case .warder: enemies[i].vel = .zero
        case .turret:
            enemies[i].vel = .zero; face(i, ang, dt * 3)
            if ready && los && dist < d.range { windup(i, .rect(length: d.range, width: 0.75), at: enemies[i].pos, angle: ang, element: .shadow) }
        case .dummy, .boss: break
        }
    }

    private func ranged(_ i: Int, _ d: EnemyDef, _ ang: Double) {
        switch d.behavior {
        case .caster:
            let prey = self.prey(i), lead = prey.pos + prey.vel * 0.35
            let p = dungeon.walkable(lead) ? lead : prey.pos
            windup(i, .circle(d.area ?? 1.4), at: p, angle: ang, hazard: d.hazard, element: d.hazard == .frost ? .frost : .fire)
        case .shaman:
            let r = d.area ?? 4
            if enemies.indices.contains(where: { $0 != i && enemies[$0].alive && enemies[$0].hp < enemies[$0].maxHP * 0.7 && enemies[$0].boss == nil && enemies[$0].pos.distance(enemies[i].pos) < r }) {
                windup(i, .circle(r), at: enemies[i].pos, angle: ang, element: .light, harmless: true, peaceful: true); enemies[i].actHit = true
            } else { windup(i, .rect(length: 3, width: 0.3), at: enemies[i].pos, angle: ang, element: .poison, harmless: true) }
        case .summoner:
            let mine = enemies[i].id
            if enemies.filter({ $0.summonedBy == mine && $0.alive }).count >= 4 { enemies[i].cooldown = 1; return }
            windup(i, .circle(1.2), at: enemies[i].pos, angle: ang, element: .shadow, harmless: true, peaceful: true)
        case .mortar:
            let prey = self.prey(i), n = d.count ?? 3, el: Element = d.hazard == .frost ? .frost : .fire
            let p = dungeon.walkable(prey.pos) ? prey.pos : enemies[i].pos
            windup(i, .circle(d.area ?? 1.2), at: p, angle: ang, hazard: d.hazard, element: el)
            for k in 1..<max(2, n) { let q = p + prey.vel * (0.35 * Double(k)) + Vec2.fromAngle(rng.range(0, 6.283)) * 1.5; if dungeon.walkable(q) { telegraph(.circle(d.area ?? 1.2), at: q, windup: enemies[i].windup + 0.22 * Double(k), damage: enemies[i].damage, owner: enemies[i].id, hazard: d.hazard, element: el) } }
        case .hooker: windup(i, .rect(length: d.range, width: 0.5), at: enemies[i].pos, angle: ang, element: .shadow, harmless: true)
        case .trapper: windup(i, .circle(0.6), at: enemies[i].pos, angle: ang, element: .lightning, harmless: true, peaceful: true)
        default: windup(i, .rect(length: min(d.range, 7), width: 0.28), at: enemies[i].pos, angle: ang, harmless: true)
        }
    }

    /// Sfârșitul pregătirii: atacul propriu-zis. Zonele de avertizare aplică singure damage-ul lor.
    private func act(_ i: Int) {
        let d = enemies[i].def, dmg = enemies[i].damage * weakness(i)
        switch d.behavior {
        case .bomber:
            let r = d.area ?? 2, p = enemies[i].pos
            emit(.explosion(pos: p, radius: r, element: .poison))
            if hero.pos.distance(p) < r + 0.2 { damageHero(dmg, from: p, source: nil) }
            for k in enemies.indices where k != i && enemies[k].targetable && enemies[k].pos.distance(p) < r { hurt(k, dmg * 0.8, .relic, element: .poison, knock: (enemies[k].pos - p).normalized * 3) }
            enemies[i].hp = 0; kill(i, .zero)
        case .archer: let n = d.count ?? 1; for k in 0..<n { fire(from: enemies[i].pos, angle: enemies[i].actDir.angle + (Double(k) - Double(n - 1) / 2) * 0.24, speed: d.projectile ?? 9, damage: dmg, owner: enemies[i].id) }; emit(.shoot(pos: enemies[i].pos, angle: enemies[i].actDir.angle, hostile: true)); recover(i)
        case .shaman:
            if enemies[i].actHit {
                for k in enemies.indices where enemies[k].alive && enemies[k].boss == nil && enemies[k].pos.distance(enemies[i].pos) < (d.area ?? 4) { let a = enemies[k].maxHP * data.rules.enemies.shamanHeal; enemies[k].hp = min(enemies[k].maxHP, enemies[k].hp + a); emit(.heal(pos: enemies[k].pos, amount: a, hero: false)) }
            } else { fire(from: enemies[i].pos, angle: enemies[i].actDir.angle, speed: d.projectile ?? 7, damage: dmg, owner: enemies[i].id, element: .poison, homing: 1.6, radius: 0.26); emit(.shoot(pos: enemies[i].pos, angle: enemies[i].actDir.angle, hostile: true)) }
            recover(i)
        case .summoner:
            for k in 0..<(d.count ?? 2) {
                if mode == .arena && enemies.filter(\.alive).count >= data.watch.maxEnemies { break }
                let p = slide(enemies[i].pos, Vec2.fromAngle(Double(k) * 2.4 + rng.range(0, 1)) * 1.3, 0.3, flying: true)
                spawn(d.summon ?? "licurig", at: p, room: enemies[i].room, elite: nil, asleep: false, summonedBy: enemies[i].id)
            }
            recover(i)
        case .hooker: fire(from: enemies[i].pos, angle: enemies[i].actDir.angle, speed: d.projectile ?? 12, damage: dmg, owner: enemies[i].id, element: .shadow, radius: 0.26, hook: true); emit(.shoot(pos: enemies[i].pos, angle: enemies[i].actDir.angle, hostile: true)); recover(i)
        case .trapper:
            if traps.count >= data.rules.modes.trapMax { traps.removeFirst() }
            let p = slide(enemies[i].pos, enemies[i].actDir * 1.6, 0.3, flying: false); traps.append(Trap(id: newID(), pos: p, damage: dmg, radius: d.area ?? 1.5, owner: enemies[i].id)); emit(.trap(pos: p)); recover(i)
        case .spinner: enemies[i].state = .act; enemies[i].t = data.rules.modes.spinTime; enemies[i].tick = 0
        case .cocoon:
            let p = enemies[i].pos, room = enemies[i].room, id = enemies[i].id
            enemies[i].hp = 0; enemies[i].dead = true; emit(.hatch(pos: p))
            for k in 0..<(d.count ?? 3) {
                if mode == .arena && enemies.filter(\.alive).count >= data.watch.maxEnemies { break }
                spawn(d.summon ?? "acar", at: slide(p, Vec2.fromAngle(Double(k) * 2.1) * 0.8, 0.28, flying: true), room: room, elite: nil, asleep: false, summonedBy: id)
            }
        case .lunger, .flyer: enemies[i].state = .act; enemies[i].t = d.behavior == .flyer ? 0.42 : 0.4
        case .charger: enemies[i].state = .act; enemies[i].t = (d.range + 1.5) / data.rules.enemies.chargeSpeed
        default: recover(i)
        }
    }
}
