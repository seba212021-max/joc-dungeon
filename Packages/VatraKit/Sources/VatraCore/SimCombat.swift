import Foundation

extension GameSim {
    // MARK: Damage către inamici
    func hurt(_ e: Int, _ base: Double, _ src: HitSource, element: Element = .physical, knock: Vec2 = .zero, heavy: Bool = false, wild: Bool = false) {
        guard enemies[e].alive, enemies[e].invulnerable <= 0, enemies[e].state != .burrowed else { return }
        if enemies[e].boss != nil && enemies[e].state == .asleep { return } // bossul nu poate fi rănit înainte să înceapă lupta
        let R = data.rules.combat
        let fx = src == .melee ? stats.meleeFX : src == .ranged ? stats.rangedFX : [:]
        let h = data.progression.hero
        // Scutul oprește loviturile din față, în afara atacurilor proprii
        if enemies[e].def.behavior == .shielded, src == .melee || src == .ranged, enemies[e].state == .chase, !heavy {
            let from = (hero.pos - enemies[e].pos).angle
            if abs(angleDelta(enemies[e].facing, from)) < 1.0 { emit(.blocked(pos: enemies[e].pos)); enemies[e].hp -= base * R.shieldLeak; enemies[e].flash = 0.4; if enemies[e].hp <= 0 { track.slain += 1; kill(e, knock) }; return }
        }
        var bonus = 0.0, crit = 1.0
        let frac = enemies[e].hp / enemies[e].maxHP
        if frac < R.executeBelow { bonus += fx[.execute] ?? 0 }
        if frac > R.openerAbove { bonus += fx[.opener] ?? 0 }
        if hero.hp < stats.maxHP * R.furyBelow { bonus += stats.all[.fury] ?? 0 }
        bonus += stats.all[.damage] ?? 0
        if enemies[e].boss != nil || enemies[e].elite != nil { bonus += stats.all[.bossDamage] ?? 0 }
        if rules.contains(.sticla) { bonus += data.rules.modes.glassGiven }
        if src == .melee || src == .ranged {
            if let v = stats.all[.momentum] { bonus += v * hero.momentum }
            if let v = stats.all[.stillness], hero.still > R.stillTime { bonus += v }
        }
        if hero.rageT > 0 { bonus += hero.rage }
        if src == .melee || src == .ranged, rng.chance(h.critChance + (fx[.crit] ?? 0)) { crit = h.critDamage + (fx[.critDamage] ?? 0) }
        var dmg = Formula.damage(base: base, scale: 1, bonus: bonus, crit: crit)
        if enemies[e].ward > 0 { let a = min(enemies[e].ward, dmg); enemies[e].ward -= a; dmg -= a; if dmg <= 0 { enemies[e].flash = 0.5; wake(e); emit(.blocked(pos: enemies[e].pos)); return } }
        if enemies[e].cut > 0 { dmg *= 1 - enemies[e].cut; if src != .dot, enemies[e].lastHit > 0.3 { emit(.shielded(pos: enemies[e].pos)) } }
        enemies[e].hp -= dmg; enemies[e].flash = 1; enemies[e].lastHit = 0
        track.source = src; if enemies[e].boss != nil, src == .melee || src == .relic { track.onlyArrows = false }
        let kr = (enemies[e].boss != nil ? R.bossKnock : enemies[e].def.knock) * (enemies[e].elite != nil ? R.eliteKnock : 1)
        enemies[e].knock += knock * (kr * 2.2)
        wake(e)
        if enemies[e].def.behavior == .dummy { if src == .melee { secretDummy() }; dummyDamage += dmg; enemies[e].hp = enemies[e].maxHP; if dummyTime <= 0 { dummyTime = 0.001 } }
        emit(.hit(id: enemies[e].id, pos: enemies[e].pos, amount: dmg, crit: crit > 1, element: element, heavy: heavy))
        if src == .melee || src == .ranged {
            if let v = fx[.burn] { enemies[e].burnT = R.burnTime; enemies[e].burnDPS = max(enemies[e].burnDPS, base * v / R.burnTime) }
            if let v = fx[.poison] { enemies[e].poisonT = R.poisonTime; enemies[e].poisonDPS = max(enemies[e].poisonDPS, base * v / R.poisonTime) }
            if let v = fx[.frost], rng.chance(v) { enemies[e].frostT = R.frostTime }
            if let v = fx[.weaken] { enemies[e].weakT = R.weakenTime; enemies[e].weak = min(R.weakenMax, v) }
            if let v = fx[.lifesteal], hero.alive { let h = min(dmg * v, stats.maxHP * R.leechCap, stats.maxHP * hero.leech); hero.leech -= h / stats.maxHP; hero.hp = min(stats.maxHP, hero.hp + h) }
            if let v = fx[.chain], rng.chance(v) { chain(from: e, damage: base * R.chainDamage, count: R.chainCount) }
            if src == .melee, stats.meleeFX[.frenzy] != nil { hero.frenzy = min(Int(R.frenzyMax), hero.frenzy + 1); hero.frenzyT = R.frenzyTime }
            // foc și gheață pe același dușman: abur
            if let v = stats.all[.steam], enemies[e].burnT > 0, enemies[e].frostT > 0 || enemies[e].freezeT > 0 {
                enemies[e].burnT = 0; enemies[e].frostT = 0
                burst(enemies[e].pos, R.steamRadius, (src == .melee ? stats.meleeDamage : stats.rangedDamage) * v, .frost)
            }
        }
        // o lovitură grea întrerupe dușmanii mici
        if heavy, enemies[e].boss == nil, enemies[e].def.knock >= 0.75, enemies[e].state == .windup { cancel(e); enemies[e].state = .recover; enemies[e].t = 0.5 }
        if enemies[e].hp <= 0 { if !wild { track.slain += 1 }; kill(e, knock) }
    }
    private func chain(from e: Int, damage: Double, count: Int) {
        var pts = [enemies[e].pos], hit = Set([enemies[e].id])
        for _ in 0..<count {
            guard let n = enemies.indices.filter({ enemies[$0].targetable && !hit.contains(enemies[$0].id) && enemies[$0].pos.distance(pts.last!) < data.rules.combat.chainRange }).min(by: { enemies[$0].pos.distance(pts.last!) < enemies[$1].pos.distance(pts.last!) }) else { break }
            hit.insert(enemies[n].id); pts.append(enemies[n].pos)
            if let v = stats.all[.overload] { enemies[n].freezeT = max(enemies[n].freezeT, enemies[n].boss != nil ? v * 0.2 : v) }
            hurt(n, damage, .relic, element: .lightning)
        }
        if pts.count > 1 { emit(.lightning(pts)) }
    }
    func wake(_ e: Int) {
        guard enemies[e].state == .asleep, enemies[e].boss == nil else { return }
        let room = enemies[e].room
        for k in enemies.indices where enemies[k].room == room && enemies[k].state == .asleep && enemies[k].boss == nil && (mode != .tutorial || enemies[k].pos.distance(enemies[e].pos) < 4) { enemies[k].state = .chase; enemies[k].cooldown = rng.range(0.2, 1.0) }
    }

    func kill(_ e: Int, _ knock: Vec2) {
        guard !enemies[e].dead else { return } // o explozie în lanț îl poate ucide în timp ce lovitura e încă în calcul
        let x = enemies[e], R = data.rules.enemies
        enemies[e].hp = 0; enemies[e].dead = true; kills += 1
        cancel(e)
        if x.target2 { goalCount += 1; emit(.goal(goalCount, goalTotal)) }
        emit(.enemyDied(pos: x.pos, def: x.boss?.id ?? x.def.id, scale: x.scale, elite: x.elite != nil, boss: x.boss != nil, angle: knock.angle))
        if let v = stats.all[.killHeal], hero.alive { hero.hp = min(stats.maxHP, hero.hp + stats.maxHP * v) }
        onKill(x)
        let share = x.mini || x.summonedBy != nil ? R.minionShare : 1.0, em = x.elite != nil ? R.eliteShare : 1.0
        let l = data.progression.loot, th = Double(mission.threat - 1), extra = mission.bonus(data)
        reward(.xp(Int((x.def.xp * share * em * diff.xp * (1 + data.threat.xpPerThreat * th) * tuning.xp * extra.xp * (1 + (stats.all[.xp] ?? 0))).rounded(.up))))
        gainEssence(x.def.essence * share * em)
        let coins = x.def.coins * share * em * diff.coins * (1 + data.threat.coinsPerThreat * th) * tuning.coins * extra.coins * (1 + (stats.all[.coins] ?? 0))
        if mode != .tutorial, mode != .lesson, coins >= 1 { dropCoins(x.pos, coins) }
        if let v = stats.meleeFX[.explode] { let r = data.rules.combat.explodeRadius; emit(.explosion(pos: x.pos, radius: r, element: .fire)); for k in enemies.indices where k != e && enemies[k].targetable && enemies[k].pos.distance(x.pos) < r + enemies[k].radius { hurt(k, stats.meleeDamage * v, .relic, element: .fire, knock: (enemies[k].pos - x.pos).normalized * 2) } }
        for n in x.natures { guard let b = n.blast else { continue }; telegraph(.circle(b), at: x.pos, windup: 0.9 * tuning.windup, damage: x.damage, owner: nil, element: .fire) }
        if x.def.behavior == .splitter && !x.mini {
            // pe ceas, împărțirea respectă și ea numărul maxim de dușmani
            let free = mode == .arena ? max(0, data.watch.maxEnemies - enemies.filter(\.alive).count) : .max
            for k in 0..<min(free, x.def.count ?? 2) {
                let p = slide(x.pos, Vec2.fromAngle(Double(k) * .pi + rng.range(0, 1)) * 0.5, 0.3, flying: false)
                spawn(x.def.id, at: p, room: x.room, elite: nil, asleep: false, mini: true)
            }
        }
        if mode == .mission || mode == .camp, x.boss == nil, share == 1 {
            if rng.chance(l.arrowChance) { drop(.arrows(3 + rng.int(4)), x.pos) }
            if !rules.contains(.faraInimi), rng.chance(l.heartChance * (hero.hp < stats.maxHP * 0.5 ? 2 : 1)) { drop(.heart, x.pos) }
            if rng.chance((x.elite != nil ? l.eliteItemChance : l.enemyItemChance) * (1 + (stats.all[.drops] ?? 0))) { drop(.item(loot.item(minRarity: x.elite != nil && rng.chance(data.rules.world.eliteRareChance) ? .rar : .comun)), x.pos) }
        }
        afterlife(x, share)
        if let b = x.boss { secretBossDied(b, x); bossDied(b, x.pos) }
    }
    /// Efectele eroului la moartea unui dușman și descoperirea combinațiilor de rune.
    private func onKill(_ x: Enemy) {
        guard hero.alive else { return }
        let R = data.rules.combat, fx = stats.all
        if let v = fx[.killShield] { hero.shield = max(hero.shield, min(stats.maxHP * R.killShieldMax, hero.shield + stats.maxHP * v)); hero.shieldT = max(hero.shieldT, R.killShieldTime) }
        if let v = fx[.killRelic] { for k in 0..<3 { hero.relicCD[k] = max(0, hero.relicCD[k] - v) } }
        if let v = fx[.wispOnKill], wisps.count < R.wispMax, rng.chance(v) { let w = data.relic("felinar")!; wisps.append(Wisp(id: newID(), pos: x.pos, life: R.wispLife, power: w.power * stats.relicScale, radius: w.radius)) }
        if fx[.plague] != nil, x.poisonT > 0 {
            for k in enemies.indices where enemies[k].id != x.id && enemies[k].targetable && enemies[k].pos.distance(x.pos) < R.plagueRadius { enemies[k].poisonT = R.poisonTime; enemies[k].poisonDPS = max(enemies[k].poisonDPS, x.poisonDPS) }
            emit(.shockwave(pos: x.pos, radius: R.plagueRadius, element: .poison))
        }
        guard mode == .mission || mode == .arena else { return }
        for c in loadout.combos(data) where !knownCombos.contains(c.id) { knownCombos.insert(c.id); reward(.combo(c.id)); emit(.combo(id: c.id, pos: hero.pos)) }
    }
    /// Regulile care se declanșează la moartea unui dușman.
    private func afterlife(_ x: Enemy, _ share: Double) {
        guard x.boss == nil, share == 1, mode == .mission || mode == .arena else { return }
        let M = data.rules.modes
        if rules.contains(.bezna) { hero.light = min(1, hero.light + M.darkKill) }
        if rules.contains(.cenusaVie) { telegraph(.circle(M.ashRadius), at: x.pos, windup: 0.8 * tuning.windup, damage: x.damage * M.ashDamage, owner: nil, hazard: .fire, element: .fire) }
        if rules.contains(.umbre), !x.shade, x.def.behavior != .bomber, rng.chance(M.shadeChance) { rising.append((x.def.id, x.pos, x.room, M.shadeDelay)); emit(.rising(pos: x.pos)) }
    }
    func updateRules(_ dt: Double) {
        let M = data.rules.modes
        for i in rising.indices { rising[i].t -= dt }
        for r in rising where r.t <= 0 {
            if mode == .arena && enemies.filter(\.alive).count >= data.watch.maxEnemies { continue }
            let e = spawn(r.def, at: r.pos, room: r.room, elite: nil, asleep: false, summonedBy: 0)
            if e >= 0 { enemies[e].shade = true; enemies[e].maxHP *= M.shadeHP; enemies[e].hp = enemies[e].maxHP; enemies[e].ward = 0 }
        }
        rising.removeAll { $0.t <= 0 }
        if rules.contains(.bezna), hero.alive, outcome == .running, finishT <= 0, mode == .mission || mode == .arena {
            if props.contains(where: { $0.kind == .hearth && $0.used && $0.pos.distance(hero.pos) < 4 }) { hero.light = min(1, hero.light + dt) }
            else { hero.light = max(0, hero.light - dt / M.darkTime) }
            // întunericul nu omoară singur, dar lasă eroul la un pas de moarte
            if hero.light <= 0 { hero.hp = max(stats.maxHP * 0.12, hero.hp - stats.maxHP * M.darkDrain * dt) }
        }
    }
    func gainEssence(_ v: Double) { hero.essence = min(data.progression.hero.essenceMax, hero.essence + v * (1 + (stats.all[.essence] ?? 0))) }
    func reward(_ r: Reward) {
        if mode == .lesson { return } // în tutorialul de pe ceas nu se câștigă și nu se pierde nimic
        switch r {
        case .xp(let v): if v <= 0 { return }; earned.xp += v
        case .coins(let v): earned.coins += v
        case .item(let i): earned.items.append(i)
        case .relic(let id): earned.relics.append(id); ownedRelics.insert(id)
        case .combo, .secret: break
        }
        // comasează XP și monede, ca să fie puține evenimente
        for k in rewards.indices {
            switch (rewards[k], r) {
            case (.xp(let a), .xp(let b)): rewards[k] = .xp(a + b); return
            case (.coins(let a), .coins(let b)): rewards[k] = .coins(a + b); return
            default: continue
            }
        }
        rewards.append(r)
    }

    // MARK: Pradă
    func drop(_ k: PickupKind, _ p: Vec2) {
        let v = Vec2.fromAngle(rng.range(0, 6.283)) * rng.range(1.2, 2.8)
        pickups.append(Pickup(id: newID(), kind: k, pos: p, vel: v))
    }
    func dropCoins(_ p: Vec2, _ total: Double) {
        let t = loot.coins(total), n = min(5, max(1, t / 3))
        for k in 0..<n { drop(.coin(t / n + (k < t % n ? 1 : 0)), p) }
    }
    func updatePickups(_ dt: Double) {
        var i = 0
        while i < pickups.count {
            pickups[i].age += dt
            let d = hero.pos - pickups[i].pos, dist = d.length
            let isLoot: Bool = { switch pickups[i].kind { case .item, .relic: true; default: false } }()
            var wanted = hero.alive && pickups[i].age > 0.45
            if case .arrows = pickups[i].kind { wanted = wanted && hero.arrows < stats.maxArrows }
            if case .heart = pickups[i].kind { wanted = wanted && hero.hp < stats.maxHP }
            // la final de misiune totul vine la erou, ca să nu se piardă nimic
            let reach = outcomePending ? 40.0 : max(tuning.lootReach, isLoot ? 1.1 : 2.6)
            if wanted && dist < reach { pickups[i].magnet = true }
            if pickups[i].magnet && wanted {
                pickups[i].pos += d.normalized * min(dist, 13 * dt)
                if dist < 0.5 { collect(pickups[i]); pickups.remove(at: i); continue }
            } else {
                pickups[i].pos = slide(pickups[i].pos, pickups[i].vel * dt, 0.1, flying: false); pickups[i].vel = pickups[i].vel * max(0, 1 - 5 * dt)
            }
            i += 1
        }
    }
    var outcomePending: Bool { finishT > 0 || outcome != .running }
    func collect(_ p: Pickup) {
        switch p.kind {
        case .coin(let v): reward(.coins(v))
        case .arrows(let n): hero.arrows = min(stats.maxArrows, hero.arrows + n)
        case .heart: hero.hp = min(stats.maxHP, hero.hp + stats.maxHP * data.rules.world.heartHeal); emit(.heal(pos: hero.pos, amount: stats.maxHP * data.rules.world.heartHeal, hero: true))
        case .essence(let v): gainEssence(v)
        case .item(let it): reward(.item(it))
        case .relic(let id): reward(.relic(id))
        }
        emit(.pickup(kind: p.kind, pos: p.pos))
    }
    /// Colectează tot ce a rămas pe jos (abandon sau final).
    public func collectRemaining() { for p in pickups { switch p.kind { case .coin, .item, .relic: collect(p); default: break } }; pickups.removeAll() }

    // MARK: Relicve
    public func canUseRelic(_ k: Int) -> Bool {
        guard k < loadout.relics.count, let id = loadout.relics[k], let r = data.relic(id) else { return false }
        return hero.relicCD[k] <= 0 && hero.essence >= r.essence
    }
    func useRelic(_ k: Int) {
        guard k < loadout.relics.count, let id = loadout.relics[k], let r = data.relic(id) else { return }
        guard canUseRelic(k), hero.alive else { emit(.notReady); return }
        let cd = r.cooldown * (1 - min(0.6, stats.all[.relicCooldown] ?? 0))
        hero.relicCD[k] = cd; hero.relicMax[k] = cd; hero.essence -= r.essence
        emit(.relic(id: r.id, pos: hero.pos, radius: r.radius))
        if tutorial == .relic { tutorialT = 1 }
        if lesson?.step == .relic { lesson!.used = true; lesson!.t = 0 }
        cast(r, 1, slot: k)
    }
    /// Efectul unei relicve. `boost` = puterea în plus dată de Zarurile de Os.
    private func cast(_ r: RelicDef, _ boost: Double, slot: Int) {
        let p = r.power * stats.relicScale * boost, R = data.rules.combat
        func near(_ rad: Double) -> [Int] { enemies.indices.filter { enemies[$0].targetable && enemies[$0].pos.distance(hero.pos) < rad + enemies[$0].radius } }
        switch r.kind {
        case .push: for e in near(r.radius) { let d = (enemies[e].pos - hero.pos).normalized; hurt(e, p, .relic, element: .light, knock: d * 9); if enemies[e].alive && enemies[e].boss == nil { cancel(e); enemies[e].state = .stunned; enemies[e].t = 0.9 } }
        case .lightning:
            for e in near(r.radius).sorted(by: { enemies[$0].pos.distance(hero.pos) < enemies[$1].pos.distance(hero.pos) }).prefix(r.count ?? 4) { emit(.lightning([hero.pos, enemies[e].pos])); hurt(e, p, .relic, element: .lightning) }
        case .haste: hero.hasteT = r.duration; hero.haste = r.power
        case .shield: hero.shield = stats.maxHP * r.power * boost; hero.shieldT = r.duration
        case .bomb:
            let t = aimTarget(hero.facing, range: 7, cone: 1.4) ?? aimTarget(nil, range: 6, cone: 9)
            let c = t.map { enemies[$0].pos } ?? slide(hero.pos, Vec2.fromAngle(hero.facing) * 3, 0.2, flying: true)
            telegraphs.append(Telegraph(id: newID(), owner: nil, shape: .circle(r.radius), pos: c, angle: 0, duration: 0.45, damage: p, hazard: .fire, element: .fire, harmless: true, hitsEnemies: true))
        case .freeze: for e in near(r.radius) { hurt(e, p, .relic, element: .frost); enemies[e].freezeT = enemies[e].boss != nil ? r.duration * 0.25 : r.duration; if enemies[e].boss == nil { cancel(e) } }
        case .heal: addZone(hero.pos, radius: r.radius, life: r.duration, dps: r.power, hostile: false, kind: .heal)
        case .wisp: wisps.append(Wisp(id: newID(), pos: hero.pos, life: r.duration, power: p, radius: r.radius))
        case .quiver: hero.arrows = min(stats.maxArrows, hero.arrows + (r.count ?? 10)); hero.quiverT = r.duration; hero.quiver = r.power * boost
        case .dash:
            hero.dashT = r.duration; hero.dashHit = []; hero.dashPower = p; hero.swingT = -1; hero.rollT = -1
            let t = aimTarget(hero.facing, range: r.radius, cone: 1.2)
            hero.dashDir = t.map { (enemies[$0].pos - hero.pos).normalized } ?? Vec2.fromAngle(hero.facing); hero.facing = hero.dashDir.angle; hero.invulnerable = 0.4
        case .whirl: hero.whirlT = r.duration; hero.whirlTick = 0; hero.whirlPower = p; hero.whirlRadius = r.radius
        case .beam:
            let t = aimTarget(hero.facing, range: r.radius, cone: 1.4) ?? aimTarget(nil, range: r.radius, cone: 9)
            if let t { hero.facing = (enemies[t].pos - hero.pos).angle }
            let u = Vec2.fromAngle(hero.facing)
            var len = 0.5; while len < r.radius, !dungeon[(hero.pos + u * len).tile].blocksShots { len += 0.25 }
            emit(.beam(from: hero.pos, to: hero.pos + u * len, element: .shadow))
            for e in enemies.indices where enemies[e].targetable { let d = enemies[e].pos - hero.pos, f = d.dot(u); if f > 0 && f < len + enemies[e].radius && abs(d.dot(u.perpendicular)) < 0.7 + enemies[e].radius { hurt(e, p, .relic, element: .shadow, knock: u * 3, heavy: true) } }
        case .reflect: hero.reflectT = r.duration; hero.reflectPower = p
        case .root:
            for e in near(r.radius) { hurt(e, p * 0.2, .relic, element: .poison); enemies[e].poisonT = max(enemies[e].poisonT, r.duration + 1); enemies[e].poisonDPS = max(enemies[e].poisonDPS, p / (r.duration + 1)); if enemies[e].alive, enemies[e].boss == nil { cancel(e); enemies[e].state = .stunned; enemies[e].t = r.duration } }
        case .ghost: hero.ghostT = r.duration; hero.invulnerable = max(hero.invulnerable, r.duration); hero.hasteT = r.duration; hero.haste = r.power
        case .drum: hero.drumLeft = r.count ?? 3; hero.drumStep = r.duration / Double(hero.drumLeft); hero.drumT = 0; hero.drumPower = p; hero.drumRadius = r.radius
        case .pull:
            for e in near(r.radius) where dungeon.clear(hero.pos, enemies[e].pos, shots: true) {
                hurt(e, p, .relic, element: .frost); guard enemies[e].alive, enemies[e].boss == nil else { continue }
                let d = hero.pos - enemies[e].pos; cancel(e); enemies[e].state = .stunned; enemies[e].t = 0.8; enemies[e].knock = d.normalized * (max(0, d.length - 1.2) * 7)
            }
        case .slowtime: hero.warpT = r.duration; emit(.warp(pos: hero.pos, time: r.duration))
        case .totem: wisps.append(Wisp(id: newID(), pos: hero.pos + Vec2.fromAngle(hero.facing) * 0.6, life: r.duration, power: p, radius: r.radius, rate: 0.5, totem: true))
        case .blink:
            let from = hero.pos
            for _ in 0..<Int(r.radius / 0.25) { let n = slide(hero.pos, Vec2.fromAngle(hero.facing) * 0.25, data.progression.hero.radius, flying: false); if n.distance(hero.pos) < 0.02 { break }; hero.pos = n }
            hero.invulnerable = max(hero.invulnerable, 0.35); hero.swingT = -1; hero.rollT = -1
            emit(.lightning([from, hero.pos])); burst(from, 1.9, p, .lightning, knock: 4); burst(hero.pos, 1.9, p, .lightning, knock: 4)
        case .rage: hero.hp = max(min(hero.hp, stats.maxHP * 0.1), hero.hp - stats.maxHP * R.rageCost); hero.rageT = r.duration; hero.rage = r.power * boost
        case .gamble:
            // sare peste relicvele care ar goli totul fără țintă și peste ea însăși
            let pool = data.relics.filter { $0.kind != .gamble && $0.kind != .refresh && $0.kind != .quiver }, q = rng.pick(pool)
            emit(.relic(id: q.id, pos: hero.pos, radius: q.radius)); cast(q, r.power, slot: slot)
        case .meteor:
            let foes = near(9).filter { enemies[$0].state != .asleep }
            for k in 0..<(r.count ?? 5) {
                let c = foes.isEmpty ? hero.pos + Vec2.fromAngle(hero.facing + rng.range(-0.8, 0.8)) * rng.range(2, 5) : enemies[foes[k % foes.count]].pos + Vec2.fromAngle(rng.range(0, 6.283)) * rng.range(0, 0.8)
                telegraphs.append(Telegraph(id: newID(), owner: nil, shape: .circle(r.radius), pos: c, angle: 0, duration: 0.45 + 0.22 * Double(k), damage: p, element: .fire, harmless: true, hitsEnemies: true))
            }
        case .wave:
            let u = Vec2.fromAngle(aimTarget(hero.facing, range: r.radius, cone: 1.4).map { (enemies[$0].pos - hero.pos).angle } ?? hero.facing); hero.facing = u.angle
            for e in near(r.radius) { let d = enemies[e].pos - hero.pos; guard abs(angleDelta(u.angle, d.angle)) < 0.75 else { continue }; hurt(e, p, .relic, element: .frost, knock: u * 8); enemies[e].frostT = max(enemies[e].frostT, r.duration) }
            emit(.beam(from: hero.pos, to: hero.pos + u * r.radius, element: .frost))
        case .swarm: for _ in 0..<(r.count ?? 3) { let w = data.relic("felinar")!; wisps.append(Wisp(id: newID(), pos: hero.pos, life: r.duration, power: w.power * stats.relicScale * boost * 0.8, radius: w.radius, rate: 0.5)) }
        case .web: addZone(hero.pos + Vec2.fromAngle(hero.facing) * 1.5, radius: r.radius, life: r.duration, dps: p, hostile: false, kind: .frost)
        case .refresh: hero.potionCD = 0; for k in 0..<3 where k != slot { hero.relicCD[k] = max(0, hero.relicCD[k] - r.power) }
        case .thorns: hero.thornsT = r.duration; hero.thorns = r.power * boost
        }
    }

    // MARK: Zone de avertizare
    @discardableResult
    func telegraph(_ s: TelegraphShape, at p: Vec2, angle: Double = 0, windup: Double, damage: Double, owner: Int?, hazard: HazardKind? = nil, element: Element = .physical, big: Bool = false, harmless: Bool = false, peaceful: Bool = false) -> Int {
        let id = newID()
        telegraphs.append(Telegraph(id: id, owner: owner, shape: s, pos: p, angle: angle, duration: windup, damage: damage, hazard: hazard, element: element, big: big, harmless: harmless, peaceful: peaceful))
        emit(.telegraph(id: id, big: big))
        return id
    }
    func cancel(_ e: Int) { let id = enemies[e].id; telegraphs.removeAll { $0.owner == id && !$0.big }; beams.removeAll { $0.owner == id } }

    func updateTelegraphs(_ dt: Double, ally: Double) {
        var i = 0
        while i < telegraphs.count {
            telegraphs[i].t += telegraphs[i].hitsEnemies ? ally : dt
            let t = telegraphs[i]
            if !t.warned && !t.peaceful && !t.hitsEnemies && t.duration - t.t < tuning.hapticLead && t.contains(hero.pos, radius: 0.3) { telegraphs[i].warned = true; emit(.warn) }
            guard t.t >= t.duration else { i += 1; continue }
            telegraphs.remove(at: i)
            let src = t.owner.flatMap { o in enemies.first { $0.id == o } }
            if !t.harmless {
                if let a = self.ally, a.alive, t.contains(a.pos, radius: 0.3) { hurtAlly(t.damage) }
                if t.wild { for e in enemies.indices where enemies[e].targetable && enemies[e].state != .asleep && !enemies[e].flying && t.contains(enemies[e].pos, radius: enemies[e].radius) { hurt(e, t.damage * data.rules.modes.wildShare, .dot, element: t.element, wild: true) } }
                if t.contains(hero.pos, radius: data.progression.hero.radius) { damageHero(t.damage * (1 - ((src?.weakT ?? 0) > 0 ? src!.weak : 0)), from: t.pos, source: t.owner) }
                switch t.shape {
                case .circle(let r): emit(.explosion(pos: t.pos, radius: r, element: t.element))
                case .cone(let r, let a): emit(.shockwave(pos: t.pos + Vec2.fromAngle(t.angle) * (r * 0.5), radius: r * a * 0.3, element: t.element))
                case .rect(let l, _): emit(.beam(from: t.pos, to: t.pos + Vec2.fromAngle(t.angle) * l, element: t.element))
                }
            }
            if t.hitsEnemies, case .circle(let r) = t.shape {
                emit(.explosion(pos: t.pos, radius: r, element: t.element))
                for e in enemies.indices where enemies[e].targetable && enemies[e].pos.distance(t.pos) < r + enemies[e].radius { hurt(e, t.damage, .relic, element: t.element, knock: (enemies[e].pos - t.pos).normalized * 3) }
                breakThings(around: t.pos, radius: r)
            }
            if let h = t.hazard, case .circle(let r) = t.shape {
                if t.hitsEnemies { addZone(t.pos, radius: r * 0.9, life: data.relic("samanta")?.duration ?? 4, dps: t.damage * 0.35, hostile: false, kind: h) }
                else { addZone(t.pos, radius: r, life: data.rules.combat.hazardLife, dps: t.damage * data.rules.combat.hazardDamage, hostile: true, kind: h) }
            }
        }
    }
    func updateBeams(_ dt: Double) {
        // lovitura poate ucide stăpânul (spini) și odată cu el dispar toate razele lui: indicii se verifică din nou
        for i in beams.indices.reversed() where i < beams.count {
            guard let o = enemies.first(where: { $0.id == beams[i].owner }), o.alive else { beams.remove(at: i); continue }
            beams[i].t -= dt; beams[i].angle += beams[i].rate * dt; beams[i].pos = o.pos; beams[i].tick -= dt
            let b = beams[i], d = hero.pos - o.pos, u = Vec2.fromAngle(b.angle), f = d.dot(u)
            if b.t <= 0 { beams.remove(at: i) } else if b.tick <= 0, f > 0, f < b.length, abs(d.dot(u.perpendicular)) < b.width / 2 + 0.2, dungeon.clear(o.pos, hero.pos, shots: true) {
                beams[i].tick = 0.4; damageHero(b.damage, from: o.pos, source: o.id)
            }
        }
    }

    // MARK: Proiectile, zone, licurici aliați
    func fire(from p: Vec2, angle: Double, speed: Double, damage: Double, owner: Int?, element: Element = .physical, homing: Double = 0, radius: Double = 0.2, hook: Bool = false) {
        let u = Vec2.fromAngle(angle)
        projectiles.append(Projectile(id: newID(), pos: p + u * 0.4, vel: u * (speed * tuning.projectileSpeed), radius: radius, damage: damage, hostile: true, life: 3.2 / tuning.projectileSpeed, pierce: 0, element: element, homing: homing, owner: owner, hook: hook))
    }
    func updateProjectiles(_ full: Double, hostile: Double) {
        var i = 0
        outer: while i < projectiles.count {
            let dt = projectiles[i].hostile ? hostile : full
            projectiles[i].life -= dt
            if projectiles[i].homing > 0 {
                let q = projectiles[i]
                let aim = q.hostile || q.returning ? hero.pos : enemies.filter { $0.targetable && $0.state != .asleep && !q.hits.contains($0.id) && $0.pos.distance(q.pos) < data.rules.combat.homingRange && abs(angleDelta(q.vel.angle, ($0.pos - q.pos).angle)) < 1.3 }.min { $0.pos.distance(q.pos) < $1.pos.distance(q.pos) }?.pos
                let want = aim.map { ($0 - q.pos).angle } ?? q.vel.angle
                let a = projectiles[i].vel.angle, k = angleDelta(a, want)
                projectiles[i].vel = projectiles[i].vel.rotated(clamp(k, -projectiles[i].homing * dt, projectiles[i].homing * dt))
            }
            projectiles[i].pos += projectiles[i].vel * dt
            let p = projectiles[i]
            if p.returning, p.pos.distance(hero.pos) < 0.6 { projectiles.remove(at: i); continue }
            if p.life <= 0 || dungeon[p.pos.tile].blocksShots {
                if turnBack(i) { i += 1; continue }
                if !p.hostile { breakThings(around: p.pos, radius: 0.45); if let b = stats.rangedFX[.blastArrow], !p.wisp { arrowBlast(p, b) } }
                projectiles.remove(at: i); continue
            }
            if p.hostile {
                if hero.alive, hero.reflectT > 0, p.pos.distance(hero.pos) < 1.1 { projectiles[i].hostile = false; projectiles[i].vel = p.vel * -1.3; projectiles[i].damage = max(p.damage, hero.reflectPower); projectiles[i].life = 2; projectiles[i].homing = 0; projectiles[i].owner = nil; projectiles[i].wisp = true; emit(.blocked(pos: p.pos)); i += 1; continue }
                if hero.alive, p.pos.distance(hero.pos) < p.radius + 0.32 { nearMiss(); if hero.invulnerable <= 0 { let w = enemies.first { $0.id == p.owner }; damageHero(p.damage * (1 - ((w?.weakT ?? 0) > 0 ? w!.weak : 0)), from: p.pos, source: p.owner); if p.element == .frost { hero.slowT = 1.2 }; if p.hook, hero.alive, let w { yank(toward: w.pos, max(0, w.pos.distance(hero.pos) - 1.2)) }; projectiles.remove(at: i); continue } }
                if let a = ally, a.alive, p.pos.distance(a.pos) < p.radius + 0.35 { hurtAlly(p.damage); projectiles.remove(at: i); continue }
            } else {
                for e in enemies.indices where enemies[e].targetable && !p.hits.contains(enemies[e].id) && enemies[e].pos.distance(p.pos) < p.radius + enemies[e].radius {
                    hurt(e, p.damage, p.wisp ? .relic : .ranged, element: p.element, knock: p.vel.normalized * (p.wisp ? 0.5 : loadout.ranged.definition(data).knock ?? 2))
                    projectiles[i].hits.insert(enemies[e].id)
                    if !p.wisp, let b = stats.rangedFX[.blastArrow] { arrowBlast(p, b) }
                    if projectiles[i].hits.count > p.pierce, p.wisp || stats.rangedFX[.boomerang] == nil { projectiles.remove(at: i); continue outer }
                }
                if let c = props.firstIndex(where: { $0.kind == .crate && !$0.used && $0.pos.distance(p.pos) < 0.55 }) { breakCrate(c); projectiles.remove(at: i); continue }
            }
            i += 1
        }
    }
    /// Trage eroul într-o direcție, o clipă; nu trece prin pereți.
    func yank(toward p: Vec2, _ d: Double) { hero.yankT = data.rules.modes.yankTime; hero.yankDir = (p - hero.pos).normalized * (min(d, data.rules.modes.yankSpeed * 0.3) / data.rules.modes.yankTime); hero.rollT = -1 }
    /// Săgețile care se întorc: o singură dată, pot lovi din nou aceleași ținte.
    private func turnBack(_ i: Int) -> Bool {
        let p = projectiles[i]
        guard !p.hostile, !p.wisp, !p.returning, stats.rangedFX[.boomerang] != nil else { return false }
        projectiles[i].returning = true; projectiles[i].hits = []; projectiles[i].life = 1.6; projectiles[i].homing = 14; projectiles[i].pierce = 99
        projectiles[i].pos = p.pos - p.vel.normalized * 0.35; projectiles[i].vel = (hero.pos - p.pos).normalized * p.vel.length
        return true
    }
    private func arrowBlast(_ p: Projectile, _ k: Double) {
        let r = data.rules.combat.blastArrowRadius
        emit(.explosion(pos: p.pos, radius: r, element: .fire))
        for e in enemies.indices where enemies[e].targetable && !p.hits.contains(enemies[e].id) && enemies[e].pos.distance(p.pos) < r + enemies[e].radius { hurt(e, p.damage * k, .relic, element: .fire) }
    }
    func addZone(_ p: Vec2, radius: Double, life: Double, dps: Double, hostile: Bool, kind: HazardKind) {
        if zones.count > 48 { zones.removeFirst() }
        zones.append(GroundZone(id: newID(), pos: p, radius: radius, life: life, maxLife: life, dps: dps, hostile: hostile, kind: kind))
    }
    func updateZones(_ dt: Double) {
        for i in zones.indices.reversed() {
            zones[i].life -= dt; zones[i].tick -= dt
            if zones[i].tick <= 0 {
                zones[i].tick = 0.5
                let z = zones[i]
                if z.kind == .heal { if hero.alive, hero.pos.distance(z.pos) < z.radius, hero.hp < stats.maxHP { let a = stats.maxHP * z.dps * 0.5; hero.hp = min(stats.maxHP, hero.hp + a); emit(.heal(pos: hero.pos, amount: a, hero: true)) } }
                else if z.hostile { if hero.pos.distance(z.pos) < z.radius { if z.kind == .frost { hero.slowT = 0.8 }; damageHero(z.dps * 0.5, from: z.pos) } }
                else { for e in enemies.indices where enemies[e].targetable && enemies[e].pos.distance(z.pos) < z.radius + enemies[e].radius { if z.kind == .frost { enemies[e].frostT = max(enemies[e].frostT, 0.8) }; hurt(e, z.dps * 0.5, .dot, element: z.kind == .frost ? .frost : z.kind == .poison ? .poison : .fire) } }
            }
            if zones[i].life <= 0 { zones.remove(at: i) }
        }
    }
    func updateWisps(_ dt: Double) {
        for i in wisps.indices.reversed() {
            wisps[i].life -= dt; wisps[i].cd -= dt
            let want = hero.pos + Vec2.fromAngle(time * 1.6 + Double(i) * 2) * 1.2, r = wisps[i]
            if !r.totem { wisps[i].pos = wisps[i].pos.lerp(want, min(1, dt * 5)) }
            if wisps[i].cd <= 0, let t = enemies.indices.filter({ enemies[$0].targetable && enemies[$0].pos.distance(wisps[i].pos) < r.radius && enemies[$0].state != .asleep }).min(by: { enemies[$0].pos.distance(wisps[i].pos) < enemies[$1].pos.distance(wisps[i].pos) }), dungeon.clear(wisps[i].pos, enemies[t].pos, shots: true) {
                wisps[i].cd = r.rate
                let u = (enemies[t].pos - wisps[i].pos).normalized
                projectiles.append(Projectile(id: newID(), pos: wisps[i].pos, vel: u * 12, radius: 0.18, damage: r.power, hostile: false, life: 1, pierce: 0, element: r.totem ? .fire : .light, owner: nil, wisp: true))
            }
            if wisps[i].life <= 0 { wisps.remove(at: i) }
        }
    }

    // MARK: Obiecte din nivel
    func breakThings(around p: Vec2, radius: Double) {
        for c in props.indices where props[c].kind == .crate && !props[c].used && props[c].pos.distance(p) < radius + 0.4 { breakCrate(c) }
        for c in props.indices where props[c].kind == .runestone && props[c].pos.distance(p) < radius + 0.5 { strikeStone(c) }
        let r = Int(radius.rounded(.up)) + 1, t = p.tile
        for y in (t.y - r)...(t.y + r) { for x in (t.x - r)...(t.x + r) where dungeon[x, y] == .cracked && IPoint(x, y).center.distance(p) < radius + 0.75 { breakWall(IPoint(x, y)) } }
    }
    private func breakWall(_ p: IPoint) {
        guard dungeon[p] == .cracked else { return }
        dungeon[p] = .floor; emit(.wallBroken(pos: p.center)); flow = []
        for v in IPoint.dirs { breakWall(p + v) }
    }
    func breakCrate(_ c: Int) {
        props[c].used = true; emit(.crateBroken(pos: props[c].pos))
        let w = data.rules.world
        if rng.chance(w.crateCoinChance) { drop(.coin(loot.coins(w.crateCoins * diff.coins)), props[c].pos) }
        if rng.chance(w.crateArrowChance) { drop(.arrows(2 + rng.int(3)), props[c].pos) }
        if !rules.contains(.faraInimi), rng.chance(w.crateHeartChance) { drop(.heart, props[c].pos) }
    }
    func openChest(_ c: Int) {
        props[c].used = true
        if props[c].kind == .ancient { for x in data.secrets.items where x.rule == .vault { grant(x) }; dropCoins(props[c].pos, data.rules.world.secretCoins * diff.coins); emit(.chestOpened(pos: props[c].pos, rarity: .unic)); return }
        let secret = props[c].kind == .secretChest, camp = props[c].kind == .campChest, p = props[c].pos
        dropCoins(p, (secret ? data.rules.world.secretCoins : data.rules.world.chestCoins) * diff.coins * (1 + data.threat.coinsPerThreat * Double(mission.threat - 1)) * mission.bonus(data).coins)
        var best: Rarity?
        if !camp || rng.chance(0.5) { let it = loot.item(minRarity: secret ? .rar : .comun); best = it.rarity; drop(.item(it), p) }
        if rng.chance(data.progression.loot.relicChance * (secret ? 2 : 1)) { dropRelic(p) }
        drop(.arrows(data.rules.world.chestArrows), p)
        emit(.chestOpened(pos: p, rarity: best))
    }
    func dropRelic(_ p: Vec2) {
        let missing = data.relics.map(\.id).filter { !ownedRelics.contains($0) && !earned.relics.contains($0) }
        if missing.isEmpty { dropCoins(p, Double(data.progression.economy.duplicateRelicCoins)) } else { drop(.relic(rng.pick(missing)), p) }
    }
    func setGate(open: Bool) {
        guard let b = dungeon.rooms.first(where: { $0.kind == "boss" }) else { return }
        if open, gateTiles.isEmpty, !dungeon.tiles.contains(.gate) { return }
        for y in (b.y - 1)...(b.y + b.h) { for x in (b.x - 1)...(b.x + b.w) {
            let p = IPoint(x, y)
            if open && dungeon[p] == .gate { dungeon[p] = .floor; gateTiles.insert(p) }
            if !open && gateTiles.contains(p) { dungeon[p] = .gate }
        } }
        flow = []
        if let g = gateTiles.first { emit(open ? .gateOpened(pos: g.center) : .gateClosed(pos: g.center)) }
    }
    func updateProps(_ dt: Double, _ input: Input) {
        nearby = nil; hearthGuarded = false
        var bd = 1.9
        for i in props.indices {
            let d = props[i].pos.distance(hero.pos)
            switch props[i].kind {
            case .chest, .secretChest, .campChest, .ancient:
                if props[i].used { props[i].t += dt } else if d < 1.15 && hero.alive { openChest(i) }
            case .hearth:
                guard mode != .camp else { props[i].used = true; if d < bd && hero.alive { bd = d; nearby = props[i] }; continue }
                if props[i].used { props[i].t += dt; continue }
                let room = props[i].room
                if mission.kind == .escorta, mode == .mission, props[i].pos.distance(allyGoal) < 0.5 { continue } // pe aceasta o aprinde ucenicul
                let guarded = mode == .mission && mission.kind != .labirint && enemies.contains { $0.room == room && $0.alive && $0.boss == nil }
                if d < 2.3 && guarded { hearthGuarded = true }
                if d < 2.3 && !guarded && hero.alive && (mode != .tutorial || tutorial == .hearth) {
                    props[i].t += dt
                    if props[i].t >= 0.9 {
                        props[i].used = true; props[i].t = 0; hearthsLit += 1; checkpoint = hero.pos; lastStand = true
                        hero.hp = min(stats.maxHP, hero.hp + stats.maxHP * data.rules.world.hearthHeal * (rules.contains(.faraInimi) ? 0.5 : 1)); hero.arrows = min(stats.maxArrows, hero.arrows + data.rules.world.hearthArrows)
                        emit(.hearthLit(pos: props[i].pos, count: hearthsLit)); secretHearth()
                        if mode == .mission, mission.kind != .escorta, hearthsLit == props.filter({ $0.kind == .hearth }).count { setGate(open: true) }
                    }
                } else { props[i].t = max(0, props[i].t - dt) }
            case .runestone: props[i].t += dt
            case .blacksmith, .merchant, .map, .exit, .stela:
                if d < bd && hero.alive { bd = d; nearby = props[i] }
            default: break
            }
        }
        if input.interact, let n = nearby {
            emit(.interact(n.kind))
            if n.kind == .exit && outcome == .running { finishMission() }
        }
    }
    func finishMission() { secretFinish(); collectRemaining(); outcome = .victory; emit(.missionComplete) }
    /// Încheie misiunea prin abandon: prada adunată rămâne.
    public func abandon() { guard outcome == .running else { return }; collectRemaining(); outcome = .defeat }

    func removeDead() {
        enemies.removeAll { !$0.alive }
        if clearHostiles { clearHostiles = false; telegraphs.removeAll(); pulses.removeAll(); traps.removeAll(); beams.removeAll(); projectiles.removeAll { $0.hostile }; zones.removeAll { $0.hostile } }
    }
}
