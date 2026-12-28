import Foundation

/// Mecanicile zonelor: fiecare zonă are una numai a ei. Lovesc pe oricine, deci pot fi folosite împotriva dușmanilor.
extension GameSim {
    public var mechanic: ZoneMechanic { data.zone(mission.zone).mechanic }
    /// Daunele zonei cresc la fel ca ale dușmanilor.
    var wildDamage: Double { mechanic.damage * dangerScale }
    var dangerScale: Double { growth * diff.enemyDamage * (1 + data.threat.damagePerThreat * Double(mission.threat - 1)) * lifeDamage * mission.bonus(data).damage }
    /// 0 = apa e jos, 1 = apa e sus. Urcă și coboară lin.
    public var tide: Double {
        let m = mechanic
        guard m.kind == .maree, mode == .mission || mode == .arena else { return 0 }
        let t = mechT.truncatingRemainder(dividingBy: m.every), up = m.every - m.size - m.windup
        return t < up ? 0 : t < up + m.windup ? (t - up) / m.windup : t > m.every - 1 ? m.every - t : 1
    }
    func wet(_ p: Vec2) -> Bool { tide > 0.6 && dungeon.cover(p) == 3 }

    func updateMechanic(_ dt: Double) {
        guard mode == .mission || mode == .arena, outcome == .running, finishT <= 0 || mode == .mission, hero.alive else { return }
        let m = mechanic, before = tide, old = mechT
        mechT += dt
        let awake = enemies.contains { $0.alive && $0.state != .asleep && !$0.def.behavior.still && $0.pos.distance(hero.pos) < 10 }
        switch m.kind {
        case .maree:
            if before == 0, tide > 0 { emit(.tide(rising: true)) } else if before >= 1, tide < 1 { emit(.tide(rising: false)) }
            if wet(hero.pos), !hero.rolling { hero.slowT = max(hero.slowT, 0.1) }
        case .spori:
            for i in vents.indices {
                vents[i].cd -= dt
                guard vents[i].cd <= 0, vents[i].pos.distance(hero.pos) < 11 else { continue }
                let p = vents[i].pos
                if p.distance(hero.pos) < m.size || enemies.contains(where: { $0.alive && $0.state != .asleep && $0.pos.distance(p) < 0.8 }) { vents[i].cd = m.every; wildTelegraph(.circle(m.size), p, m, .poison, .poison) }
            }
        case .guri, .glife:
            for v in vents where v.pos.distance(hero.pos) < 10 && Int((mechT + v.phase) / m.every) != Int((old + v.phase) / m.every) {
                if let q = v.partner { wildTelegraph(.rect(length: v.pos.distance(q), width: m.size), v.pos, m, .lightning, nil, angle: (q - v.pos).angle) } else { wildTelegraph(.circle(m.size), v.pos, m, .fire, nil) }
            }
        case .stalactite:
            guard awake, !bossActive else { break }
            fallT -= dt
            if fallT <= 0 {
                fallT = m.every * rng.range(0.8, 1.2)
                for k in 0..<m.count {
                    let p = k == 0 ? hero.pos + hero.vel * 0.4 : hero.pos + Vec2.fromAngle(rng.range(0, 6.283)) * rng.range(1.8, 5)
                    if dungeon.walkable(p) { wildTelegraph(.circle(m.size), p, m, .physical, nil, extra: Double(k) * 0.18) }
                }
            }
        case .puls:
            guard awake, !bossActive, let r = dungeon.rooms.firstIndex(where: { $0.contains(hero.pos) }) else { break }
            fallT -= dt
            if fallT <= 0 {
                fallT = m.every * rng.range(0.9, 1.15)
                let b = dungeon.rooms[r], c = Vec2(Double(b.x) + Double(b.w) / 2, Double(b.y) + Double(b.h) / 2)
                startPulse(c, windup: m.windup, speed: m.size, damage: wildDamage, owner: nil, room: r)
            }
        case .limbi:
            let R = data.rules.modes
            for i in hands.indices {
                hands[i].angle += hands[i].rate * dt; hands[i].cd -= dt
                let h = hands[i], u = Vec2.fromAngle(h.angle)
                func on(_ p: Vec2, _ r: Double) -> Bool { let d = p - h.pos, f = d.dot(u); return f > 0.3 && f < h.length + r && abs(d.dot(u.perpendicular)) < 0.2 + r }
                if on(hero.pos, 0.25), !bossActive { damageHero(wildDamage, from: h.pos) }
                if h.cd <= 0 {
                    var any = false
                    for e in enemies.indices where enemies[e].targetable && enemies[e].state != .asleep && !enemies[e].flying && on(enemies[e].pos, enemies[e].radius) { any = true; let k0 = kills; hurt(e, wildDamage * R.wildShare * 0.6, .dot, knock: u.perpendicular * (h.rate > 0 ? 4 : -4), wild: true); if kills > k0 { secretTrap(kills - k0) } }
                    if any { hands[i].cd = R.handTick }
                }
            }
        case .ecou: updateEcho(dt, awake || bossActive)
        case .gheata, .miere, .sigilii: break
        }
    }
    private func wildTelegraph(_ s: TelegraphShape, _ p: Vec2, _ m: ZoneMechanic, _ el: Element, _ hz: HazardKind?, angle: Double = 0, extra: Double = 0) {
        telegraphs.append(Telegraph(id: newID(), owner: nil, shape: s, pos: p, angle: angle, duration: (m.windup + extra) * tuning.windup, damage: wildDamage, hazard: hz, element: el, wild: true))
        emit(.telegraph(id: nextID, big: false))
    }
    /// Umbra calcă exact pe unde ai trecut acum câteva secunde. Doare la atingere pe oricine, apoi se destramă o clipă.
    private func updateEcho(_ dt: Double, _ live: Bool) {
        let m = mechanic
        trailT -= dt
        if trailT <= 0 { trailT = 0.05; trail.append((hero.pos, hero.facing)); if trail.count > Int(m.every / 0.05) { trail.removeFirst() } }
        guard let p = trail.first, trail.count >= Int(m.every / 0.05) else { return }
        let rest = max(0, (echo?.rest ?? 0) - dt), safe = props.contains { $0.kind == .hearth && $0.used && $0.pos.distance(p.pos) < 3.5 }
        echo = Echo(pos: p.pos, facing: p.facing, rest: rest, live: live && !safe)
        guard live, !safe, rest <= 0 else { return }
        if p.pos.distance(hero.pos) < m.size, !hero.rolling { damageHero(wildDamage, from: p.pos); echo!.rest = m.windup; emit(.blink(pos: p.pos)); return }
        for e in enemies.indices where enemies[e].targetable && enemies[e].state != .asleep && enemies[e].pos.distance(p.pos) < m.size + enemies[e].radius { hurt(e, wildDamage * data.rules.modes.wildShare, .dot, element: .shadow, wild: true); echo!.rest = m.windup * 0.4; return }
    }
    /// Cât din viteză rămâne pe suprafața de sub picioare.
    func footing(_ p: Vec2) -> Double {
        switch dungeon.cover(p) { case 1: data.rules.modes.iceSpeed; case 2: mechanic.size; case 3: wet(p) ? data.rules.modes.wetSlow : 1; default: 1 }
    }

    // MARK: Cercuri care se lărgesc
    func startPulse(_ p: Vec2, windup: Double, speed: Double, damage: Double, owner: Int?, room: Int?) {
        if windup > 0 { telegraph(.circle(1.3), at: p, windup: windup, damage: 0, owner: owner, element: .shadow, harmless: true) }
        pulses.append(Pulse(id: newID(), pos: p, r: -speed * windup, speed: speed * (0.5 + 0.5 * tuning.enemySpeed), reach: data.rules.modes.pulseReach, damage: damage, owner: owner, room: room))
    }
    func updatePulses(_ dt: Double) {
        let R = data.rules.modes
        for i in pulses.indices.reversed() {
            let was = pulses[i].r
            pulses[i].r += pulses[i].speed * dt
            let p = pulses[i], d = p.pos.distance(hero.pos)
            if was <= 0, p.r > 0 { emit(.pulse(pos: p.pos)) }
            if let o = p.owner, p.r <= 0, !enemies.contains(where: { $0.id == o && $0.alive }) { pulses.remove(at: i); continue }
            if p.r > 0, !p.hit, abs(d - p.r) < R.pulseWidth, p.room.map({ dungeon.rooms[$0].contains(hero.pos) }) ?? true {
                if hero.rolling || hero.invulnerable > 0 { nearMiss(); if d < p.r { pulses[i].hit = true } }
                else if !lit(hero.pos) { pulses[i].hit = true; damageHero(p.damage, from: p.pos, source: p.owner) }
            }
            if p.r > p.reach { pulses.remove(at: i) }
        }
    }
    /// Lângă o lumină cercul întunecat trece fără să atingă.
    func lit(_ p: Vec2) -> Bool {
        let r = data.rules.modes.pulseSafe, t = p.tile
        if props.contains(where: { $0.kind == .hearth && $0.used && $0.pos.distance(p) < r + 0.8 }) { return true }
        return (-2...2).contains { j in (-2...2).contains { i in dungeon[t.x + i, t.y + j] == .light && IPoint(t.x + i, t.y + j).center.distance(p) < r } }
    }

    // MARK: Capcane lăsate de dușmani
    func updateTraps(_ dt: Double) {
        let R = data.rules.modes
        for i in traps.indices.reversed() {
            traps[i].t += dt; let t = traps[i]
            if t.t > R.trapArm, t.pos.distance(hero.pos) < R.trapReach, hero.alive { telegraph(.circle(t.radius), at: t.pos, windup: R.trapFuse * tuning.windup, damage: t.damage, owner: nil, element: .lightning); traps.remove(at: i) }
            else if t.t > R.trapLife { traps.remove(at: i) }
        }
    }
    /// Apărarea dată de pecete și de apărători vecinilor lor.
    func updateGuards() {
        for i in enemies.indices { enemies[i].cut = 0 }
        for g in enemies where g.alive && g.def.aura != nil && g.state != .asleep && g.freezeT <= 0 {
            for i in enemies.indices where enemies[i].alive && enemies[i].id != g.id && enemies[i].def.aura == nil && enemies[i].pos.distance(g.pos) < (g.def.aura ?? 0) { enemies[i].cut = max(enemies[i].cut, (g.def.cut ?? 0) * (enemies[i].boss != nil ? 0.7 : 1)) }
        }
    }
}
