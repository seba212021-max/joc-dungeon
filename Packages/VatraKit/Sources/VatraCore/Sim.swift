import Foundation

/// Simularea jocului, fără nicio dependență de interfață. Aceeași clasă rulează misiunile, tabăra, tutorialul și arenele ceasului.
public final class GameSim {
    public let data: GameData, mode: SimMode, mission: MissionConfig, tuning: SimTuning
    public internal(set) var dungeon: Dungeon
    public internal(set) var loadout: Loadout, stats: HeroStats
    public var hero = Hero()
    public internal(set) var enemies: [Enemy] = [], projectiles: [Projectile] = [], telegraphs: [Telegraph] = [], zones: [GroundZone] = []
    public internal(set) var pickups: [Pickup] = [], wisps: [Wisp] = [], props: [Prop] = [], beams: [SweepBeam] = []
    public internal(set) var time = 0.0, lives: Int, kills = 0, outcome = Outcome.running, hearthsLit = 0
    public internal(set) var bossID: Int?, bossActive = false, nearby: Prop?, hearthGuarded = false
    public internal(set) var tutorial = TutorialStep.move, wave = 0
    /// Regulile arenei de pe ceas.
    public let brief: ArenaBrief
    /// Tutorialul de pe ceas.
    public internal(set) var lesson: Lesson?
    var focusID: Int?
    public internal(set) var rewards: [Reward] = [], earned = (xp: 0, coins: 0, items: [Item](), relics: [String]())
    public var events: [SimEvent] = []
    public var ownedRelics: Set<String> = [], knownCombos: Set<String> = [], knownSecrets: Set<String> = []
    public internal(set) var track = SecretTrack(), echo: Echo?, trail: [(pos: Vec2, facing: Double)] = []
    var trailT = 0.0
    public internal(set) var dummyDamage = 0.0, dummyTime = 0.0
    var rng: SeededRNG, loot: LootRoller, nextID = 1, checkpoint = Vec2.zero
    var preyFlow: [Int] = [], preyFlowT = 0.0
    var flow: [Int] = [], flowT = 0.0, flowTile = IPoint(-1, -1)
    var gateTiles: Set<IPoint> = [], clearHostiles = false
    var waveRest = 0.0, waveLeft = 0, arrowRegen = 0.0, finishT = 0.0, tutorialT = 0.0
    public let rules: Set<GameRule>
    /// „Nu Încă”: o lovitură mortală iertată la fiecare vatră.
    var lastStand = true
    public internal(set) var rising: [(def: String, pos: Vec2, room: Int, t: Double)] = []
    // mecanica zonei și misiunea
    public internal(set) var vents: [Vent] = [], hands: [ClockHand] = [], pulses: [Pulse] = [], traps: [Trap] = []
    public internal(set) var mechT = 0.0, ally: Ally?, goalCount = 0, goalTotal = 0, goalTime = 0.0
    /// Timpul petrecut la etajele de deasupra.
    public internal(set) var earlier = 0.0
    var fallT = 3.0, goalClock = 0.0, restT = 0.0, bossQueue: [String] = [], allyFlow: [Int] = [], allyGoal = Vec2.zero
    let growth: Double // scara inamicilor la puterea misiunii
    let diff: DifficultyDef

    public init(mode: SimMode, mission: MissionConfig, loadout: Loadout, tuning: SimTuning = SimTuning(), campChest: Bool = false, dungeon: Dungeon? = nil, lesson: LessonStep = .move, brief: ArenaBrief? = nil, data: GameData = .shared) {
        self.data = data; self.mode = mode; self.mission = mission; self.loadout = loadout; let b = brief ?? ArenaBrief(for: mission, data); self.brief = b
        var t = tuning; if mode == .arena, b.easy { t.enemyHP *= data.outings.easeHP; t.enemyDamage *= data.outings.easeDamage }; self.tuning = t
        stats = HeroStats(loadout, data); diff = data.difficulty(mission.difficulty)
        growth = Formula.powerScale(mission.power(data), data)
        rng = SeededRNG(seed: mission.seed ^ 0xA5A5); loot = LootRoller(mission: mission, luck: stats.all[.luck] ?? 0, mythic: stats.all[.mythicLuck] ?? 0, seed: mission.seed ^ 0x10_07)
        rules = mission.rules(data)
        lives = rules.contains(.oViata) ? 1 : max(1, data.progression.hero.lives + Int(stats.all[.lives] ?? 0))
        switch mode {
        case .mission: self.dungeon = dungeon ?? Dungeon.generate(mission, data: data)
        case .camp: self.dungeon = Dungeon.fixed("tabara", zone: "tabara", data: data)
        case .tutorial: self.dungeon = Dungeon.fixed("tutorial", zone: "galerii", data: data)
        case .lesson: self.dungeon = Dungeon.fixed("ceas-tutorial", zone: "galerii", data: data)
        case .arena: self.dungeon = Dungeon.fixed("arena\(1 + mission.arena)", zone: mission.zone, seed: UInt64(mission.arena), data: data)
        }
        vents = self.dungeon.vents; hands = self.dungeon.hands
        hero.pos = self.dungeon.start; checkpoint = hero.pos
        hero.hp = stats.maxHP; hero.arrows = data.progression.hero.arrowsStart + Int(stats.all[.arrows] ?? 0)
        hero.facing = .pi / 4
        for o in self.dungeon.objects {
            switch o.kind {
            case .enemy, .elite: if let e = o.enemy { spawn(e, at: o.pos, room: o.room, elite: o.kind == .elite ? rng.pick(data.elites) : nil, asleep: true); if o.target { mark(enemies.count - 1) } } else if mode == .tutorial { spawn("muced", at: o.pos, room: 0, elite: nil, asleep: true); enemies[enemies.count - 1].hp = 20; enemies[enemies.count - 1].maxHP = 20 }
            case .boss: spawnBoss(at: o.pos, room: o.room)
            case .dummy: spawn("manechin", at: o.pos, room: o.room, elite: nil, asleep: false)
            case .start: break
            case .campChest: if campChest { addProp(o) }
            default: addProp(o)
            }
        }
        if mode == .arena { wave = b.fromWave }
        if mode == .lesson { startLesson(lesson) } else { setupMission() }
    }
    /// Însemnat pentru vânătoare: mai rezistent și cu două firi.
    private func mark(_ k: Int) {
        var e = k
        // un cocon ar ecloza singur: ținta trebuie să fie cineva care luptă
        if data.enemy(enemies[k].def.id)?.behavior.still == true { let old = enemies.remove(at: k); let id = data.zone(mission.zone).enemies.keys.sorted().first { data.enemy($0)?.behavior.still != true } ?? "muced"; e = spawn(id, at: old.pos, room: old.room, elite: old.elite, asleep: true); guard e >= 0 else { return } }
        enemies[e].target2 = true; enemies[e].maxHP *= missionDef.hp ?? 1; enemies[e].hp = enemies[e].maxHP; enemies[e].elite2 = rng.pick(data.elites.filter { $0.id != enemies[e].elite?.id })
    }
    private func addProp(_ o: PlacedObject) { props.append(Prop(id: newID(), kind: o.kind, pos: o.pos, room: o.room, tag: o.tag)) }
    func newID() -> Int { nextID += 1; return nextID }
    func emit(_ e: SimEvent) { events.append(e) }
    public func drainEvents() -> [SimEvent] { defer { events.removeAll(keepingCapacity: true) }; return events }
    public func drainRewards() -> [Reward] { defer { rewards.removeAll() }; return rewards }
    /// Schimbă echipamentul fără să repornească scena.
    public func equip(_ l: Loadout) {
        let f = hero.hp / stats.maxHP
        loadout = l; stats = HeroStats(l, data); hero.hp = stats.maxHP * f
        // doar tabăra umple tolba; în misiune schimbarea echipamentului nu dă săgeți
        hero.arrows = min(mode == .camp ? max(hero.arrows, data.rules.world.campArrows) : hero.arrows, stats.maxArrows)
    }

    // MARK: Pas de simulare
    public func step(_ dt: Double, _ input: Input) {
        time += dt
        updateFlow(dt)
        if hero.alive { updateHero(dt, tuning.auto ? automatic(input) : input) } else { updateDead(dt) }
        // timpul încetinit atinge doar dușmanii și atacurile lor
        let slow = (hero.warpT > 0 ? dt * data.rules.combat.warp : dt) * lessonPace
        updateGuards()
        updateEnemies(slow)
        updateMechanic(slow); updatePulses(slow); updateTraps(slow); updateMission(dt)
        updateTelegraphs(slow, ally: dt)
        updateBeams(slow)
        updateProjectiles(dt, hostile: slow)
        updateZones(dt)
        updatePickups(dt)
        updateWisps(dt)
        updateProps(dt, input)
        updateRules(dt); updateSecrets(dt)
        removeDead()
        switch mode {
        case .arena: updateArena(dt)
        case .tutorial: updateTutorial(dt)
        case .lesson: updateLesson(dt)
        case .mission: if finishT > 0 { finishT -= dt }
        case .camp: break
        }
    }

    // MARK: Erou
    func updateHero(_ dt: Double, _ i: Input) {
        let h = data.progression.hero
        hero.rollCD = max(0, hero.rollCD - dt); hero.potionCD = max(0, hero.potionCD - dt); hero.invulnerable = max(0, hero.invulnerable - dt)
        hero.shootCD = max(0, hero.shootCD - dt); hero.hasteT = max(0, hero.hasteT - dt); hero.quiverT = max(0, hero.quiverT - dt); updateStances(dt); hero.slowT = max(0, hero.slowT - dt)
        hero.hurtFlash = max(0, hero.hurtFlash - dt * 4); hero.lastHurt += dt; hero.drawT = max(0, hero.drawT - dt)
        for k in 0..<3 { hero.relicCD[k] = max(0, hero.relicCD[k] - dt) }
        if hero.shieldT > 0 { hero.shieldT -= dt; if hero.shieldT <= 0 { hero.shield = 0 } }
        if hero.healLeft > 0 { let a = min(hero.healLeft, hero.healRate * dt); hero.healLeft -= a; hero.hp = min(stats.maxHP, hero.hp + a) }
        if hero.lastHurt > h.regenDelay, !rules.contains(.faraInimi) { hero.hp = min(stats.maxHP, hero.hp + stats.maxHP * (h.regenPerSecond + (stats.all[.regen] ?? 0)) * dt) }
        if hero.comboTimer > 0 { hero.comboTimer -= dt; if hero.comboTimer <= 0 && !hero.swinging { hero.combo = 0 } }

        var mv = i.move.limited(1)
        if let t = i.moveTarget, mv.length < 0.05 { let d = t - hero.pos; mv = d.length > 0.18 ? d.normalized : .zero }

        // Rostogolire
        if i.roll && !hero.rolling && hero.dashT <= 0 {
            if hero.rollCD <= 0 {
                hero.rollT = 0; hero.rollDir = mv.length > 0.2 ? mv.normalized : Vec2.fromAngle(hero.facing)
                hero.rollCD = stats.rollCooldown; hero.invulnerable = max(hero.invulnerable, h.rollInvulnerable); hero.swingT = -1; hero.dashHit = []
                hero.facing = hero.rollDir.angle
                emit(.roll(pos: hero.pos)); track.rolled = true
                if justInTime() { perfect() }
                if tutorial == .roll { tutorialT = 1 }
            } else { emit(.notReady) }
        }
        if hero.dashT > 0 {
            hero.dashT -= dt
            hero.pos = slide(hero.pos, hero.dashDir * (hero.dashSpeed * dt), h.radius, flying: false)
            for e in enemies.indices where enemies[e].targetable && !hero.dashHit.contains(enemies[e].id) && enemies[e].pos.distance(hero.pos) < enemies[e].radius + 0.9 {
                hero.dashHit.insert(enemies[e].id)
                hurt(e, hero.dashPower, .relic, element: .shadow, knock: hero.dashDir * 2)
            }
            return
        }
        if hero.rolling {
            hero.rollT += dt
            let f = hero.rollT / h.rollTime
            hero.pos = slide(hero.pos, hero.rollDir * (h.rollSpeed * (1 - 0.55 * f) * dt), h.radius, flying: false)
            if let v = stats.all[.rollFire], v > 0, Int(hero.rollT / 0.07) != Int((hero.rollT - dt) / 0.07) {
                addZone(hero.pos, radius: 0.8, life: 2.2, dps: stats.meleeDamage * v, hostile: false, kind: .fire)
            }
            if let v = stats.all[.rollStrike] {
                for e in enemies.indices where enemies[e].targetable && !hero.dashHit.contains(enemies[e].id) && enemies[e].pos.distance(hero.pos) < enemies[e].radius + data.rules.combat.rollReach {
                    hero.dashHit.insert(enemies[e].id); hurt(e, stats.meleeDamage * v, .relic, knock: hero.rollDir * 5, heavy: true)
                }
            }
            if hero.rollT >= h.rollTime { hero.rollT = -1 }
        }

        // Poțiune
        if i.potion {
            if hero.potionCD <= 0 && hero.hp < stats.maxHP - 0.5 {
                hero.potionCD = stats.potionCooldown * (rules.contains(.secetaPotiunii) ? 2 : 1); hero.healLeft = stats.maxHP * min(1, h.potionHeal * (1 + (stats.all[.potionHeal] ?? 0))); hero.healRate = hero.healLeft / h.potionTime
                emit(.potion); track.drank = true
                if let v = stats.all[.potionNova] { burst(hero.pos, data.rules.combat.novaRadius, stats.meleeDamage * v, .fire, knock: 6) }
                if tutorial == .potion { tutorialT = 1 }
            } else { emit(.notReady) }
        }
        if let r = i.relic, r >= 0, r < 3 { useRelic(r) }

        // Atac
        if i.attack && !hero.swinging && !hero.rolling { startSwing(mv) }
        if hero.swinging {
            hero.swingT += dt
            if !hero.swingHit && hero.swingT >= hero.swingDuration * 0.32 { hero.swingHit = true; resolveSwing() }
            if hero.swingT >= hero.swingDuration { hero.swingT = -1; hero.combo = (hero.combo + 1) % 3; hero.comboTimer = h.comboWindow }
        }
        if i.shoot && !hero.swinging && !hero.rolling && hero.shootCD <= 0 { shoot(mv) }

        // Mișcare
        if !hero.rolling {
            var sp = stats.speed * tuning.heroSpeed * (hero.hasteT > 0 ? 1 + hero.haste : 1) * (hero.slowT > 0 ? data.rules.combat.slow : 1)
            if hero.swinging { sp *= data.rules.combat.swingMove } else if hero.drawT > 0 { sp *= data.rules.combat.drawMove }
            sp *= footing(hero.pos)
            // pe gheață eroul își schimbă greu direcția
            hero.vel = hero.vel.lerp(mv * sp, min(1, dt * (dungeon.cover(hero.pos) == 1 ? mechanic.size : 16)))
            if hero.yankT > 0 { hero.yankT -= dt; hero.pos = slide(hero.pos, hero.yankDir * dt, h.radius, flying: false) }
            hero.pos = slide(hero.pos, hero.vel * dt, h.radius, flying: false)
            if mv.length > 0.1 && !hero.swinging && hero.drawT <= 0 { turnHero(mv.angle, dt * 14) }
        }
        pushOutOfCamp()
        // Aură și vârtej
        if let a = stats.all[.aura], a > 0 { hero.auraTick -= dt; if hero.auraTick <= 0 { hero.auraTick = 0.5; for e in enemies.indices where enemies[e].targetable && enemies[e].pos.distance(hero.pos) < data.rules.combat.auraRadius + enemies[e].radius { hurt(e, stats.meleeDamage * a * 0.5, .dot, element: .fire) } } }
        if hero.whirlT > 0 {
            hero.whirlT -= dt; hero.whirlTick -= dt
            if hero.whirlTick <= 0 { hero.whirlTick = 0.35; for e in enemies.indices where enemies[e].targetable && enemies[e].pos.distance(hero.pos) < hero.whirlRadius + enemies[e].radius { hurt(e, hero.whirlPower * data.rules.combat.whirlDamage, .relic, element: .shadow, knock: (enemies[e].pos - hero.pos).normalized * 0.8) } }
        }
    }
    func turnHero(_ a: Double, _ k: Double) { hero.facing += angleDelta(hero.facing, a) * min(1, k) }

    /// Cel mai bun inamic într-o direcție: aproape și în față.
    func aimTarget(_ dir: Double?, range: Double, cone: Double) -> Int? {
        var best: Int?, score = Double.infinity
        for e in enemies.indices where enemies[e].targetable && enemies[e].invulnerable <= 0 && !(enemies[e].boss != nil && enemies[e].state == .asleep) {
            let d = enemies[e].pos - hero.pos, l = d.length - enemies[e].radius
            if l > range || (enemies[e].state == .asleep && l > range * 0.9) { continue }
            let a = dir.map { abs(angleDelta($0, d.angle)) } ?? 0
            if a > cone { continue }
            let s = l + a * 2.2 + (enemies[e].def.behavior == .dummy ? 3 : 0)
            if s < score, dungeon.clear(hero.pos, enemies[e].pos, shots: true) { score = s; best = e }
        }
        return best
    }
    private func aimDirection(_ mv: Vec2, range: Double) -> Double {
        let want = mv.length > 0.25 ? mv.angle : hero.facing
        if let t = aimTarget(want, range: range, cone: 1.1) ?? aimTarget(nil, range: range * 0.75, cone: 9) { return (enemies[t].pos - hero.pos).angle }
        return want
    }

    func startSwing(_ mv: Vec2) {
        let m = loadout.melee.definition(data)
        hero.facing = aimDirection(mv, range: (m.range ?? 1.7) + 0.9)
        hero.swingT = 0; hero.swingHit = false; hero.swingDuration = (hero.combo == 2 ? 1.25 : 1) / (stats.meleeRate * (1 + Double(hero.frenzy) * (stats.meleeFX[.frenzy] ?? 0)))
        payBlood()
        hero.comboTimer = 0
        emit(.swing(combo: hero.combo, style: m.style, angle: hero.facing, range: m.range ?? 1.7, arc: (m.arc ?? 100) * .pi / 180, duration: hero.swingDuration))
    }
    private func resolveSwing() {
        let m = loadout.melee.definition(data), h = data.progression.hero
        let range = m.range ?? 1.7, arc = (m.arc ?? 100) * .pi / 180, fin = hero.combo == 2
        let combo = h.comboDamage[hero.combo] * (fin ? (m.finisher ?? 1) : 1)
        // pas mic înainte, pentru senzația de greutate
        hero.pos = slide(hero.pos, Vec2.fromAngle(hero.facing) * 0.16, h.radius, flying: false)
        for e in enemies.indices where enemies[e].targetable {
            let d = enemies[e].pos - hero.pos
            guard d.length <= range + enemies[e].radius, d.length < 0.6 || abs(angleDelta(hero.facing, d.angle)) <= arc / 2 + 0.15, dungeon.clear(hero.pos, enemies[e].pos, shots: true) else { continue }
            let kb = d.normalized * ((m.knock ?? 3) * (fin ? 1.8 : 1))
            hurt(e, stats.meleeDamage * combo, .melee, knock: kb, heavy: fin)
            if let c = stats.meleeFX[.echo], rng.chance(c) { hurt(e, stats.meleeDamage * combo * data.rules.combat.echoDamage, .melee, element: .light, knock: .zero) }
        }
        if fin, let g = stats.meleeFX[.gravity] {
            for e in enemies.indices where enemies[e].targetable && enemies[e].boss == nil && enemies[e].pos.distance(hero.pos) < range + g + enemies[e].radius && dungeon.clear(hero.pos, enemies[e].pos, shots: true) {
                let d = hero.pos - enemies[e].pos; enemies[e].knock = d.normalized * (max(0, d.length - 1.1) * 7)
            }
            emit(.shockwave(pos: hero.pos, radius: range + g, element: .shadow))
        }
        breakThings(around: hero.pos + Vec2.fromAngle(hero.facing) * (range * 0.55), radius: range * 0.75)
        if fin, let w = stats.meleeFX[.shockwave] { shockwave(hero.pos + Vec2.fromAngle(hero.facing) * 0.8, 2.6, stats.meleeDamage * w) }
    }
    func shockwave(_ p: Vec2, _ r: Double, _ dmg: Double) {
        emit(.shockwave(pos: p, radius: r, element: .light))
        for e in enemies.indices where enemies[e].targetable && enemies[e].pos.distance(p) < r + enemies[e].radius { hurt(e, dmg, .relic, element: .light, knock: (enemies[e].pos - p).normalized * 3) }
    }

    func shoot(_ mv: Vec2) {
        let r = loadout.ranged.definition(data)
        hero.shootCD = 1 / stats.rangedRate
        let ember = stats.rangedFX[.emberShots], lit = ember.map { hero.essence >= $0 } ?? false
        guard hero.arrows > 0 || lit else { emit(.noArrows); hero.shootCD = 0.5; return }
        let a = aimDirection(mv, range: 11)
        hero.facing = a; hero.drawT = 0.22
        if lit { hero.essence -= ember! } else if !rng.chance(stats.rangedFX[.arrowReturn] ?? 0) { hero.arrows -= 1 }
        payBlood()
        let n = (r.count ?? 1) + Int(stats.rangedFX[.multishot] ?? 0)
        let spread = max((r.spread ?? 0), n > (r.count ?? 1) ? 10 + 7 * Double(n) : 0) * .pi / 180
        for k in 0..<n {
            var o = n > 1 ? spread * (Double(k) / Double(n - 1) - 0.5) : 0
            if n == 1 && spread > 0 { o = rng.range(-spread / 2, spread / 2) }
            let dir = Vec2.fromAngle(a + o)
            let boost = hero.quiverT > 0 ? 1 + hero.quiver : 1
            projectiles.append(Projectile(id: newID(), pos: hero.pos + dir * 0.45, vel: dir * (r.projectile ?? 15), radius: 0.16, damage: stats.rangedDamage * boost, hostile: false, life: stats.rangedFX[.boomerang] != nil ? data.rules.combat.boomerangTime : 1.3, pierce: (r.pierce ?? 0) + Int(stats.rangedFX[.pierce] ?? 0), element: lit || r.style == "sling" ? .fire : .physical, homing: stats.rangedFX[.homing] ?? 0, owner: nil))
        }
        emit(.shoot(pos: hero.pos, angle: a, hostile: false))
    }

    /// Rostogolirea a pornit chiar înaintea loviturii?
    private func justInTime() -> Bool {
        let w = tuning.perfectWindow; guard w > 0 else { return false }
        return telegraphs.contains { !$0.harmless && !$0.peaceful && !$0.hitsEnemies && $0.duration - $0.t < w && $0.contains(hero.pos, radius: 0.3) }
            || projectiles.contains { p in let d = hero.pos - p.pos; return p.hostile && d.length < p.vel.length * w * 0.6 && p.vel.normalized.dot(d.normalized) > 0.92 }
    }
    /// Bonusul de pe ceas: dușmanii încetinesc o clipă, iar relicva se încarcă. Niciodată obligatoriu.
    private func perfect() {
        guard hero.warpCD <= 0 else { return }
        let w = data.watch
        hero.warpT = max(w.perfectSlow, stats.all[.timeWarp] ?? 0); hero.warpCD = hero.warpT + w.perfectRest
        for k in 0..<3 { hero.relicCD[k] = max(0, hero.relicCD[k] - w.perfectCharge) }
        gainEssence(w.perfectEssence)
        emit(.perfect(pos: hero.pos))
    }
    /// Rostogolire exact prin pericol: cu efectul potrivit, lumea încetinește.
    func nearMiss() {
        if tuning.perfectWindow > 0, hero.alive, hero.rolling, hero.invulnerable > 0 { perfect(); return }
        if hero.alive, hero.rolling, hero.invulnerable > 0, hero.warpCD <= 0, let v = stats.all[.timeWarp] { hero.warpT = v; hero.warpCD = data.rules.combat.warpCooldown + v; emit(.warp(pos: hero.pos, time: v)) }
    }
    func damageHero(_ raw: Double, from: Vec2, source: Int? = nil) {
        nearMiss()
        guard hero.alive, hero.invulnerable <= 0, hero.dashT <= 0, outcome == .running, finishT <= 0 else { return }
        if let d = stats.all[.dodge], rng.chance(min(0.5, d)) { emit(.dodge(pos: hero.pos)); hero.invulnerable = 0.2; return }
        var dmg = Formula.mitigated(raw * tuning.enemyDamage, reduction: stats.reduction)
        if rules.contains(.sticla) { dmg *= data.rules.modes.glassTaken }
        dmg *= 1 + (stats.all[.taken] ?? 0)
        if mode == .tutorial || mode == .lesson { dmg = min(dmg, max(0, hero.hp - stats.maxHP * data.rules.combat.tutorialMinHP)) }
        if hero.shield > 0 { let a = min(hero.shield, dmg); hero.shield -= a; dmg -= a; if dmg <= 0.01 { emit(.blocked(pos: hero.pos)); hero.invulnerable = 0.15; return } }
        hero.hp -= dmg; hero.lastHurt = 0; hero.hurtFlash = 1; track.untouched = false; hero.invulnerable = data.progression.hero.hurtInvulnerable
        emit(.heroHit(pos: hero.pos, amount: dmg))
        if let s = source, let e = enemies.firstIndex(where: { $0.id == s }), enemies[e].alive {
            let t = (stats.all[.thorns] ?? 0) + (hero.thornsT > 0 ? hero.thorns : 0)
            if t > 0 { hurt(e, dmg * t, .dot, element: .light) }
            for n in enemies[e].natures { guard let l = n.leech else { continue }; enemies[e].hp = min(enemies[e].maxHP, enemies[e].hp + enemies[e].maxHP * l * 0.2); emit(.heal(pos: enemies[e].pos, amount: enemies[e].maxHP * l * 0.2, hero: false)) }
        }
        if hero.hp <= 0, lastStand, (stats.all[.lastStand] ?? 0) > 0 { lastStand = false; hero.hp = stats.maxHP * 0.25; hero.invulnerable = 1.5; emit(.lastStand(pos: hero.pos)) }
        if hero.hp <= 0 { hero.hp = 0; hero.alive = false; hero.deadT = 0; hero.swingT = -1; hero.rollT = -1; emit(.heroDied) }
    }
    /// Stările care țin de felul în care te miști și lovești.
    private func updateStances(_ dt: Double) {
        let R = data.rules.combat
        hero.warpT = max(0, hero.warpT - dt); hero.warpCD = max(0, hero.warpCD - dt); hero.reflectT = max(0, hero.reflectT - dt); hero.ghostT = max(0, hero.ghostT - dt)
        hero.leech = min(data.rules.combat.leechBurst, hero.leech + data.rules.combat.leechPerSecond * dt); hero.rageT = max(0, hero.rageT - dt); hero.thornsT = max(0, hero.thornsT - dt)
        let moving = hero.rolling || hero.vel.length > 1
        hero.momentum = clamp(hero.momentum + (moving ? dt / R.momentumTime : hero.swinging ? -dt * 0.3 : -dt * 1.5), 0, 1)
        hero.still = hero.rolling || hero.vel.length > 0.4 ? 0 : hero.still + dt
        if hero.frenzyT > 0 { hero.frenzyT -= dt; if hero.frenzyT <= 0 { hero.frenzy = 0 } }
        if hero.drumLeft > 0 { hero.drumT -= dt; if hero.drumT <= 0 { hero.drumT = hero.drumStep; hero.drumLeft -= 1; shockwave(hero.pos, hero.drumRadius, hero.drumPower) } }
    }
    /// Prețul runelor de sânge; nu te poate omorî singur.
    private func payBlood() { if let c = stats.all[.bloodCost] { hero.hp = max(min(hero.hp, stats.maxHP * data.rules.combat.bloodFloor), hero.hp - stats.maxHP * c) } }
    /// Explozie a eroului: rănește tot ce e în rază și împinge.
    func burst(_ p: Vec2, _ r: Double, _ dmg: Double, _ el: Element, knock k: Double = 2, except: Int? = nil) {
        emit(.explosion(pos: p, radius: r, element: el))
        for e in enemies.indices where enemies[e].id != except && enemies[e].targetable && enemies[e].pos.distance(p) < r + enemies[e].radius { hurt(e, dmg, .relic, element: el, knock: (enemies[e].pos - p).normalized * k) }
    }
    private func updateDead(_ dt: Double) {
        hero.deadT += dt; hero.vel = .zero
        guard hero.deadT > 1.8, outcome == .running else { return }
        if mode == .arena || lives <= 1 { lives = 0; collectRemaining(); outcome = .defeat; emit(.missionFailed); return }
        lives -= 1
        hero.alive = true; hero.hp = stats.maxHP; hero.pos = checkpoint; hero.invulnerable = 2.5; hero.healLeft = 0
        hero.arrows = max(hero.arrows, data.rules.world.respawnArrows)
        telegraphs.removeAll(); projectiles.removeAll { $0.hostile }; beams.removeAll(); pulses.removeAll(); traps.removeAll(); zones.removeAll { $0.hostile }
        if bossActive, let b = enemies.firstIndex(where: { $0.id == bossID }) {
            // reintrare în arenă: poarta se deschide din nou
            bossActive = false; enemies[b].state = .asleep; enemies[b].pos = dungeon.objects.first { $0.kind == .boss }?.pos ?? enemies[b].pos
            setGate(open: true)
        }
        emit(.respawn(pos: hero.pos))
    }

    // MARK: Mișcare cu coliziuni
    func open(_ p: Vec2, _ flying: Bool) -> Bool { let t = dungeon[p.tile]; return t.walkable || (flying && t == .liquid) }
    /// Locul cortului din tabără (folosit și la desenare).
    public static let campTent = Vec2(13.6, 3.3), campForge = Vec2(7.1, 2.35)
    /// Decorul fix al taberei. Aplicația îl desenează după câte zone sunt terminate; coliziunea rămâne aceeași.
    public enum CampDecor: Sendable { case trophy(Int), lantern(Int), barrel, crate }
    public static let campDecor: [(kind: CampDecor, pos: Vec2, radius: Double)] = [
        (.trophy(0), Vec2(4.6, 1.8), 0.55), (.trophy(1), Vec2(1.8, 4.6), 0.55), (.trophy(2), Vec2(1.8, 7.4), 0.55), (.trophy(3), Vec2(10.6, 1.8), 0.55), (.trophy(4), Vec2(1.8, 11.6), 0.55),
        (.trophy(5), Vec2(1.8, 9.5), 0.5), (.trophy(6), Vec2(17.2, 1.8), 0.5), (.trophy(7), Vec2(18.9, 1.8), 0.5), (.trophy(8), Vec2(20.2, 3.6), 0.5), (.trophy(9), Vec2(20.2, 5.9), 0.5),
        (.lantern(0), Vec2(9.6, 4.9), 0.12), (.lantern(0), Vec2(15.8, 4.8), 0.12), (.lantern(1), Vec2(5.6, 7.4), 0.12), (.lantern(2), Vec2(14.6, 9.4), 0.12), (.lantern(3), Vec2(7.4, 11.2), 0.12), (.lantern(4), Vec2(18.4, 9.8), 0.12),
        (.barrel, Vec2(5.9, 3.5), 0.38), (.crate, Vec2(15.5, 1.6), 0.45), (.barrel, Vec2(20.2, 8.4), 0.38), (.crate, Vec2(3.0, 2.0), 0.45)]
    /// În tabără, oamenii și mobilierul nu pot fi traversați.
    func pushOutOfCamp() {
        guard mode == .camp else { return }
        var solids: [(Vec2, Double)] = [(Self.campTent, 1.35), (Self.campForge, 0.85)] + Self.campDecor.map { ($0.pos, $0.radius) }
        for p in props {
            switch p.kind {
            case .hearth: solids.append((p.pos, 1.0))
            case .blacksmith: solids += [(p.pos, 0.45), (p.pos + Vec2(0.95, 0.75), 0.45)]
            case .merchant: solids += [(p.pos, 0.45), (p.pos + Vec2(-0.9, -1.15), 0.6), (p.pos + Vec2(0.3, -1.15), 0.6)]
            case .map: solids.append((p.pos, 0.6))
            case .campChest: solids.append((p.pos, 0.5))
            default: break
            }
        }
        for (c, r) in solids {
            let d = hero.pos - c, l = d.length, need = r + 0.3
            if l < need { hero.pos = slide(hero.pos, (l > 0.01 ? d * (1 / l) : Vec2(0, 1)) * (need - l), 0.3, flying: false) }
        }
    }
    /// Direcția spre următorul obiectiv (vatră nestinsă, boss sau ieșire), pe drumul cel mai scurt. Nil în luptă.
    public func guidance() -> Vec2? {
        guard mode == .mission, hero.alive, outcome == .running, !bossActive else { return nil }
        if enemies.contains(where: { $0.boss == nil && $0.state != .asleep && $0.pos.distance(hero.pos) < 9 }) { return nil }
        let from = dungeon.flood(from: hero.pos)
        func d(_ p: Vec2) -> Int { let t = p.tile, v = from[t.y * dungeon.width + t.x]; return v < 0 ? .max : v }
        var goals = props.filter { $0.kind == .exit }.map(\.pos)
        if goals.isEmpty {
            // în labirint drumul se caută singur
            switch mission.kind {
            case .labirint: return nil
            case .escorta: goals = [ally.map { $0.pos.distance(hero.pos) > data.rules.modes.allyNear * 0.7 ? $0.pos : allyGoal } ?? allyGoal]
            case .vanatoare: goals = enemies.filter { $0.target2 && $0.alive }.map(\.pos)
            default: goals = props.filter { $0.kind == .hearth && !$0.used }.map(\.pos)
            }
            if goals.isEmpty, mission.kind == .adancul, !mission.isBossFloor, let r = dungeon.rooms.last(where: { $0.onMainPath && $0.kind == "fight" }) { goals = [Vec2(Double(r.x) + Double(r.w) / 2, Double(r.y) + Double(r.h) / 2)] }
        }
        if goals.isEmpty, let b = enemies.first(where: { $0.boss != nil }) { goals = [b.pos] }
        guard let g = goals.min(by: { d($0) < d($1) }), d(g) != .max, d(g) > 3 else { return nil }
        // coboară pe hartă de la obiectiv spre erou și ia cel mai îndepărtat punct, la cel mult trei pași, spre care se poate merge drept
        var c = g.tile
        while true {
            let k = from[c.y * dungeon.width + c.x]
            if k <= 1 || k <= 3 && dungeon.bodyClear(hero.pos, c.center, radius: 0.36) { break }
            guard let n = IPoint.dirs.map({ c + $0 }).filter({ $0.x >= 0 && $0.y >= 0 && $0.x < dungeon.width && $0.y < dungeon.height && from[$0.y * dungeon.width + $0.x] >= 0 }).min(by: { from[$0.y * dungeon.width + $0.x] < from[$1.y * dungeon.width + $1.x] }), from[n.y * dungeon.width + n.x] < k else { return nil }
            c = n
        }
        let v = c.center - hero.pos
        return v.length > 0.3 ? v.normalized : nil
    }
    func slide(_ p: Vec2, _ d: Vec2, _ radius: Double, flying: Bool) -> Vec2 {
        let r = min(radius, 0.45), n = max(1, Int((d.length / 0.3).rounded(.up)))
        var q = p
        let s = d * (1 / Double(n))
        func ok(_ c: Vec2) -> Bool {
            open(Vec2(c.x - r, c.y - r), flying) && open(Vec2(c.x + r, c.y - r), flying) && open(Vec2(c.x - r, c.y + r), flying) && open(Vec2(c.x + r, c.y + r), flying)
        }
        // dacă a ajuns cumva într-un colț, îl scoate spre centrul tile-ului
        if !ok(q), open(q, flying) { q = q.lerp(q.tile.center, 0.25) }
        for _ in 0..<n {
            let a = Vec2(q.x + s.x, q.y); if ok(a) { q = a }
            let b = Vec2(q.x, q.y + s.y); if ok(b) { q = b }
        }
        return q
    }
    private func updateFlow(_ dt: Double) {
        flowT -= dt; preyFlowT -= dt
        if flowT <= 0 && (hero.pos.tile != flowTile || flow.isEmpty) { flowT = 0.25; flowTile = hero.pos.tile; flow = dungeon.flood(from: hero.pos, limit: 24) }
    }
    /// Direcția spre erou: drept dacă are drum liber, altfel pe harta de distanțe.
    func pathDirection(_ p: Vec2, flying: Bool, to prey: (pos: Vec2, vel: Vec2, ally: Bool)) -> Vec2 {
        guard prey.ally else { return pathDirection(p, flying: flying) }
        if flying ? dungeon.clear(p, prey.pos, shots: true) : dungeon.bodyClear(p, prey.pos, radius: 0.42) { return (prey.pos - p).normalized }
        // însoțitorul e mereu aproape de drum: urcă pe harta lui de distanțe
        if preyFlowT <= 0 || preyFlow.isEmpty { preyFlowT = 0.4; preyFlow = dungeon.flood(from: prey.pos, limit: 24) }
        let t = p.tile; guard t.x >= 0, t.y >= 0, t.x < dungeon.width, t.y < dungeon.height else { return .zero }
        var best = preyFlow[t.y * dungeon.width + t.x], dir: IPoint?; if best < 0 { best = .max }
        for v in IPoint.dirs { let n = t + v; if n.x >= 0, n.y >= 0, n.x < dungeon.width, n.y < dungeon.height { let f = preyFlow[n.y * dungeon.width + n.x]; if f >= 0 && f < best { best = f; dir = n } } }
        return dir.map { ($0.center - p).normalized } ?? .zero
    }
    func pathDirection(_ p: Vec2, flying: Bool) -> Vec2 {
        if flying ? dungeon.clear(p, hero.pos, shots: true) : dungeon.bodyClear(p, hero.pos, radius: 0.42) { return (hero.pos - p).normalized }
        let t = p.tile
        guard t.x >= 0, t.y >= 0, t.x < dungeon.width, t.y < dungeon.height, !flow.isEmpty else { return .zero }
        var best = flow[t.y * dungeon.width + t.x], dir: IPoint?
        if best < 0 { best = .max }
        for v in IPoint.dirs { let n = t + v; if n.x >= 0, n.y >= 0, n.x < dungeon.width, n.y < dungeon.height { let f = flow[n.y * dungeon.width + n.x]; if f >= 0 && f < best { best = f; dir = n } } }
        return dir.map { ($0.center - p).normalized } ?? (flying ? (hero.pos - p).normalized : .zero)
    }
}

extension Hero {
    var dashSpeed: Double { 25 }
}
