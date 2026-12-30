import Foundation

public struct Input: Sendable {
    public var move = Vec2.zero, moveTarget: Vec2? = nil
    public var attack = false, shoot = false, roll = false, potion = false, interact = false
    public var relic: Int? = nil
    public init() {}
    /// Adună apăsările unui cadru nou peste cele care nu au ajuns încă la simulare.
    public mutating func merge(_ n: Input) {
        move = n.move; moveTarget = n.moveTarget
        attack = attack || n.attack; shoot = shoot || n.shoot; roll = roll || n.roll; potion = potion || n.potion; interact = interact || n.interact
        relic = n.relic ?? relic
    }
}

/// Multiplicatori aplicați peste date. Ceasul folosește varianta din watch.json.
public struct SimTuning: Sendable {
    public var enemySpeed = 1.0, enemyDamage = 1.0, windup = 1.0, enemyCooldown = 1.0, projectileSpeed = 1.0, enemyHP = 1.0, heroSpeed = 1.0
    public var auto = false, xp = 1.0, coins = 1.0, hapticLead = 0.25
    /// Doar pe ceas: câți dușmani pregătesc deodată un atac (0 = oricâți), de unde vine prada, cât pășește singur eroul spre țintă, fereastra rostogolirii perfecte.
    public var maxWindups = 0, lootReach = 0.0, stepIn = 0.0, perfectWindow = 0.0
    public init() {}
    public static func watch(_ w: WatchDef = GameData.shared.watch) -> SimTuning {
        var t = SimTuning()
        t.enemySpeed = w.enemySpeed; t.enemyDamage = w.enemyDamage; t.windup = w.windup; t.enemyCooldown = w.enemyCooldown
        t.projectileSpeed = w.projectileSpeed; t.enemyHP = w.enemyHP; t.heroSpeed = w.heroSpeed
        t.auto = true; t.xp = w.xp; t.coins = w.coins; t.hapticLead = w.hapticLead
        t.maxWindups = w.maxWindups; t.lootReach = w.lootReach; t.stepIn = w.stepIn; t.perfectWindow = w.perfectWindow
        return t
    }
}

public enum SimMode: Sendable, Equatable { case mission, camp, tutorial, arena, lesson }
public enum HitSource: Sendable { case melee, ranged, relic, dot }
public enum Element: String, Codable, Sendable { case physical, fire, poison, frost, lightning, light, shadow }

/// Ce s-a întâmplat într-un pas; stratul de prezentare le transformă în VFX, sunet și haptics.
public enum SimEvent: Sendable {
    case swing(combo: Int, style: String, angle: Double, range: Double, arc: Double, duration: Double)
    case shoot(pos: Vec2, angle: Double, hostile: Bool)
    case hit(id: Int, pos: Vec2, amount: Double, crit: Bool, element: Element, heavy: Bool)
    case blocked(pos: Vec2)
    case heroHit(pos: Vec2, amount: Double)
    case heal(pos: Vec2, amount: Double, hero: Bool)
    case dodge(pos: Vec2)
    case enemyDied(pos: Vec2, def: String, scale: Double, elite: Bool, boss: Bool, angle: Double)
    case explosion(pos: Vec2, radius: Double, element: Element)
    case lightning([Vec2])
    case beam(from: Vec2, to: Vec2, element: Element)
    case shockwave(pos: Vec2, radius: Double, element: Element)
    case roll(pos: Vec2), potion, noArrows, notReady
    case relic(id: String, pos: Vec2, radius: Double)
    case pickup(kind: PickupKind, pos: Vec2)
    case chestOpened(pos: Vec2, rarity: Rarity?)
    case crateBroken(pos: Vec2), wallBroken(pos: Vec2)
    case hearthLit(pos: Vec2, count: Int), gateOpened(pos: Vec2), gateClosed(pos: Vec2)
    case bossIntro(id: String), bossPhase(Int, pos: Vec2), bossDefeated(id: String)
    case rising(pos: Vec2)
    case summon(pos: Vec2), blink(pos: Vec2), burrow(pos: Vec2)
    case telegraph(id: Int, big: Bool), warn
    case lastStand(pos: Vec2), combo(id: String, pos: Vec2), warp(pos: Vec2, time: Double)
    case heroDied, respawn(pos: Vec2), missionComplete, missionFailed
    case interact(ObjectKind), wave(Int), tutorial(TutorialStep)
    case tide(rising: Bool), pulse(pos: Vec2), trap(pos: Vec2), hatch(pos: Vec2), shielded(pos: Vec2)
    case secret(id: String, pos: Vec2), stone(pos: Vec2, ok: Bool)
    case perfect(pos: Vec2), lesson(LessonStep), lessonWin(LessonStep, pos: Vec2), lessonHint(LessonStep)
    case allyHit(pos: Vec2, amount: Double), allyDied(pos: Vec2), goal(Int, Int), nextBoss(Double)
}

public struct Hero: Sendable {
    public var pos = Vec2.zero, vel = Vec2.zero, facing = 0.0, hp = 100.0
    public var swingT = -1.0, swingDuration = 0.0, combo = 0, comboTimer = 0.0, swingHit = false
    public var rollT = -1.0, rollDir = Vec2(0, 1), rollCD = 0.0, invulnerable = 0.0
    public var potionCD = 0.0, healLeft = 0.0, healRate = 0.0, essence = 0.0, arrows = 0, shootCD = 0.0, drawT = 0.0
    public var relicCD = [0.0, 0.0, 0.0], relicMax = [1.0, 1.0, 1.0]
    public var shield = 0.0, shieldT = 0.0, hasteT = 0.0, haste = 0.0, quiverT = 0.0, whirlT = 0.0, whirlTick = 0.0
    public var quiver = 0.0, whirlPower = 0.0, whirlRadius = 0.0
    /// Stări ale efectelor care schimbă stilul: avânt, nemișcare, frenezie, timp încetinit.
    /// Cât mai poate vindeca acum furtul de viață, ca parte din viața maximă; se umple în timp.
    public var leech = 0.05
    public var momentum = 0.0, still = 0.0, frenzy = 0, frenzyT = 0.0, warpT = 0.0, warpCD = 0.0
    public var reflectT = 0.0, reflectPower = 0.0, ghostT = 0.0, rage = 0.0, rageT = 0.0, thorns = 0.0, thornsT = 0.0, drumT = 0.0, drumLeft = 0, drumStep = 0.0, drumPower = 0.0, drumRadius = 0.0
    /// Tras de un cârlig sau de vânt.
    public var yankT = 0.0, yankDir = Vec2.zero
    public var dashT = 0.0, dashPower = 0.0, dashDir = Vec2.zero, dashHit: Set<Int> = []
    public var lastHurt = 99.0, hurtFlash = 0.0, alive = true, light = 1.0, deadT = 0.0, auraTick = 0.0, slowT = 0.0
    public var rolling: Bool { rollT >= 0 }
    public var swinging: Bool { swingT >= 0 }
}

public enum EnemyState: Sendable, Equatable { case asleep, spawning, chase, windup, act, recover, stunned, burrowed }

public struct Enemy: Sendable, Identifiable {
    public let id: Int
    public var def: EnemyDef, boss: BossDef?, elite: EliteDef?
    /// A doua fire a elitelor; umbră ridicată din moarte; scut de jar care absoarbe lovituri.
    public var elite2: EliteDef?, shade = false, ward = 0.0
    public var natures: [EliteDef] { [elite, elite2].compactMap { $0 } }
    public var pos: Vec2, vel = Vec2.zero, facing = 0.0, hp: Double, maxHP: Double, scale = 1.0, mini = false
    public var state = EnemyState.asleep, t = 0.0, cooldown = 0.0, room: Int
    public var damage: Double, speed: Double, windup: Double
    public var actDir = Vec2.zero, actHit = false, target = Vec2.zero
    public var burnT = 0.0, burnDPS = 0.0, poisonT = 0.0, poisonDPS = 0.0, frostT = 0.0, freezeT = 0.0, weakT = 0.0, weak = 0.0, dotTick = 0.0
    public var flash = 0.0, knock = Vec2.zero, orbit = 1.0, stormT = 0.0, trailT = 0.0, lastHit = 99.0, dead = false
    public var phase = 0, attack = -1, invulnerable = 0.0, summonedBy: Int?
    /// Însemnat la vânătoare; vânează însoțitorul; partea din daune oprită de un apărător apropiat; pas intern pentru atacuri lungi.
    public var target2 = false, hunts = false, cut = 0.0, tick = 0.0, spin = 0.0
    public var alive: Bool { hp > 0 }
    public var targetable: Bool { hp > 0 && state != .burrowed && state != .spawning }
    public var radius: Double { (boss?.radius ?? def.radius) * scale }
    public var flying: Bool { def.behavior == .flyer }
}

public enum TelegraphShape: Sendable, Equatable { case circle(Double), cone(radius: Double, angle: Double), rect(length: Double, width: Double) }
public struct Telegraph: Sendable, Identifiable {
    public let id: Int
    public var owner: Int?, shape: TelegraphShape, pos: Vec2, angle: Double, t = 0.0, duration: Double, damage: Double
    public var hazard: HazardKind?, element: Element = .physical, warned = false, big = false, harmless = false, hitsEnemies = false
    /// `harmless` = nu lovește singură (urmează un proiectil sau o șarjă); `peaceful` = nu urmează niciun atac.
    public var peaceful = false
    /// `wild` = vine de la zonă, deci lovește pe oricine.
    public var wild = false
    public func contains(_ p: Vec2, radius r: Double) -> Bool {
        let d = p - pos
        switch shape {
        case .circle(let c): return d.length <= c + r * 0.6
        case .cone(let c, let a):
            let l = d.length
            return l <= c + r * 0.6 && (l < 0.5 || abs(angleDelta(angle, d.angle)) <= a / 2 + 0.12)
        case .rect(let len, let w):
            let u = Vec2.fromAngle(angle), f = d.dot(u), s = abs(d.dot(u.perpendicular))
            return f >= -r * 0.5 && f <= len + r * 0.5 && s <= w / 2 + r * 0.5
        }
    }
}
public struct SweepBeam: Sendable { public var owner: Int, angle: Double, rate: Double, length: Double, width: Double, t: Double, damage: Double, tick = 0.0, pos: Vec2 }

public struct Projectile: Sendable, Identifiable {
    public let id: Int
    public var pos: Vec2, vel: Vec2, radius: Double, damage: Double, hostile: Bool, life: Double, pierce: Int, element: Element, homing = 0.0, hits: Set<Int> = [], owner: Int?, wisp = false, wave = false, returning = false, hook = false
}
public struct GroundZone: Sendable, Identifiable { public let id: Int; public var pos: Vec2, radius: Double, life: Double, maxLife: Double, dps: Double, hostile: Bool, kind: HazardKind, tick = 0.0 }

public enum PickupKind: Sendable, Equatable { case coin(Int), arrows(Int), heart, essence(Double), item(Item), relic(String) }
public struct Pickup: Sendable, Identifiable { public let id: Int; public var kind: PickupKind, pos: Vec2, vel: Vec2, age = 0.0, magnet = false }
public struct Wisp: Sendable, Identifiable { public let id: Int; public var pos: Vec2, life: Double, cd = 0.4
    public var power: Double, radius: Double, rate = 0.65, totem = false }

public struct Prop: Sendable, Identifiable {
    public let id: Int
    public var kind: ObjectKind, pos: Vec2, room: Int, used = false, t = 0.0
    /// Semnul de pe o piatră sau inscripția unei stele.
    public var tag = -1
}

public enum TutorialStep: Int, CaseIterable, Sendable, Codable {
    case move, attack, roll, bow, potion, relic, hearth, done
    public var text: String {
        switch self {
        case .move: "Drag the joystick and walk to the light"
        case .attack: "Hold the WEAPON: the third hit is the strongest"
        case .roll: "Press ROLL to pass through danger"
        case .bow: "Shoot the BOW across the water"
        case .potion: "You are wounded. Drink the POTION"
        case .relic: "Use the RELIC on the group of enemies"
        case .hearth: "Stand by the hearth to light it"
        case .done: "The hearth burns. You're ready!"
        }
    }
}

/// Un loc al zonei care se declanșează singur: bășică de spori, gură de foc, glifă.
public struct Vent: Sendable, Identifiable { public let id: Int; public var pos: Vec2, partner: Vec2?, phase: Double, cd = 0.0 }
/// Limba de ceas: se rotește în jurul unui punct.
public struct ClockHand: Sendable, Identifiable { public let id: Int; public var pos: Vec2, angle: Double, rate: Double, length: Double, cd = 0.0 }
/// Cerc care se lărgește; trece prin cine se rostogolește.
public struct Pulse: Sendable, Identifiable { public let id: Int; public var pos: Vec2, r = 0.0, speed: Double, reach: Double, damage: Double, owner: Int?, room: Int?, hit = false }
public struct Trap: Sendable, Identifiable { public let id: Int; public var pos: Vec2, t = 0.0, damage: Double, radius: Double, owner: Int }
/// Însoțitorul din misiunea de escortă.
public struct Ally: Sendable { public var pos: Vec2, vel = Vec2.zero, facing = 0.0, hp: Double, maxHP: Double, flash = 0.0, waiting = true, threatened = false; public var alive: Bool { hp > 0 } }
/// Umbra care repetă pașii eroului, cu câteva secunde în urmă.
public struct Echo: Sendable { public var pos: Vec2, facing: Double, rest: Double, live: Bool }
/// Ce scrie sub harta misiunii.
public struct Objective: Equatable, Sendable { public var text: String, count: Int, total: Int, time: Double? }

public enum Outcome: Sendable { case running, victory, defeat }
