import Foundation

extension GameSim {
    // MARK: Arena ceasului
    /// Pe ceas eroul țintește și atacă singur; jucătorul se mișcă și alege momentul acțiunii.
    func automatic(_ i: Input) -> Input {
        var i = i
        i.attack = false; i.shoot = false
        if hero.hp < stats.maxHP * data.watch.autoPotion && hero.potionCD <= 0 { i.potion = true } // un singur buton: poțiunea se bea singură
        // cât ții degetul și mergi, eroul nu lovește: ori te miști, ori ataci
        guard i.move.length < 0.05, i.moveTarget == nil, !i.roll, hero.alive, strikesAlone, let t = autoTarget(9) else { return i }
        let to = enemies[t].pos - hero.pos, d = to.length - enemies[t].radius
        if d < (loadout.melee.definition(data).range ?? 1.7) * 0.95 {
            if !hero.swinging { hero.facing = to.angle }
            i.attack = true
        } else if d < tuning.stepIn, dungeon.bodyClear(hero.pos, enemies[t].pos, radius: 0.34), !dangerous(hero.pos + to.normalized * 0.7) {
            i.move = to.normalized // pasul care lipsește până la țintă
        } else if hero.arrows > 0 {
            if hero.shootCD <= 0 { hero.facing = to.angle }
            i.shoot = true
        }
        return i
    }
    /// Ținta potrivită: aproape, rănită, sau cea care îi ajută pe ceilalți; nu sare de la una la alta.
    func autoTarget(_ range: Double) -> Int? {
        let w = data.watch; var best: Int?, score = Double.infinity
        for e in enemies.indices where enemies[e].targetable && enemies[e].invulnerable <= 0 && enemies[e].state != .asleep {
            let x = enemies[e], l = x.pos.distance(hero.pos) - x.radius
            guard l < range, dungeon.clear(hero.pos, x.pos, shots: true) else { continue }
            var s = l - w.aimHurt * (1 - x.hp / x.maxHP)
            switch x.def.behavior { case .shaman, .summoner, .cocoon, .warder: s -= w.aimHelper; default: break }
            if x.id == focusID { s -= w.aimKeep }
            if s < score { score = s; best = e }
        }
        focusID = best.map { enemies[$0].id }; return best
    }
    /// E anunțată o lovitură în locul acesta?
    func dangerous(_ p: Vec2) -> Bool {
        telegraphs.contains { !$0.harmless && !$0.peaceful && !$0.hitsEnemies && $0.contains(p, radius: 0.35) } || zones.contains { $0.hostile && $0.pos.distance(p) < $0.radius + 0.2 }
    }
    public var arenaProgress: Double { min(1, Double(wave) / Double(max(1, brief.waves.count))) }
    public var arenaTimeLeft: Double { max(0, brief.most - earlier - time) }

    func updateArena(_ dt: Double) {
        guard outcome == .running, hero.alive else { return }
        let w = data.watch, b = brief, clock = earlier + time, late = clock > b.most - 12
        arrowRegen += dt
        if arrowRegen > 2 { arrowRegen = 0; hero.arrows = min(stats.maxArrows, hero.arrows + 1) }
        let living = enemies.filter(\.alive).count
        if waveLeft > 0 && living < w.maxEnemies && late { waveLeft = 0 }
        if let boss = b.boss {
            // bossul apare o dată, departe de erou
            if goalTotal == 0 {
                goalTotal = 1; wave = 1
                var best = dungeon.start; for p in spots() where p.distance(hero.pos) > best.distance(hero.pos) { best = p }
                spawnBoss(at: best, room: 0, id: boss)
                if let k = enemies.firstIndex(where: { $0.id == bossID }) { if mission.kind != .adancul { enemies[k].maxHP *= data.outings.bossHP }; enemies[k].hp = enemies[k].maxHP * b.bossLeft }
            } else if living == 0, !enemies.contains(where: { $0.id == bossID && $0.alive }) { close(dt) }
            return
        }
        if waveLeft > 0 {
            waveRest -= dt
            if waveRest <= 0 && living < w.maxEnemies { spawnArenaEnemy(); waveLeft -= 1; waveRest = 0.7 }
        } else if living == 0 {
            // arena nu se termină înainte de durata minimă: mai vin valuri
            if (wave >= b.waves.count && clock >= b.least) || late { close(dt) } else {
                waveRest -= dt
                if waveRest <= 0 { waveLeft = b.waves[min(wave, b.waves.count - 1)]; wave += 1; waveRest = 0.2; emit(.wave(wave)); hero.hp = min(stats.maxHP, hero.hp + stats.maxHP * data.rules.world.arenaHeal) }
            }
            if waveLeft == 0 && waveRest < -0.5 { waveRest = w.restBetweenWaves }
        }
        // limita de timp: arena se încheie cu bine, prada rămâne
        if clock >= b.most && outcome == .running { finishMission() }
    }
    /// Sfârșitul camerei: prada promisă, o clipă de liniște, apoi victoria.
    private func close(_ dt: Double) {
        if finishT == 0 {
            finishT = 1.6
            if mission.kind != .adancul {
                if rng.chance(brief.item) { drop(.item(loot.item()), hero.pos + Vec2(0.8, 0)) }
                if brief.coins > 0 { let n = brief.coins * growth.squareRoot(); for k in 0..<4 { drop(.coin(max(1, Int(n / 4))), hero.pos + Vec2.fromAngle(Double(k) * .pi / 2) * 0.9) } }
                if brief.item > 0, rng.chance(data.rules.world.arenaRelicChance) { dropRelic(hero.pos + Vec2(0, 0.8)) }
            }
        }
        finishT -= dt; if finishT <= 0 { finishMission() }
    }
    private func spots() -> [Vec2] {
        var o: [Vec2] = []
        for y in 2..<(dungeon.height - 2) { for x in 2..<(dungeon.width - 2) where dungeon[x, y].walkable && dungeon[x, y] != .light { o.append(IPoint(x, y).center) } }
        return o
    }
    private func spawnArenaEnemy() {
        var best = dungeon.start, score = -1.0
        for _ in 0..<12 {
            let p = Vec2(rng.range(2, Double(dungeon.width) - 2), rng.range(2, Double(dungeon.height) - 2))
            if dungeon.walkable(p), dungeon[p.tile] != .light { let s = min(p.distance(hero.pos), 6) + rng.unit(); if s > score { score = s; best = p.tile.center } }
        }
        let last = wave >= brief.waves.count && waveLeft <= brief.elites
        spawn(rng.pick(weighted: brief.pool ?? mission.enemies(data)), at: best, room: 0, elite: last ? rng.pick(data.elites) : nil, asleep: false)
    }

    // MARK: Tutorial
    func updateTutorial(_ dt: Double) {
        let was = tutorial
        switch tutorial {
        case .move: if hero.pos.x > 9.5 { tutorial = .attack; for i in enemies.indices where enemies[i].pos.x < 20 { enemies[i].state = .chase; enemies[i].cooldown = 2.5 } }
        case .attack: if !enemies.contains(where: { $0.pos.x < 25 && $0.room == 0 && $0.alive }) { tutorial = .roll; tutorialT = 0 }
        case .roll:
            waveRest -= dt
            if waveRest <= 0 && hero.pos.x > 16 { waveRest = 1.6; telegraph(.rect(length: 6, width: 1.6), at: Vec2(21.5, 1.5), angle: .pi / 2, windup: 1.0, damage: 12, owner: nil, element: .fire) }
            if tutorialT > 0 && hero.pos.x > 18 { tutorial = .bow; tutorialT = 0; hero.arrows = max(hero.arrows, data.rules.world.tutorialArrows) }
        case .bow:
            if hero.arrows == 0 { hero.arrows = data.rules.world.tutorialArrows } // fără săgeți nu s-ar putea trece mai departe
            if !enemies.contains(where: { $0.pos.x > 30 && $0.alive }) {
                tutorial = .potion; tutorialT = 0
                for y in 0..<dungeon.height { for x in 0..<dungeon.width where dungeon[x, y] == .liquid && (y == 4 || y == 5) { dungeon[x, y] = .plank } }
                hero.hp = min(hero.hp, stats.maxHP * 0.45); hero.potionCD = 0; hero.healLeft = 0; hero.lastHurt = 0
                emit(.gateOpened(pos: Vec2(27.5, 4.5)))
            }
        case .potion: if tutorialT > 0 { tutorial = .relic; tutorialT = 0
            loadout.relics = ["samanta", loadout.relics.count > 1 ? loadout.relics[1] : nil, nil]; hero.relicCD[0] = 0
            for k in 0..<3 { let e = spawn("muced", at: Vec2(38.5, 2.5 + Double(k) * 1.4), room: 1, elite: nil, asleep: true); enemies[e].hp = data.rules.world.tutorialEnemyHP; enemies[e].maxHP = data.rules.world.tutorialEnemyHP } }
        case .relic:
            if hero.pos.x > 32 { for i in enemies.indices where enemies[i].state == .asleep { enemies[i].state = .chase; enemies[i].cooldown = 1.5 } }
            if tutorialT > 0 && !enemies.contains(where: \.alive) { tutorial = .hearth; tutorialT = 0 }
            else if tutorialT == 0 && !enemies.contains(where: \.alive) { // i-a învins fără relicvă: mai vine un val
                for k in 0..<2 { let e = spawn("muced", at: Vec2(40.5, 3 + Double(k) * 1.6), room: 1, elite: nil, asleep: false); enemies[e].hp = data.rules.world.tutorialEnemyHP; enemies[e].maxHP = data.rules.world.tutorialEnemyHP } }
        case .hearth: if hearthsLit > 0 { tutorial = .done; finishT = 2.2; reward(.coins(data.rules.world.tutorialCoins)) }
        case .done: finishT -= dt; if finishT <= 0 && outcome == .running { finishMission() }
        }
        if tutorial != was { emit(.tutorial(tutorial)) }
    }
}
