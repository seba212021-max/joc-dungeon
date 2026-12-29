import Foundation

public struct LessonDef: Codable, Sendable {
    public let repeatAfter: Double, slips: Int, showFor, rest, goalReach: Double
    public let goals: [[Double]]
    public let foeDistance, foeHits, foeSpeed, holdLimit: Double
    public let rolls: Int
    public let strike, strikeRadius, strikeWait, slow, slowHelp, strikeDamage: Double
    public let relic: String, group: Int, waves: [[String]], fightHits: Double
    public let reminderDays: Double, tipAfterFights: Int
}

public enum LessonStep: Int, CaseIterable, Codable, Sendable {
    case move, strike, roll, relic, fight, done
    /// Cel mult șase cuvinte.
    public var text: String {
        switch self {
        case .move: "Ține și trage ca să mergi"
        case .strike: "Ridică degetul. Eroul atacă singur"
        case .roll: "Glisează ca să te ferești"
        case .relic: "Atinge ca să folosești relicva"
        case .fight: ""
        case .done: "Ești gata de luptă!"
        }
    }
}

/// Tutorialul de pe ceas: cinci lecții într-o cameră sigură, fiecare încheiată doar cu gestul corect.
public struct Lesson: Sendable {
    public internal(set) var step: LessonStep
    /// Timpul de la ultimul progres sau de la ultima repetare a animației.
    public internal(set) var t = 0.0
    /// Pauza de bucurie dintre lecții; cât durează, nimic nu amenință.
    public internal(set) var rest = 0.6
    public internal(set) var slips = 0, repeats = 0, count = 0
    public internal(set) var goal: Vec2?
    /// Gestul lecției a fost făcut: degetul ridicat după mers, relicva folosită.
    public internal(set) var used = false
    /// Vine imediat după o lecție reușită (nu la pornire sau reluare).
    public internal(set) var after = false
    var started = false, strike: Int?, holding = 0.0, wave = 0
    public init(_ s: LessonStep) { step = s }
    public func helping(_ d: LessonDef = GameData.shared.lesson) -> Bool { slips >= d.slips }
}

extension GameSim {
    /// Relicva merge abia de la lecția ei; în rest, o atingere greșită nu strică nimic.
    public var allowsRelic: Bool { lesson.map { $0.step.rawValue >= LessonStep.relic.rawValue && $0.rest <= 0 } ?? true }
    public func hasEssence(_ k: Int) -> Bool { k < loadout.relics.count && loadout.relics[k].flatMap { data.relic($0) }.map { hero.essence >= $0.essence } ?? false }
    /// Atacă eroul singur acum? În lecțiile 3 și 4 așteaptă gestul jucătorului.
    var strikesAlone: Bool {
        guard let l = lesson else { return true }
        switch l.step { case .move, .fight, .done: return true; case .roll: return false; case .strike, .relic: return l.used }
    }
    /// În tutorial timpul dușmanilor curge mai încet cât înveți rostogolirea.
    var lessonPace: Double {
        guard let l = lesson, l.step == .roll, l.strike != nil else { return 1 }
        return l.helping(data.lesson) ? data.lesson.slowHelp : data.lesson.slow
    }

    /// Ce gest a făcut degetul; cele greșite aduc mai mult ajutor.
    public func touched(_ g: TouchReader.Gesture) {
        // primul deget ridicat după mers contează și dacă lecția a doua abia începe
        if lesson?.step == .strike, g == .drag { lesson!.used = true }
        guard let l = lesson, l.rest <= 0 else { return }
        let wrong: Bool
        switch l.step {
        case .move: wrong = g != .drag
        case .strike: wrong = g == .tap
        case .roll: wrong = g != .flick && l.strike != nil
        case .relic: wrong = g != .tap && !l.used
        case .fight, .done: wrong = false
        }
        if wrong { slip() }
    }
    private func slip() { lesson!.slips += 1; hint() }
    private func hint() { lesson!.t = 0; lesson!.repeats += 1; emit(.lessonHint(lesson!.step)) }

    func startLesson(_ s: LessonStep) {
        lesson = Lesson(s); loadout.relics = [data.lesson.relic, nil, nil]; hero.arrows = 0
    }
    private func pass() {
        let was = lesson!.step
        telegraphs.removeAll(); projectiles.removeAll()
        emit(.lessonWin(was, pos: hero.pos))
        lesson = Lesson(LessonStep(rawValue: was.rawValue + 1) ?? .done); lesson!.rest = data.lesson.rest; lesson!.after = true
        hero.hp = min(stats.maxHP, hero.hp + stats.maxHP * 0.5)
    }
    /// Un loc liber la distanța dată, cu vedere spre erou; întâi în stânga și în dreapta pe ecran, unde nu îl acoperă nici textul, nici mâna.
    private func spot(_ r: Double, _ k: Int = 0) -> Vec2 {
        let order = [2.36, -0.79, 3.14, -1.57, 1.57, 0.0, -2.36, 0.79]
        for n in 0..<order.count { let p = hero.pos + Vec2.fromAngle(order[(n + k) % order.count]) * r; if dungeon.walkable(p), dungeon.bodyClear(hero.pos, p, radius: 0.4) { return p } }
        return dungeon.start
    }
    @discardableResult private func foe(_ id: String, _ p: Vec2, hits: Double, tame: Bool) -> Int {
        let e = spawn(id, at: p, room: 0, elite: nil, asleep: false)
        enemies[e].hp = stats.meleeDamage * hits; enemies[e].maxHP = enemies[e].hp
        if tame { enemies[e].cooldown = 1e6; enemies[e].speed *= data.lesson.foeSpeed }
        return e
    }

    func updateLesson(_ dt: Double) {
        guard outcome == .running, var l = lesson else { return }
        let d = data.lesson
        // în lupta finală, un dușman care stă departe primește și săgeți dacă trece prea mult; altfel, cine stă pe loc ar rămâne aici
        hero.arrows = l.step == .fight && l.t > d.repeatAfter * 1.6 ? 5 : 0
        if l.rest > 0 { l.rest -= dt; lesson = l; if l.rest > 0 { return } }
        if !l.started {
            lesson!.started = true; emit(.lesson(l.step))
            switch l.step {
            case .move: lesson!.goal = goal(0)
            case .strike: foe("muced", spot(d.foeDistance), hits: d.foeHits, tame: true)
            case .roll: foe("muced", spot(2.7), hits: 99, tame: true)
            case .relic:
                hero.essence = data.progression.hero.essenceMax; hero.relicCD = [0, 0, 0]
                let hp = (data.relic(d.relic)?.power ?? 40) * stats.relicScale * 0.8
                for k in 0..<d.group { let e = foe("muced", spot(3.4, k), hits: 1, tame: true); enemies[e].hp = hp; enemies[e].maxHP = hp }
            case .fight, .done: break
            }
            return
        }
        lesson!.t += dt
        if l.t >= d.repeatAfter, !l.used, l.step != .fight, l.step != .done { hint() }
        switch l.step {
        case .move:
            if let g = l.goal, hero.pos.distance(g) < d.goalReach {
                if l.count + 1 >= d.goals.count { pass() } else { lesson!.count += 1; lesson!.t = 0; lesson!.goal = goal(l.count + 1); emit(.goal(l.count + 1, d.goals.count)) }
            }
        case .strike:
            guard let e = enemies.first(where: \.alive) else { pass(); return }
            // stă lângă el cu degetul apăsat: îi amintim să-l ridice
            let near = hero.pos.distance(e.pos) < tuning.stepIn && hero.vel.length > 0.4
            lesson!.holding = near ? l.holding + dt : 0
            if lesson!.holding > d.holdLimit { lesson!.holding = 0; slip() }
        case .roll: updateStrike(l, d)
        case .relic:
            if !l.used { hero.essence = data.progression.hero.essenceMax; hero.relicCD = [0, 0, 0] }
            if !enemies.contains(where: \.alive) { pass() }
        case .fight:
            let left = enemies.filter(\.alive).count; if left != l.count { lesson!.count = left; lesson!.t = 0 }
            guard !enemies.contains(where: \.alive) else { return }
            if l.wave < d.waves.count {
                lesson!.wave += 1
                for (k, id) in d.waves[l.wave].enumerated() { let e = foe(id, spot(4.2, k), hits: d.fightHits, tame: false); enemies[e].cooldown = 1.2 + 0.6 * Double(k) }
                emit(.wave(l.wave + 1))
            } else { pass() }
        case .done:
            finishT += dt; if finishT > 1.4 { finishMission() }
        }
    }
    private func goal(_ k: Int) -> Vec2 { let g = data.lesson.goals[min(k, data.lesson.goals.count - 1)]; return dungeon.start + Vec2(g[0], g[1]) }

    /// Lovitura din lecția a treia: merge după erou, aproape de capăt se oprește și așteaptă rostogolirea.
    private func updateStrike(_ l: Lesson, _ d: LessonDef) {
        guard let e = enemies.firstIndex(where: \.alive) else { pass(); return }
        if let id = l.strike, let k = telegraphs.firstIndex(where: { $0.id == id }) {
            enemies[e].state = .windup; enemies[e].t = 1; face(e, (hero.pos - enemies[e].pos).angle, 1)
            if hero.rolling { // gestul corect: lovitura cade unde era eroul
                telegraphs[k].duration = 0.45; telegraphs[k].t = 0.1; lesson!.strike = nil; lesson!.count += 1; lesson!.t = 0
                hero.invulnerable = max(hero.invulnerable, 0.8); enemies[e].state = .act; enemies[e].t = 0.1
                emit(.perfect(pos: hero.pos))
            } else { telegraphs[k].pos = hero.pos; telegraphs[k].t = min(telegraphs[k].t, telegraphs[k].duration * d.strikeWait) }
        } else if telegraphs.isEmpty {
            if l.count >= d.rolls { enemies[e].hp = 0; kill(e, .zero); return }
            enemies[e].state = .chase
            if hero.rollCD <= 0, !hero.rolling { lesson!.strike = telegraph(.circle(d.strikeRadius), at: hero.pos, windup: d.strike, damage: d.strikeDamage, owner: nil, element: .fire, big: true); lesson!.t = 0 }
        }
    }
}
