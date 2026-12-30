import Foundation
import VatraCore

/// Un lucru de desenat pe ceas. Coordonatele sunt în planul ecranului, în unități de lume (64 px).
public struct WatchItem: Sendable {
    public enum Kind: UInt8, Sendable { case shadow, body, blend, glow, piece, flood }
    public var kind: Kind, z: Float, x: Float, y: Float
    /// Foaia și cadrul (personaje, obiecte) sau numărul decupajului.
    public var sheet = "", key = 0
    public var sx: Float = 1, sy: Float = 1, turn: Float = 0
    public var light = F4(1, 1, 1, 0), tint = F4.zero, dissolve: Float = 0, alpha: Float = 1
    /// Modul Calitate: de unde vine lumina cea mai puternică (pe ecran) și culoarea ei.
    public var rim = F4.zero, glow = F3.zero
    public var fx = WFX.glow, c = F4.zero, k = F4.zero, s = F4.zero
}

/// Regizorul ceasului: din starea luptei și din evenimente hotărăște tot ce se vede. Nu știe nimic de SpriteKit,
/// deci același cadru se poate desena și în Linux, pentru verificare.
public final class WatchDirector {
    public static let hero = "erou"
    /// -1 = modul Calitate, tot ce poate ceasul; 0 = tot ce încape la 60 de cadre; 1 = mai puține particule și lumini; 2 = fără ceață și lumini mici. Avertizările nu se schimbă niciodată.
    public var tier = 0
    public private(set) var items: [WatchItem] = [], lamps: [WatchLight.Lamp] = []
    /// Cine aruncă umbră în modul Calitate: loc, rază, înălțime.
    public private(set) var solids: [F4] = []
    private var rich: Bool { tier < 0 }
    private func limit(_ all: Int, _ a: Int, _ b: Int, _ c: Int) -> Int { [all, a, b, c][min(3, max(0, tier + 1))] }
    public private(set) var camera = SIMD2<Double>(0, 0), time: Float = 0, clock = 0.0
    public let sim: GameSim, info: Stage.Info, mood: WatchLight.Mood, theme: Theme
    /// Ecranul, în unități de lume, și degetul față de mijlocul lui.
    public var view = SIMD2<Double>(6.5, 7.75), finger: SIMD2<Double>?
    /// Foaia unui dușman, dacă e deja în memorie: numele ei după fază. Scena spune ce are.
    public static func sheet(_ e: Enemy) -> String { e.boss == nil ? e.def.id : Sheet.boss(e.def.id, e.phase) }

    private struct Actor { var dir = 0, walk = 0.0, idle = 0.0, act = 0.0, wind = 0.0, hit: Float = 0, pos = Vec2.zero, scale: Float = 1, sheet = "", lift = 0.0, born = 0.0, flying = false, elite = false, boss = false, seen = true }
    private struct Corpse { var a: Actor, t: Float = 0 }
    private struct Mark { var f: WFX, p: Vec2, h: Float = 0, r0: Float, r1: Float, dur: Float, c: F3, a: Float = 1, k = F4.zero, spin: Float = 0, add = true, tall: Float = 0, delay: Float = 0, hold: Float = 0.5, t: Float = 0, front = false }
    private struct Bit { var p: F3, v: F3, c: F3, size: Int, life: Float, max: Float, fall: Float, glow: Bool, s: Float }
    private struct Pop { var p: Vec2, h: Float, text: [Int], c: F3, size: Float, t: Float = 0, dx: Float }
    private struct Flash { var p: Vec2, c: F3, r: Float, dur: Float, power: Float, t: Float = 0 }
    private struct Spike { var id: String, k: Int, p: Vec2, s: Float, dur: Float, delay: Float, tint: F4, t: Float = 0 }
    private struct Slash { var p: Vec2, a: Float, r: Float, half: Float, dur: Float, c: F3, extra: F3?, spear: Bool, t: Float = 0 }
    private var actors: [Int: Actor] = [:], corpses: [Corpse] = [], marks: [Mark] = [], bits: [Bit] = [], pops: [Pop] = [], flashes: [Flash] = [], spikes: [Spike] = [], slashes: [Slash] = []
    private var me = Actor(), ghosts: [(Vec2, Int, Float)] = [], ghostT = 0.0, castT: Float = 0, heroHit: Float = 0, shake: Float = 0, lean = SIMD2<Double>(0, 0), rng = SeededRNG(seed: 71), motes: [F4] = [], focused = false

    public init(sim: GameSim, info: Stage.Info) {
        self.sim = sim; self.info = info; mood = WatchLight.mood(sim.mission.zone); theme = Theme.of(sim.mission.zone)
        for _ in 0..<34 { motes.append(F4(r(0, 1), r(0, 1), r(0.5, 1), r(0, 6.28))) }
    }
    private func r(_ a: Float, _ b: Float) -> Float { Float(rng.range(Double(a), Double(b))) }
    private var room: Int { limit(170, 96, 48, 22) }
    /// Câte scântei mai încap. Când treapta coboară, cele pornite pot trece de limita nouă: atunci zero, nu un număr negativ.
    private func free(_ n: Int) -> Int { max(0, min(n, room - bits.count)) }

    // MARK: Evenimente
    private func mark(_ m: Mark) { if marks.count < limit(80, 54, 34, 20) { marks.append(m) } }
    private func ring(_ p: Vec2, _ c: F3, _ r: Float, dur: Float = 0.4, a: Float = 0.9, delay: Float = 0) { mark(Mark(f: .ring, p: p, r0: r * 0.2, r1: r, dur: dur, c: c, a: a, k: F4(0.3, 4, 0, 0), delay: delay, hold: 0.25)) }
    private func flash(_ p: Vec2, _ c: F3, _ r: Float, _ dur: Float = 0.35, _ power: Float = 1.4) { if flashes.count < 6 { flashes.append(Flash(p: p, c: c, r: r, dur: dur, power: power)) } }
    private func burst(_ p: Vec2, _ h: Float, _ c: F3, _ n: Int, speed: Float = 2.2, up: Float = 2.4, size: Int = 1, life: Float = 0.55, glow: Bool = false, dir: Float? = nil) {
        for _ in 0..<free(n) { let a = dir.map { $0 + r(-0.7, 0.7) } ?? r(0, 6.283), v = speed * r(0.35, 1), l = life * r(0.7, 1.2); bits.append(Bit(p: F3(Float(p.x), h, Float(p.y)), v: F3(cos(a) * v, up * r(0.4, 1.1), sin(a) * v), c: c * r(0.8, 1.15), size: max(0, min(2, size - (rng.chance(0.4) ? 1 : 0))), life: l, max: l, fall: 9, glow: glow, s: r(0.75, 1.1))) }
    }
    /// Scântei care urcă și se sting.
    private func sparks(_ p: Vec2, _ rad: Float, _ c: F3, _ n: Int, up: Float = 1.2, h: Float = 0.2) {
        for _ in 0..<free(n) { let a = r(0, 6.283), q = rad * r(0, 1), l = r(0.45, 0.95); bits.append(Bit(p: F3(Float(p.x) + cos(a) * q, h * r(0, 1.6), Float(p.y) + sin(a) * q), v: F3(r(-0.2, 0.2), up * r(0.6, 1.3), r(-0.2, 0.2)), c: c, size: 0, life: l, max: l, fall: -0.4, glow: true, s: r(0.7, 1.1))) }
    }
    private func number(_ p: Vec2, _ v: Double, _ c: F3, _ size: Float, bang: Bool = false) {
        guard v >= 0.5, pops.count < 8 else { return }
        var t: [Int] = [], n = Int(v.rounded()); repeat { t.insert(n % 10, at: 0); n /= 10 } while n > 0; if bang { t.append(10) }
        pops.append(Pop(p: p, h: 1.35, text: t, c: c, size: size, dx: r(-0.22, 0.22)))
    }
    private func impact(_ el: Element, _ p: Vec2, _ rad: Float, strong: Bool) {
        let c = elementColor(el)
        switch el {
        case .fire: for _ in 0..<(strong ? 5 : 2) { let a = r(0, 6.283), q = rad * r(0, 0.6), s = strong ? r(0.8, 1.3) : r(0.45, 0.65); mark(Mark(f: .flame, p: p + Vec2(Double(cos(a) * q), Double(sin(a) * q)), r0: 0.24 * s, r1: 0.4 * s, dur: r(0.35, 0.6), c: F3(1, 0.36, 0.05), a: 0.95, k: F4(r(0, 9), 0, 0, 0), tall: 1.15 * s)) }; sparks(p, rad * 0.7, F3(1, 0.6, 0.2), strong ? 9 : 3, up: 2)
        case .frost: for k in 0..<(strong ? 6 : 2) { let a = r(0, 6.283), q = rad * r(0.2, 0.9); if spikes.count < 14 { spikes.append(Spike(id: "cristal", k: k, p: p + Vec2(Double(cos(a) * q), Double(sin(a) * q)), s: strong ? r(0.7, 1.2) : r(0.4, 0.55), dur: strong ? r(0.8, 1.2) : 0.45, delay: strong ? q * 0.06 : 0, tint: .zero)) } }; if strong { mark(Mark(f: .sigil, p: p, r0: rad * 0.5, r1: rad, dur: 1.4, c: c, a: 0.7, k: F4(1, 0, 0, 0), spin: 0.2)) }; burst(p, 0.3, F3(0.8, 0.97, 1), strong ? 8 : 3, speed: 1.6, size: 1, glow: true)
        case .poison: for k in 0..<(strong ? 7 : 2) { let a = r(0, 6.283), q = rad * r(0, 0.8); mark(Mark(f: .dome, p: p + Vec2(Double(cos(a) * q), Double(sin(a) * q)), h: r(0.15, 0.6), r0: 0.03, r1: r(0.14, 0.28), dur: r(0.4, 0.75), c: F3(0.55, 1, 0.2), a: 0.95, delay: Float(k) * 0.04, front: true)) }; if strong { mark(Mark(f: .fog, p: p, r0: rad * 0.5, r1: rad * 1.25, dur: 1.8, c: F3(0.32, 0.62, 0.08), a: 0.9, k: F4(r(0, 9), 0, 0, 0), add: false)) }
        case .lightning: mark(Mark(f: .sigil, p: p, r0: rad * 0.3, r1: rad * (strong ? 1 : 0.7), dur: strong ? 0.8 : 0.35, c: c, a: 0.9, k: F4(1, 0, 0, 0), spin: 6)); mark(Mark(f: .shaft, p: p, r0: 0.35, r1: 0.12, dur: strong ? 0.3 : 0.18, c: F3(0.75, 0.85, 1), a: 1, k: F4(r(0, 9), 0, 0, 0), tall: strong ? 5 : 2.4)); burst(p, 0.3, F3(0.75, 0.85, 1), strong ? 8 : 3, speed: 3, size: 0, life: 0.3, glow: true)
        case .shadow: mark(Mark(f: .dome, p: p, h: 0.45, r0: rad * (strong ? 1 : 0.6), r1: 0.05, dur: 0.35, c: F3(0.75, 0.3, 1), a: 0.95, front: true)); if strong { mark(Mark(f: .sigil, p: p, r0: rad * 1.1, r1: rad * 0.7, dur: 1, c: F3(0.78, 0.35, 1), a: 0.85, k: F4(2, 0, 0, 0), spin: -1.6)) }; sparks(p, rad * 0.6, F3(0.75, 0.4, 1), strong ? 8 : 3)
        case .light: mark(Mark(f: .sigil, p: p, r0: rad * 0.4, r1: rad, dur: 0.8, c: c, a: 0.95, spin: 1.2)); if strong { for _ in 0..<3 { mark(Mark(f: .shaft, p: p + Vec2(Double(r(-0.4, 0.4) * rad), Double(r(-0.4, 0.4) * rad)), r0: 0.2, r1: 0.4, dur: 0.6, c: c, a: 0.75, k: F4(r(0, 9), 0, 0, 0), tall: 3.4)) } }; sparks(p, rad * 0.6, c, strong ? 8 : 3)
        case .physical: if strong { mark(Mark(f: .fog, p: p, r0: rad * 0.5, r1: rad * 1.25, dur: 0.7, c: theme.floor * 0.5 + F3(repeating: 0.28), a: 0.75, k: F4(r(0, 9), 0, 0, 0), add: false)); burst(p, 0.15, theme.floor * 1.3 + F3(repeating: 0.12), 9, speed: 3, up: 3.4, size: 2) } else { mark(Mark(f: .glow, p: p, h: 0.6, r0: 0.5, r1: 0.18, dur: 0.12, c: F3(1, 0.9, 0.7), a: 0.95, front: true)) }
        }
    }
    private func effect(_ e: SimEvent) {
        let gold = F3(1, 0.78, 0.32), h = sim.hero
        switch e {
        case .swing(let combo, let style, let a, let r, let arc, let dur):
            let w = sim.loadout.melee, rune = w.rarity == .comun ? nil : rarityColor(w.rarity); if slashes.count < 3 { slashes.append(Slash(p: h.pos, a: Float(a), r: Float(r) * (combo == 2 ? 1.12 : 1), half: Float(arc) / 2 * (combo == 1 ? -1 : 1), dur: Float(dur), c: SceneComposer.weaponColor(style), extra: rune, spear: style == "spear")) }
        case .hit(let id, let p, let v, let crit, let el, let heavy):
            let c = elementColor(el), away = Float((p - h.pos).angle); actors[id]?.hit = 1
            number(p, v, crit ? F3(1, 0.85, 0.25) : el == .physical ? F3(1, 0.98, 0.92) : mix(c, F3(1, 1, 1), 0.25), crit ? 1.25 : heavy ? 1 : 0.85, bang: crit)
            impact(el, p, heavy || crit ? 0.6 : 0.4, strong: false); burst(p, 0.6, mix(c, F3(1, 0.9, 0.7), 0.4), crit ? 9 : heavy ? 7 : 4, speed: crit ? 3.6 : 2.6, size: crit ? 2 : 1, glow: crit, dir: away)
            if crit { mark(Mark(f: .ring, p: p, h: 0.5, r0: 0.2, r1: 0.95, dur: 0.24, c: gold, a: 1, k: F4(0.35, 4, 0, 0), hold: 0.2, front: true)); shake = max(shake, 0.35); flash(p, gold, 2.6, 0.2, 1) }
        case .heroHit(let p, let v): number(p, v, F3(1, 0.32, 0.26), 1.1); burst(p, 0.7, F3(1, 0.25, 0.18), 8, speed: 2.8); shake = 1; heroHit = 1; flash(p, F3(1, 0.2, 0.12), 3.4, 0.3)
        case .blocked(let p): impact(.light, p, 0.5, strong: false)
        case .heal(let p, let v, let mine): if mine { number(p, v, F3(0.45, 1, 0.5), 0.95); sparks(p, 0.5, F3(0.45, 1, 0.55), 5) }
        case .enemyDied(let p, let id, let sc, let elite, let boss, _):
            let c = mix(theme.accent, F3(1, 0.85, 0.6), 0.5), big = Float(sc) * (boss ? 2.4 : elite ? 1.4 : 1)
            burst(p, 0.4, mix(c, F3(1, 1, 1), 0.2), boss ? 34 : elite ? 18 : 11, speed: 2.6 * big.squareRoot(), up: 3.2, size: 2, life: 0.75); sparks(p, 0.4 * big, F3(1, 0.7, 0.35), boss ? 18 : 7, up: 1.6)
            ring(p, c, 0.9 * big, dur: 0.35, a: 0.7); if boss { flash(p, SceneComposer.bossTone(id), 8, 0.9, 2); for k in 0..<3 { ring(p, SceneComposer.bossTone(id), 3 + Float(k) * 1.4, dur: 0.8, delay: Float(k) * 0.12) }; shake = 1 }
        case .explosion(let p, let r, let el), .shockwave(let p, let r, let el): let c = elementColor(el); ring(p, c, Float(r), dur: 0.42); impact(el, p, Float(r), strong: true); flash(p, c, Float(r) * 1.8 + 1); shake = max(shake, 0.6)
        case .relic(let id, let p, let rad):
            let c = SceneComposer.relicColor(id), R = max(1.2, Float(rad)); castT = 0.5; flash(p, c, 6, 0.45, 1.8); shake = max(shake, 0.25)
            mark(Mark(f: .sigil, p: p, r0: 0.4, r1: min(R, 2.4), dur: 0.9, c: c, a: 0.95, k: F4(2, 0, 0, 0), spin: 2.2)); ring(p, c, R, dur: 0.5); for k in 0..<5 { let a = Double(k) * 1.2566; mark(Mark(f: .shaft, p: p + Vec2.fromAngle(a) * 0.85, r0: 0.12, r1: 0.22, dur: 0.6, c: c, a: 0.8, k: F4(Float(k), 0, 0, 0), tall: 2.2, delay: Float(k) * 0.03)) }
            if let el: Element = ["samanta": .fire, "totem": .fire, "steaua": .fire, "lumanare": .fire, "clopot": .frost, "panza": .frost, "scoica": .frost, "ghem": .poison, "toiag": .lightning, "pana": .lightning, "toba": .lightning, "felinar": .light, "fluier": .light, "corn": .physical, "coroana": .physical, "inima": .physical, "gheara": .shadow][id] { impact(el, p, min(R, 2.6), strong: true) } else { sparks(p, 1, c, 12, up: 1.8) }
        case .lightning(let pts): for (a, b) in zip(pts, pts.dropFirst()) { bolt(a, b, F3(0.7, 0.82, 1), 0.3) }; if let p = pts.last { flash(p, F3(0.6, 0.75, 1), 3, 0.2) }
        case .beam(let a, let b, let el): bolt(a, b, elementColor(el), 0.36)
        case .perfect(let p): ring(p, gold, 1.9, dur: 0.5, a: 1); ring(p, F3(1, 1, 1), 1, dur: 0.35, a: 1); mark(Mark(f: .sigil, p: p, r0: 0.3, r1: 1.5, dur: 0.8, c: gold, a: 1, k: F4(1, 0, 0, 0), spin: 3)); burst(p, 0.4, gold, 10, speed: 3, glow: true); flash(p, gold, 4, 0.5, 1.6)
        case .lessonWin(_, let p): ring(p, gold, 2.6, dur: 0.6, a: 1); mark(Mark(f: .sigil, p: p, r0: 0.4, r1: 2, dur: 1.2, c: gold, a: 1, k: F4(2, 0, 0, 0), spin: 1)); for k in 0..<5 { mark(Mark(f: .shaft, p: p + Vec2.fromAngle(Double(k) * 1.2566) * 1.1, r0: 0.15, r1: 0.25, dur: 1, c: gold, a: 0.8, k: F4(Float(k), 0, 0, 0), tall: 2.8, delay: Float(k) * 0.05)) }; burst(p, 0.6, gold, 16, speed: 3.2, up: 4, glow: true, dir: nil); flash(p, gold, 6, 0.8, 1.8)
        case .goal: ring(h.pos, gold, 1.5, a: 1); sparks(h.pos, 0.8, gold, 10, up: 2)
        case .roll(let p): burst(p, 0.08, theme.floor * 1.2 + F3(repeating: 0.18), 6, speed: 1.6, up: 1, size: 2, life: 0.4); mark(Mark(f: .fog, p: p, r0: 0.3, r1: 0.75, dur: 0.45, c: F3(0.75, 0.72, 0.68), a: 0.6, k: F4(r(0, 9), 0, 0, 0), add: false))
        case .potion: sparks(h.pos, 0.6, F3(0.45, 1, 0.55), 12, up: 1.8); ring(h.pos, F3(0.4, 1, 0.5), 1.1); mark(Mark(f: .sigil, p: h.pos, r0: 0.3, r1: 1.1, dur: 0.8, c: F3(0.4, 1, 0.5), a: 0.9, k: F4(2, 0, 0, 0), spin: 1))
        case .summon(let p), .blink(let p): impact(.shadow, p, 0.8, strong: false); mark(Mark(f: .shaft, p: p, r0: 0.45, r1: 0.25, dur: 0.6, c: F3(0.72, 0.4, 1), a: 0.85, k: F4(r(0, 9), 0, 0, 0), tall: 2.2)); mark(Mark(f: .sigil, p: p, r0: 0.3, r1: 0.85, dur: 0.7, c: F3(0.75, 0.42, 1), a: 0.9, k: F4(1, 0, 0, 0), spin: 2))
        case .burrow(let p): burst(p, 0.1, theme.floor * 1.1 + F3(repeating: 0.1), 8, speed: 1.8, up: 2.6, size: 2)
        case .bossIntro(let id): if let b = sim.enemies.first(where: { $0.boss?.id == id }) { boss(id, b.pos, intro: true) }
        case .bossPhase(_, let p): if let b = sim.enemies.first(where: { $0.boss != nil }) { boss(b.def.id, p, intro: false) }
        case .lastStand(let p): impact(.light, p, 1.6, strong: true); flash(p, gold, 6, 0.6, 2)
        case .combo(_, let p): ring(p, F3(1, 0.5, 0.85), 1.6); mark(Mark(f: .sigil, p: p, r0: 0.3, r1: 1.3, dur: 0.9, c: F3(1, 0.5, 0.85), a: 1, k: F4(2, 0, 0, 0), spin: 2))
        case .warp(let p, _): ring(p, F3(0.55, 0.9, 1), 3, dur: 0.6)
        case .trap(let p), .hatch(let p): burst(p, 0.3, F3(1, 0.6, 0.25), 8)
        case .shielded(let p): mark(Mark(f: .dome, p: p, h: 0.55, r0: 0.4, r1: 0.75, dur: 0.35, c: F3(0.4, 0.95, 0.85), a: 1, front: true))
        case .crateBroken(let p): burst(p, 0.3, F3(0.6, 0.4, 0.22), 9, size: 2)
        case .pickup(let k, let p): switch k { case .item(let i): let c = rarityColor(i.rarity); ring(p, c, 1); sparks(p, 0.4, c, 8, up: 2); flash(p, c, 3); case .relic: ring(p, F3(0.35, 1, 0.9), 1.2); sparks(p, 0.4, F3(0.35, 1, 0.9), 10, up: 2); case .coin: sparks(p, 0.12, gold, 2, h: 0.5); case .heart: sparks(p, 0.25, F3(1, 0.4, 0.5), 4, h: 0.5); default: sparks(p, 0.15, F3(0.5, 0.9, 1), 2, h: 0.5) }
        case .secret(_, let p): ring(p, gold, 2.4, dur: 0.8, a: 1); flash(p, gold, 6, 0.8, 1.8); sparks(p, 0.8, gold, 14, up: 2.4)
        case .shoot(let p, let a, let foe): mark(Mark(f: .glow, p: p + Vec2.fromAngle(a) * 0.45, h: 0.7, r0: 0.42, r1: 0.15, dur: 0.12, c: foe ? F3(1, 0.5, 0.25) : F3(1, 0.92, 0.7), a: 0.9, front: true))
        case .pulse(let p): ring(p, theme.accent, 1.2); flash(p, theme.accent, 4, 0.5)
        default: break
        }
    }
    private func boss(_ id: String, _ p: Vec2, intro: Bool) {
        let c = SceneComposer.bossTone(id); shake = 1; flash(p, c, 9, 0.9, 2)
        mark(Mark(f: .sigil, p: p, r0: 0.8, r1: 3, dur: 1.9, c: c, a: 0.95, k: F4(2, 0, 0, 0), spin: intro ? 0.7 : 2.4, hold: 0.65)); for k in 0..<3 { ring(p, c, 2.4 + Float(k), dur: 0.8, delay: Float(k) * 0.12) }
        for k in 0..<7 { let q = p + Vec2.fromAngle(Double(k) * 0.8976) * 1.9; mark(Mark(f: k % 2 == 0 ? .flame : .shaft, p: q, r0: 0.22, r1: 0.42, dur: 1.1, c: c, a: 0.8, k: F4(Float(k) * 2, 0, 0, 0), tall: 1.9, delay: Float(k) * 0.05)); if spikes.count < 16 { spikes.append(Spike(id: "piatra", k: k, p: p + Vec2.fromAngle(Double(k) * 0.8976 + 0.4) * 1.6, s: r(0.8, 1.2), dur: 1.2, delay: Float(k) * 0.03, tint: .zero)) } }
        burst(p, 0.4, theme.floor * 1.2 + F3(repeating: 0.1), 24, speed: 4.2, up: 4.6, size: 2, life: 0.9); burst(p, 1, c, 14, speed: 4, up: 4, glow: true)
    }
    private func bolt(_ a: Vec2, _ b: Vec2, _ c: F3, _ w: Float) {
        // zigzag din trei bucăți
        var q = a; let n = (b - a).length > 1.2 ? 3 : 2, side = (b - a).normalized.perpendicular
        for k in 1...n { let e = k == n ? b : a + (b - a) * (Double(k) / Double(n)) + side * Double(r(-0.35, 0.35)); mark(Mark(f: .band, p: q, h: 0.7, r0: w, r1: w * 0.5, dur: 0.22, c: c, a: 1, k: F4(Float(e.x), Float(e.y), 0, 0), front: true)); q = e }
    }

    // MARK: Pas
    /// Avansează animațiile și reface lista de desenat.
    public func step(_ dt: Double, _ events: [SimEvent]) {
        let f = Float(dt); clock += dt; time = Float(clock)
        events.forEach(effect)
        for i in marks.indices.reversed() { marks[i].t += f; if marks[i].t > marks[i].dur + marks[i].delay { marks.swapAt(i, marks.count - 1); marks.removeLast() } }
        for i in bits.indices.reversed() {
            bits[i].life -= f; if bits[i].life <= 0 { bits.swapAt(i, bits.count - 1); bits.removeLast(); continue }
            bits[i].v.y -= bits[i].fall * f; bits[i].p += bits[i].v * f; if bits[i].p.y < 0.05, bits[i].v.y < 0 { bits[i].p.y = 0.05; bits[i].v = F3(bits[i].v.x * 0.5, -bits[i].v.y * 0.35, bits[i].v.z * 0.5) }
        }
        for i in pops.indices.reversed() { pops[i].t += f; if pops[i].t > 0.7 { pops.remove(at: i) } }
        for i in flashes.indices.reversed() { flashes[i].t += f; if flashes[i].t > flashes[i].dur { flashes.remove(at: i) } }
        for i in spikes.indices.reversed() { spikes[i].t += f; if spikes[i].t > spikes[i].dur + spikes[i].delay { spikes.remove(at: i) } }
        for i in slashes.indices.reversed() { slashes[i].t += f; if slashes[i].t > slashes[i].dur { slashes.remove(at: i) } }
        for i in corpses.indices.reversed() { corpses[i].t += f; if corpses[i].t > (corpses[i].a.boss ? 1.5 : 0.75) { corpses.remove(at: i) } }
        castT = max(0, castT - f); heroHit = max(0, heroHit - f * 3.2); shake = max(0, shake - f * 4)
        for z in sim.zones where rng.chance(dt * 7 * z.radius) { sparks(z.pos, Float(z.radius) * 0.9, zoneColor(z.kind), 1, up: z.kind == .fire ? 1.6 : 0.7, h: 0.1) }
        if sim.hero.hasteT > 0, rng.chance(dt * 18) { sparks(sim.hero.pos, 0.25, F3(1, 0.85, 0.3), 1, up: 0.5, h: 0.2) }
        look(min(1, dt * 3.5)); moveCamera(dt); build(dt)
    }
    /// Cadrul unei scene oprite: camera ajunge direct unde trebuie.
    public func settle(_ view: SIMD2<Double>) { self.view = view; focused = false; look(1); look(1); moveCamera(1); build(0) }

    private func zoneColor(_ k: HazardKind) -> F3 { switch k { case .fire: F3(1, 0.42, 0.08); case .frost: F3(0.45, 0.85, 1); case .poison: F3(0.5, 0.95, 0.18); case .heal: F3(0.35, 1, 0.5) } }

    // MARK: Camera
    private func plane(_ p: Vec2, _ h: Double = 0) -> SIMD2<Double> { let q = Iso.project(p, h); return SIMD2(q.x, q.y) }
    /// Eroul stă puțin mai sus de centru (în tutorial mai jos, sub text), iar cadrul se lasă spre pericol și departe de deget.
    private func moveCamera(_ dt: Double) {
        let h = plane(sim.hero.pos, 0.3); var g = SIMD2(h.x + lean.x, h.y + view.y * (sim.lesson == nil ? -0.05 : 0.04) + lean.y)
        // camera nu iese din fundal: scena umple tot ecranul, până în colțuri
        let c = plane(Vec2(info.x, info.y)), k = Double(Stage.scale), mx = max(0, (Double(info.width) / k - view.x) / 2 - 0.06), my = max(0, (Double(info.height) / k - view.y) / 2 - 0.06)
        g = SIMD2(min(c.x + mx, max(c.x - mx, g.x)), min(c.y + my, max(c.y - my, g.y)))
        if !focused { camera = g; focused = true } else { camera += (g - camera) * min(1, dt * 7) }
        if shake > 0 { let s = Double(shake * shake) * 0.09; camera += SIMD2(sin(clock * 71) * s, sin(clock * 83 + 1) * s) }
    }
    private func look(_ k: Double) {
        let h = plane(sim.hero.pos, 0.3); var v = SIMD2<Double>.zero, w = 0.0
        for e in sim.enemies where e.alive && e.state != .asleep {
            let boss = e.boss != nil, d = plane(e.pos, boss ? 1.1 : 0) - h, f = (e.state == .windup || e.state == .act ? 3.0 : boss ? 2.0 : 1.0) / (1 + (d.x * d.x + d.y * d.y).squareRoot() / 2.4); v += d * f; w += f
        }
        if let g = sim.lesson?.goal { v += plane(g) - h; w += 1 }
        var to = w > 0 ? v / w * 0.34 : .zero; let l = (to.x * to.x + to.y * to.y).squareRoot(), most = view.x * (sim.lesson != nil ? 0.08 : sim.bossID != nil ? 0.23 : 0.16); if l > most { to *= most / l }
        // degetul din centru ar acoperi eroul: cadrul alunecă spre deget, deci eroul se îndepărtează de el
        if let f = finger { let d = f - (h - camera), n = max(0.03, (d.x * d.x + d.y * d.y).squareRoot()), near = max(0, 1 - n / (view.x * 0.5)); to += d / n * near * view.x * 0.2 }
        lean += (to - lean) * k
    }

    // MARK: Lista de desenat
    private func depth(_ p: Vec2) -> Float { 100 + Float(Iso.depth(p)) * 4 }
    private func fx(_ f: WFX, _ p: SIMD2<Double>, _ z: Float, _ c: F3, _ a: Float, _ k: F4, _ s: F4, add: Bool = true, turn: Float = 0) {
        guard a > 0.004, abs(p.x + Double(s.z) - camera.x) < view.x / 2 + Double(max(s.x, s.y)), abs(p.y + Double(s.w) - camera.y) < view.y / 2 + Double(max(s.x, s.y)) else { return }
        var i = WatchItem(kind: add ? .glow : .blend, z: z, x: Float(p.x), y: Float(p.y)); i.fx = f; i.c = F4(c.x, c.y, c.z, min(1.5, a)); i.k = k; i.s = s; i.turn = turn; items.append(i)
    }
    private func object(_ id: String, _ k: Int, _ p: Vec2, _ h: Double, z: Float? = nil, scale: Float = 1, tint: F4 = .zero, alpha: Float = 1, lit: Bool = true, paint: F3? = nil) {
        let q = plane(p, h); guard abs(q.x - camera.x) < view.x / 2 + 1.5, abs(q.y - camera.y) < view.y / 2 + 1.5 else { return }
        var i = WatchItem(kind: .body, z: z ?? depth(p), x: Float(q.x), y: Float(q.y), sheet: WatchObjects.file, key: WatchObjects.key(id, k)); i.sx = scale; i.sy = scale; i.tint = tint; i.alpha = alpha
        if let c = paint { i.light = Self.paint(c) } else if lit { let l = WatchLight.body(p, mood, lamps, hero: false); i.light = F4(max(0.85, l.x), max(0.85, l.y), max(0.85, l.z), 0) }
        items.append(i)
    }
    /// Un obiect alb ia culoarea din lumină, deci conturul lui închis rămâne închis.
    private static func paint(_ c: F3) -> F4 { F4(c.x * c.x, c.y * c.y, c.z * c.z, 0) }
    private func body(_ sheet: String, _ dir: Int, _ pose: SpritePose, _ p: Vec2, lift: Double = 0, sx: Float = 1, sy: Float = 1, hero: Bool = false, flash: Float = 0, tint: F4 = .zero, dissolve: Float = 0, alpha: Float = 1, shade: Float = 1, z: Float? = nil, most: Float = 1.12, pure: Float = 0) {
        let q = plane(p); guard abs(q.x - camera.x) < view.x / 2 + 3, abs(q.y - camera.y) < view.y / 2 + 4 else { return }
        let key = Sheet.key(dir, pose), l = WatchLight.body(p, mood, lamps, hero: hero, most: most, pure: pure)
        if shade > 0.02 { var s = WatchItem(kind: .shadow, z: 12, x: Float(q.x), y: Float(q.y), sheet: sheet, key: key); s.sx = sx; s.sy = sx; s.alpha = 0.5 * shade * alpha * (1 - dissolve); items.append(s) }
        var i = WatchItem(kind: .body, z: z ?? depth(p), x: Float(q.x), y: Float(q.y + lift * Double(Iso.up.y)), sheet: sheet, key: key)
        i.sx = sx; i.sy = sy; i.light = F4(l.x, l.y, l.z, flash); i.tint = tint; i.dissolve = dissolve; i.alpha = alpha
        if rich {
            // lampa care contează cel mai mult aici; lumina din creștetul eroului nu îi conturează marginea
            var best: Float = 0.06
            for k in lamps {
                let d = plane(k.p, Double(k.h)) - plane(p, 0.6), m = Float((d.x * d.x + d.y * d.y).squareRoot()), near = max(0, 1 - Float(k.p.distance(p)) / k.r), s = near * max(k.c.x, k.c.y, k.c.z); if m < 0.45 || s <= best { continue }
                best = s; i.rim = F4(Float(d.x) / m, Float(d.y) / m, min(1, 0.35 + s), 0); i.glow = k.c * min(1.3, 0.5 + near)
            }
            let g = SIMD2(Float(p.x), Float(p.y)), w = lift > 0 ? 0 : WatchLight.puddle(g, WatchLight.wet(sim.mission.zone)) * (1 - dissolve) // oglindirea din baltă
            // imaginea răsturnată cade spre privitor, cam doi pași: are nevoie de podea liberă până acolo, altfel ar ieși în bucăți de sub marginea ei
            if w > 0.05, [0.5, 1, 1.5, 2].allSatisfy({ (d: Double) -> Bool in let e = Vec2(p.x + d * 0.7071, p.y + d * 0.7071); return sim.dungeon.walkable(e) }) { var m = i; m.z = 11; m.sy = -sy; m.alpha = 0.34 * w * alpha; m.y = Float(q.y); m.rim = .zero; items.append(m) }
        }
        items.append(i)
    }

    private func light() {
        let h = sim.hero, f = 1 + 0.035 * sin(time * 9.1) + 0.025 * sin(time * 14.7); lamps.removeAll(keepingCapacity: true)
        lamps.append(WatchLight.Lamp(h.pos, h: 1.3, radius: 5.2, (rich ? mood.hero * F3(1.3, 0.96, 0.62) : mood.hero) * (h.alive ? f : max(0.25, 1 - Float(h.deadT) * 0.6))))
        var l: [(Float, WatchLight.Lamp)] = []
        for q in flashes { let k = 1 - q.t / q.dur; l.append((3 * q.power, .init(q.p, h: 1, radius: q.r, q.c * (q.power * k * k)))) }
        for t in sim.telegraphs where !t.peaceful && !t.hitsEnemies { let k = Float(min(1, t.t / max(0.05, t.duration))); l.append((rich ? 0.3 : 2 + k, .init(t.pos, h: 0.5, radius: 2.4, F3(0.95, 0.14, 0.07) * ((0.35 + 0.6 * k) * (rich ? 0.3 : 1))))) }
        for p in sim.projectiles { l.append((1.6, .init(p.pos, h: 0.7, radius: 2, (p.hostile ? F3(1, 0.4, 0.2) : elementColor(p.element)) * 0.55))) }
        for z in sim.zones { l.append((1.4, .init(z.pos, h: 0.5, radius: Float(z.radius) * 1.8 + 0.6, zoneColor(z.kind) * 0.6 * Float(min(1, z.life * 2))))) }
        for w in sim.wisps { l.append((1.3, .init(w.pos, h: 1, radius: 3, F3(1, 0.75, 0.4) * 0.5))) }
        for p in sim.pulses where p.r > 0.05 { l.append((1.8, .init(p.pos, h: 0.6, radius: Float(p.r) + 1.5, theme.accent * 0.4))) }
        for p in sim.pickups { switch p.kind { case .item(let i) where i.rarity != .comun: l.append((1.2, .init(p.pos, h: 0.8, radius: 2.4, rarityColor(i.rarity) * 0.6))); case .relic: l.append((1.2, .init(p.pos, h: 0.8, radius: 2.4, F3(0.35, 1, 0.9) * 0.6))); default: break } }
        // felinarele scenei pâlpâie; se aprind treptat când intră în cadru
        for (k, q) in info.lamps.enumerated() {
            let p = Vec2(q.x, q.y), d = plane(p) - camera, m = Float(max(abs(d.x) / (view.x / 2 + 1.8), abs(d.y) / (view.y / 2 + 1.8))); if m >= 1 { continue }
            let g = 1 + 0.12 * sin(time * 7.3 + Float(k) * 2.1) * sin(time * 3.1 + Float(k)); l.append((1 - m, .init(p, h: Float(q.h), radius: min(3.4, Float(q.radius)), F3(Float(q.r), Float(q.g), Float(q.b)) * (0.42 * g * min(1, (1 - m) * 2.5)))))
        }
        l.sort { $0.0 > $1.0 }; lamps += l.prefix(limit(WatchLight.rich, WatchLight.lamps, 3, 2) - 1).map(\.1)
        solids.removeAll(keepingCapacity: true); guard rich else { return }
        if h.alive { solids.append(F4(Float(h.pos.x), Float(h.pos.y), 0.3, 1.1)) }
        for e in sim.enemies.filter(\.alive).sorted(by: { $0.pos.distance(h.pos) < $1.pos.distance(h.pos) }).prefix(WatchLight.bodies - 1) { solids.append(F4(Float(e.pos.x), Float(e.pos.y), max(0.28, Float(e.def.radius * e.scale)), e.boss == nil ? 1.1 : 2.2)) }
    }

    private func build(_ dt: Double) {
        items.removeAll(keepingCapacity: true); light()
        for (k, p) in info.pieces.enumerated() {
            let s = Double(Stage.scale), c = plane(Vec2(info.x, info.y)), x = c.x + (Double(p.bx) + Double(p.w) / 2 - Double(info.width) / 2) / s, y = c.y + (Double(info.height) / 2 - Double(p.by) - Double(p.h) / 2) / s
            guard abs(x - camera.x) < view.x / 2 + Double(p.w) / 2 / s, abs(y - camera.y) < view.y / 2 + Double(p.h) / 2 / s else { continue }
            var i = WatchItem(kind: .piece, z: 100 + Float(p.depth) * 4, x: Float(x), y: Float(y)); i.key = k; items.append(i)
        }
        floorMarks(); fighters(dt); things(); effects(); overlay(); thin()
    }
    /// Cel mult atâtea lucruri într-un cadru. Scena îi cere lui SpriteKit memorie pentru atâtea înainte de luptă;
    /// dacă ar avea nevoie de mai multă pe parcurs, aplicația s-ar putea închide (DECISIONS.md).
    public static let most = 220
    /// Când sunt prea multe, pleacă întâi praful, apoi scânteile, cuburile și luminile. Personajele, avertizările și cifrele rămân.
    private func thin() {
        var extra = items.count - Self.most; if extra <= 0 { return }
        let cubes = (0..<3).map { WatchObjects.key("cub", $0) }
        func rank(_ i: WatchItem) -> Int {
            switch i.kind {
            case .glow: return i.fx != .glow ? 3 : i.z == 320 ? 0 : i.s.x < 0.2 ? 1 : 3
            case .body: return i.sheet == WatchObjects.file && cubes.contains(i.key) ? 2 : 4
            default: return 4
            }
        }
        let ranks = items.map(rank)
        var drop = [Bool](repeating: false, count: items.count)
        for r in 0..<4 where extra > 0 { for k in items.indices where extra > 0 && ranks[k] == r { drop[k] = true; extra -= 1 } }
        var k = -1; items.removeAll { _ in k += 1; return drop[k] }
        if items.count > Self.most { items.removeLast(items.count - Self.most) }
    }
    /// Umbre, avertizări, bălți, mecanicile zonei: tot ce stă pe podea.
    private func floorMarks() {
        if sim.tide > 0 { var i = WatchItem(kind: .flood, z: 5, x: 0, y: 0); i.alpha = Float(sim.tide); i.c = F4(theme.liquid.x, theme.liquid.y, theme.liquid.z, 1); items.append(i) }
        for z in sim.zones {
            let c = zoneColor(z.kind), f = Float(min(1, min(z.life * 1.5, (z.maxLife - z.life) * 5 + 0.2))), p = plane(z.pos), r = Float(z.radius), s = WFX.disc(r * 1.15), d = Float(z.id % 17)
            fx(.fog, p, 14, z.kind == .fire ? F3(0.05, 0.02, 0.01) : z.kind == .poison ? F3(0.2, 0.4, 0.04) : c * 0.5, 0.85 * f, F4(d, 0, 0, r * 1.15), s, add: false)
            fx(.ring, p, 15, c, 0.75 * f, F4(0.12, 4, 0, r), WFX.disc(r))
            switch z.kind {
            case .fire: for k in 0..<min(7, 2 + Int(r * 3.5)) { let a = Double(k) * 2.4 + Double(z.id), q = Double(r) * 0.8 * (Double(k) / 7).squareRoot(), b = z.pos + Vec2.fromAngle(a) * q, t: Float = 0.42 * f; fx(.flame, plane(b), depth(b) - 1, F3(1, 0.36, 0.05), 0.9 * f, F4(Float(k) * 3 + d, 0, 0, 0), F4(0.24, t, 0, t)) }
            case .frost: fx(.sigil, p, 15, c, 0.6 * f, F4(1, 0, 0.3, r), WFX.disc(r))
            case .poison: for k in 0..<3 { let u = Shade.fract(time * 0.7 + Float(k) * 0.37), a = Double(k) * 2.1 + Double(z.id), b = z.pos + Vec2.fromAngle(a) * Double(r) * 0.55; fx(.dome, plane(b, Double(u) * 0.4), depth(b), F3(0.55, 1, 0.2), (1 - u) * f, .zero, F4(0.1 + 0.08 * u, 0.1 + 0.08 * u, 0, 0)) }
            case .heal: fx(.sigil, p, 15, c, 0.75 * f, F4(2, 0, time * 0.4, r), WFX.disc(r))
            }
        }
        for t in sim.telegraphs {
            let k = Float(min(1, t.t / max(0.05, t.duration))), mine = t.hitsEnemies, a: Float = (t.harmless && !mine ? 0.7 : 1) * min(1, Float(t.t) * 8), p = plane(t.pos)
            let c = mine ? F3(0.36, 0.86, 1) : t.peaceful ? F3(1, 0.62, 0.15) : t.wild ? F3(1, 0.42, 0.04) : t.harmless ? F3(1, 0.36, 0.08) : F3(1, 0.2, 0.13)
            switch t.shape {
            case .circle(let r):
                // conturul închis de dedesubt îl scoate în evidență și pe o podea roșie sau portocalie
                if !mine, !t.peaceful, !t.harmless || t.wild { let q = Float(r) + 0.07; fx(.ring, p, 15.8, F3(0.06, 0, 0.02), 0.75 * a, F4(min(1, 0.26 / q), 4, 0, q), WFX.disc(q), add: false) }
                fx(.circle, p, 16, c, a, F4(k, 0, 0, Float(r)), WFX.disc(Float(r)), add: false)
            case .cone(let r, let w): fx(.cone, p, 16, c, a, F4(k, Float(w) / 2, Float(t.angle), Float(r)), WFX.cone(r, t.angle, w), add: false)
            case .rect(let l, let w): fx(.rect, p, 16, c, a, F4(k, Float(w), Float(t.angle), Float(l)), WFX.rect(l, w, t.angle), add: false)
            }
        }
        let kind = sim.mechanic.kind
        for v in sim.vents {
            let hot = sim.telegraphs.first { $0.wild && $0.pos == v.pos }.map { Float($0.t / $0.duration) } ?? 0, p = plane(v.pos)
            switch kind {
            case .spori: let k = Float(1 - max(0, v.cd) / max(0.1, sim.mechanic.every)); object("basica", 0, v.pos, 0, scale: hot > 0 ? 1.25 + 0.07 * sin(time * 40) : (0.5 + 0.5 * k) * (1 + 0.04 * sin(time * 2 + Float(v.id)))); if k > 0.9 { fx(.glow, p, 13, F3(0.75, 0.95, 0.3), 0.35, .zero, F4(0.9, 0.6, 0, 0)) }
            case .guri: object("gura", 0, v.pos, 0, z: 13); fx(.glow, p, 13.5, F3(1, 0.4, 0.08), 0.3 + 0.7 * hot, .zero, F4(0.7, 0.45, 0, 0)); if hot > 0.3 { fx(.flame, p, depth(v.pos), F3(1, 0.36, 0.05), hot, F4(Float(v.id), 0, 0, 0), F4(0.3, 0.45 * hot, 0, 0.45 * hot)) }
            case .glife:
                for q in [v.pos] + (v.partner.map { [$0] } ?? []) { object("glifa", 0, q, 0, z: 13); fx(.sigil, plane(q), 14, F3(0.6, 0.55, 1), 0.4 + 0.6 * hot, F4(1, 0, time * (0.4 + 3 * hot), 0.55), WFX.disc(0.55)) }
                if let o = v.partner { let q = plane(o); beam(p, q, 0.05 + 0.05 * hot, F3(0.55, 0.5, 1), 0.3 + 0.5 * hot, 13.8, seed: Float(v.id)) }
            default: break
            }
        }
        for h in sim.hands {
            let l = Float(h.length), p = plane(h.pos), n = WatchObjects.count("limba"), k = Int((h.angle / (2 * .pi) * Double(n)).rounded())
            fx(.ring, p, 13, F3(1, 0.8, 0.35), 0.35, F4(0.03, 4, 0, l), WFX.disc(l))
            // partea spre care se rotește e luminată, ca să se vadă din ce sens vine
            fx(.slash, p, 13.5, F3(1, 0.72, 0.28), 0.5, F4(1, 0.35 * (h.rate > 0 ? -1 : 1), Float(h.angle) + (h.rate > 0 ? 0.35 : -0.35), l), WFX.cone(Double(l), h.angle + (h.rate > 0 ? 0.35 : -0.35), 0.7))
            object("butuc", 0, h.pos, 0); object("limba", k, h.pos, 0, z: depth(h.pos + Vec2.fromAngle(h.angle) * Double(l) * 0.5) + 0.5, scale: l / WatchObjects.hand)
        }
        for p in sim.pulses where p.r > 0.05 {
            let c = theme.accent, f = min(1, Float((p.reach - p.r) / 2)), r = Float(p.r), q = plane(p.pos), w = min(1, 0.45 / r)
            fx(.ring, q, 15, F3(0.04, 0, 0.02), 0.85 * f, F4(w, 4, 0, r), WFX.disc(r), add: false); fx(.ring, q, 15.5, c, f, F4(min(1, 0.22 / r), 4, 0, r + 0.12), WFX.disc(r + 0.12)); fx(.ring, q, 15.5, c, 0.5 * f, F4(min(1, 0.1 / max(0.1, r - 0.4)), 4, 0, max(0.1, r - 0.4)), WFX.disc(max(0.1, r - 0.4)))
        }
        for t in sim.traps { let on = t.t > sim.data.rules.modes.trapArm; object("capcana", 0, t.pos, 0, z: 17, alpha: on ? 1 : 0.55); if on { fx(.ring, plane(t.pos), 16, F3(1, 0.3, 0.15), 0.75, F4(0.12, 2.6, time, Float(sim.data.rules.modes.trapReach)), WFX.disc(Float(sim.data.rules.modes.trapReach))) } }
    }
    private func beam(_ a: SIMD2<Double>, _ b: SIMD2<Double>, _ w: Float, _ c: F3, _ alpha: Float, _ z: Float, seed: Float) {
        let d = b - a, l = Float((d.x * d.x + d.y * d.y).squareRoot()); guard l > 0.02 else { return }
        fx(.band, (a + b) / 2, z, c, alpha, F4(seed, 0, 0, l), F4(l / 2, w, 0, 0), turn: Float(atan2(d.y, d.x)))
    }

    private func fighters(_ dt: Double) {
        let h = sim.hero, H = SpritePose.hero.count; _ = H
        // eroul
        let moving = h.vel.length > 0.4; me.idle += dt; if moving { me.walk += dt * h.vel.length * 0.5 }
        let dir = Sprites.direction(h.rolling ? h.rollDir.angle : h.facing), roll = sim.data.progression.hero.rollTime
        let pose: SpritePose = !h.alive ? .die(min(2, Int(h.deadT * 5))) : h.rolling ? .roll(min(5, max(0, Int(h.rollT / roll * 6)))) : h.swinging ? .attack(combo: h.combo % 3, frame: min(5, Int(h.swingT / max(0.05, h.swingDuration) * 6))) : h.drawT > 0 ? .shoot(h.drawT > 0.12 ? 0 : 1) : castT > 0 ? .cast(min(2, Int((0.5 - castT) * 6))) : moving ? .walk(Int(me.walk * 8) % 8) : .idle(Int(me.idle * 5) % 4)
        // dâra de siluete a rostogolirii
        ghostT -= dt; if h.rolling, ghostT <= 0, tier < 2 { ghostT = 0.05; ghosts.append((h.pos, Sheet.key(dir, pose), 0)) }
        for i in ghosts.indices.reversed() { ghosts[i].2 += Float(dt) * 4.5; if ghosts[i].2 >= 1 { ghosts.remove(at: i) } }
        for g in ghosts { let q = plane(g.0); var i = WatchItem(kind: .body, z: depth(g.0) - 0.5, x: Float(q.x), y: Float(q.y), sheet: Self.hero, key: g.1); i.tint = F4(0.55, 0.85, 1, 0.85); i.alpha = 0.42 * (1 - g.2); items.append(i) }
        let hurt = Float(max(0, h.hurtFlash)) > 0 ? Float(0.55) : 0, blink: Float = h.alive && h.invulnerable > 0 && !h.rolling && Int(sim.time * 12) % 2 == 0 ? 0.55 : 1, dead = h.alive ? 0 : max(0, Float(h.deadT) - 0.6) * 1.2
        let tint = hurt > 0 ? F4(1, 0.15, 0.1, hurt) : h.shield > 0 ? F4(0.62, 0.8, 1, 0.18) : h.hasteT > 0 ? F4(1, 0.85, 0.3, 0.14) : .zero
        // un boss care ar acoperi eroul îl lasă în față: altfel nu se vede unde ești
        let ahead = sim.enemies.filter { e in guard e.boss != nil, e.alive, depth(e.pos) > depth(h.pos) else { return false }; let d = plane(h.pos) - plane(e.pos), k = max(1, e.scale); return abs(d.x) < 2.2 * k && d.y < 2.8 * k }.map { depth($0.pos) + 0.5 }.max()
        body(Self.hero, dir - (h.alive ? 0 : dir % 2), pose, h.pos, sx: 1 + 0.07 * heroHit, sy: 1 - 0.09 * heroHit, hero: true, flash: heroHit * 0.5, tint: tint, dissolve: min(1, dead), alpha: blink, z: ahead)
        let p = plane(h.pos)
        fx(.ring, p, 13, mood.hero, h.alive ? 0.5 : 0, F4(0.16, 4, 0, 0.5), WFX.disc(0.5))
        if h.shield > 0 { fx(.dome, plane(h.pos, 0.62), depth(h.pos) + 0.3, F3(0.62, 0.8, 1), 0.55, .zero, F4(0.85, 0.95, 0, 0)) }
        if h.reflectT > 0 { fx(.ring, plane(h.pos, 0.5), depth(h.pos) + 0.3, F3(0.7, 0.92, 1), 0.9, F4(0.16, 2, time * 5, 0.95), WFX.disc(0.95)) }
        if h.thornsT > 0 { fx(.sigil, p, 15, F3(0.95, 0.4, 0.2), 0.8, F4(1, 0, time * 1.4, 1.1), WFX.disc(1.1)) }
        if h.whirlT > 0 { for k in 0..<2 { fx(.ring, plane(h.pos, 0.3 + 0.4 * Double(k)), depth(h.pos) + 0.3, F3(0.72, 0.52, 0.95), 0.7, F4(0.35, 1.5, -time * 9 + Float(k) * 3, 1.6 + 0.4 * Float(k)), WFX.disc(1.6 + 0.4 * Float(k))) } }
        if h.warpT > 0 { fx(.ring, p, 15, F3(0.55, 0.9, 1), 0.7, F4(0.08, 2.6, -time * 0.7, 1.4), WFX.disc(1.4)) }
        if let v = sim.stats.all[.aura], v > 0, h.alive { fx(.ring, p, 14.5, F3(1, 0.4, 0.08), 0.5, F4(0.1, 4, 0, 2.2), WFX.disc(2.2)); fx(.fog, p, 14.4, F3(1, 0.3, 0.05), 0.3, F4(3, 0, 0, 2.2), WFX.disc(2.2)) }
        if h.rollCD > 0.05, h.alive { fx(.bar, plane(h.pos) - SIMD2(0, 0.3), 90, F3(1, 0.8, 0.4), 0.95, F4(Float(max(0.02, 1 - h.rollCD / max(0.1, sim.stats.rollCooldown))), 5.5, 0, 0), F4(0.36, 0.065, 0, 0), add: false) }

        // dușmanii
        for k in actors.keys { actors[k]!.seen = false }
        for e in sim.enemies where e.alive {
            var a = actors[e.id] ?? Actor(born: clock); a.seen = true
            let v = e.vel.length, was = a.pos; _ = was; a.idle += dt; if v > 0.2 { a.walk += dt * v * 0.55 }; a.hit = max(0, a.hit - Float(dt) * 6)
            a.wind = e.state == .windup ? a.wind + dt : 0; a.act = e.state == .act || (e.state == .recover && a.act < 0.22) ? a.act + dt : 0
            a.dir = Sprites.direction(e.facing); a.pos = e.pos; a.scale = Float(e.scale); a.sheet = Self.sheet(e); a.flying = e.flying; a.lift = e.flying ? 0.55 + sin(clock * 3 + Double(e.id)) * 0.12 : 0; a.elite = e.elite != nil; a.boss = e.boss != nil
            actors[e.id] = a
            if e.state == .burrowed { fx(.fog, plane(e.pos), 14, theme.floor * 0.6, 0.9, F4(time, 0, 0, 0.7), WFX.disc(0.7), add: false); fx(.ring, plane(e.pos), 15, F3(1, 0.55, 0.3), 0.6, F4(0.14, 4, 0, 0.55), WFX.disc(0.55)); continue }
            let pose: SpritePose = a.act > 0 ? .strike(a.act < 0.1 ? 0 : 1) : e.state == .windup ? .windup(e.t > e.windup * 0.55 ? 0 : 1) : v > 0.2 || a.flying ? .walk(Int((a.flying ? a.idle * 0.9 : a.walk) * 8 + Double(e.id)) % 8) : .idle((Int(a.idle * 4.5) + e.id) % 4)
            // apare din podea, tremură înainte să lovească, se turtește când e lovit; bossul e mare și lovit des, deci abia clipește
            let soft: Float = a.boss ? 0.2 : 1
            let grow = e.state == .spawning ? Float(max(0.05, 1 - e.t / 0.55)) : 1, ready = e.state == .windup ? Float(1 - max(0, e.t) / max(0.05, e.windup)) : 0, jig = ready > 0.5 ? 0.022 * sin(time * 55) : 0
            let cold = e.freezeT > 0 || e.frostT > 0; var tint = cold ? F4(0.4, 0.85, 1, e.freezeT > 0 ? 0.65 : 0.38) : e.burnT > 0 ? F4(1, 0.45, 0.1, 0.34 + 0.1 * sin(time * 12)) : e.poisonT > 0 ? F4(0.5, 1, 0.2, 0.34) : ready > 0 && !(sim.telegraphs.first { $0.owner == e.id }?.peaceful ?? false) ? F4(1, 0.28, 0.12, 0.32 * ready) : e.shade ? F4(0.5, 0.3, 0.8, 0.5) : .zero
            if a.boss { tint.w *= 0.22 } // corpul mare și-ar pierde culorile
            body(a.sheet, a.dir, pose, e.pos + Vec2(Double(jig), -Double(jig)), lift: a.lift, sx: a.scale * (1 + soft * 0.14 * a.hit) * (0.7 + 0.3 * grow), sy: a.scale * (1 - soft * 0.13 * a.hit + 0.06 * ready) * grow, flash: a.boss ? a.hit * a.hit * 0.012 : max(e.flash > 0 ? 0.14 : 0, a.hit * a.hit * 0.42), tint: tint, dissolve: e.state == .spawning ? max(0, 0.7 - grow) : 0, shade: a.flying ? 0.7 : 1, most: a.boss ? 0.95 : 1.12, pure: a.boss ? 0.7 : 0.25)
            let q = plane(e.pos), rad = Float(e.radius)
            if a.elite { fx(.sigil, q, 14, F3(1, 0.72, 0.2), 0.9, F4(1, 0, time * 0.8, rad * 1.9), WFX.disc(rad * 1.9)) }
            if e.ward > 0 || e.cut > 0 { fx(.dome, plane(e.pos, 0.55), depth(e.pos) + 0.3, F3(1, 0.7, 0.3), 0.8, .zero, F4(rad * 1.7, rad * 1.9, 0, 0)) }
            if e.freezeT > 0 { object("cristal", e.id, e.pos + Vec2(0.25, 0.25), 0, scale: 0.8) }
            if e.hp < e.maxHP, !a.boss { let y = 1.42 * e.scale + a.lift; fx(.bar, plane(e.pos, y), 300, a.elite ? F3(1, 0.68, 0.2) : F3(0.95, 0.24, 0.2), 1, F4(Float(max(0.02, e.hp / e.maxHP)), 5.2, 0, 0), F4(0.36, 0.07, 0, 0), add: false) }
            if e.state == .stunned { fx(.ring, plane(e.pos, 1.25 * e.scale), depth(e.pos) + 0.4, F3(1, 0.9, 0.4), 0.95, F4(0.35, 1.1, time * 6, 0.36), WFX.disc(0.36)) }
        }
        for (id, a) in actors where !a.seen { actors[id] = nil; if corpses.count < 8, !a.sheet.isEmpty { corpses.append(Corpse(a: a)) } }
        for c in corpses { let dur: Float = c.a.boss ? 1.5 : 0.75, k = c.t / dur; body(c.a.sheet, c.a.dir / 2 * 2, .die(min(2, Int(k * 5))), c.a.pos, lift: c.a.lift * Double(max(0, 1 - k * 2.5)), sx: c.a.scale, sy: c.a.scale, flash: max(0, 1 - k * 6), dissolve: smooth(0.3, 1, k)) }
        if let e = sim.echo { // silueta rece care calcă pe urmele tale
            let on: Float = e.live ? (e.rest > 0 ? 0.45 : 1) : 0.25; body(Self.hero, Sprites.direction(e.facing), .walk(Int(clock * 9) % 8), e.pos, tint: F4(0.35, 1, 0.88, 0.9), alpha: 0.62 * on, shade: 0); fx(.ring, plane(e.pos), 15, F3(0.6, 1, 0.92), 0.8 * on, F4(0.2, 4, 0, Float(sim.mechanic.size)), WFX.disc(Float(sim.mechanic.size)))
        }
        if let a = sim.ally, a.alive { fx(.ring, plane(a.pos), 13, F3(1, 0.8, 0.35), 0.8, F4(0.14, 4, 0, 0.6), WFX.disc(0.6)) }
    }

    private func things() {
        for p in sim.projectiles {
            let q = plane(p.pos, 0.65), ahead = plane(p.pos + p.vel.normalized, 0.65) - q, a = Float(atan2(ahead.y, ahead.x)), c = p.hostile ? mix(elementColor(p.element == .physical ? .fire : p.element), F3(1, 0.4, 0.2), 0.45) : p.element == .physical ? F3(1, 0.85, 0.55) : elementColor(p.element), l: Float = p.hostile ? 0.62 : 0.8, z = depth(p.pos)
            fx(.streak, q - SIMD2(Double(cos(a) * l), Double(sin(a) * l)), z - 0.3, c, 0.95, F4(Float(p.id % 13), 0, 0, 0), F4(l, p.hostile ? 0.26 : 0.16, 0, 0), turn: a)
            if p.hook || (!p.hostile && !p.wisp && p.element != .fire) { let n = WatchObjects.count("sageata"), k = Int((p.vel.angle / (2 * .pi) * Double(n)).rounded()); object(p.hook ? "carlig" : "sageata", k, p.pos, 0.65, lit: false) }
            else { fx(.glow, q, z - 0.2, c, 0.9, .zero, F4(0.55, 0.55, 0, 0)); object("sfera", Int(clock * 12) + p.id, p.pos, 0.65, scale: Float(p.radius) * 3.6 + 0.12, paint: mix(c, F3(1, 1, 1), 0.35)); if p.hostile { fx(.ring, plane(p.pos), 14, F3(1, 0.3, 0.15), 0.55, F4(0.3, 4, 0, 0.28), WFX.disc(0.28)) } }
        }
        for p in sim.pickups {
            let hop = max(0, 0.45 - p.age) * 2 * p.age * 4, y = 0.3 + 0.06 * sin(clock * 3 + Double(p.id)) + hop, k = Int(clock * 5) + p.id
            func ray(_ c: F3, _ tall: Float, _ sign: Float) { let q = plane(p.pos); fx(.shaft, q, depth(p.pos) - 0.4, c, 0.85, F4(Float(p.id % 9), 0, 0, 0), F4(0.3, tall / 2, 0, tall / 2)); fx(.sigil, q, 14, c, 0.85, F4(sign, 0, time * 0.7, 0.75), WFX.disc(0.75)); fx(.glow, plane(p.pos, y), depth(p.pos) - 0.3, c, 0.5, .zero, F4(0.6, 0.6, 0, 0)) }
            switch p.kind {
            case .coin: object("moneda", Int(clock * 9) + p.id, p.pos, y)
            case .arrows: object("sageti", k, p.pos, y)
            case .heart: fx(.glow, plane(p.pos, y), depth(p.pos) - 0.3, F3(1, 0.3, 0.4), 0.5, .zero, F4(0.45, 0.45, 0, 0)); object("inima", k, p.pos, y, scale: 1 + 0.08 * sin(time * 6))
            case .essence: fx(.glow, plane(p.pos, y), depth(p.pos) - 0.3, F3(0.35, 0.85, 1), 0.5, .zero, F4(0.4, 0.4, 0, 0)); object("esenta", k, p.pos, y)
            case .relic: ray(F3(0.35, 1, 0.9), 3.4, 2); object("relicva", k, p.pos, y + 0.2)
            case .item(let i): if i.rarity != .comun { ray(rarityColor(i.rarity), i.rarity >= .unic ? 4 : 2.8, i.rarity >= .unic ? 2 : 1) }; object("prada_" + i.rarity.rawValue, k, p.pos, y + 0.12)
            }
        }
        for w in sim.wisps { fx(.glow, plane(w.pos, w.totem ? 0.8 : 1.1), depth(w.pos) - 0.2, F3(1, 0.72, 0.35), 0.7, .zero, F4(0.8, 0.8, 0, 0)); if w.totem { object("totem", 0, w.pos, 0) } else { object("licar", Int(clock * 6), w.pos, 1.1 + 0.1 * sin(clock * 4)) } }
        for s in spikes where s.t >= s.delay { let k = (s.t - s.delay) / s.dur, g = min(1, k * 7) * (1 + 0.25 * sin(min(1, k * 7) * .pi)), q = plane(s.p); guard abs(q.x - camera.x) < view.x / 2 + 1 else { continue }; var i = WatchItem(kind: .body, z: depth(s.p), x: Float(q.x), y: Float(q.y), sheet: WatchObjects.file, key: WatchObjects.key(s.id, s.k)); i.sx = s.s * (0.6 + 0.4 * min(1, g)); i.sy = s.s * g; i.tint = s.tint; i.dissolve = smooth(0.7, 1, k); items.append(i) }
        for b in sim.beams {
            let c = sim.enemies.first { $0.id == b.owner }.map { $0.boss.map { SceneComposer.bossTone($0.id) } ?? elementColor(.shadow) } ?? F3(0.75, 0.25, 1), u = Vec2.fromAngle(b.angle), a = plane(b.pos + u * 0.6, 0.7), e = plane(b.pos + u * b.length, 0.7), w = Float(b.width) * (0.75 + 0.08 * sin(time * 40))
            fx(.rect, plane(b.pos), 16, F3(1, 0.2, 0.13), 0.7, F4(1, Float(b.width), Float(b.angle), Float(b.length)), WFX.rect(b.length, b.width, b.angle), add: false); beam(a, e, w * 1.7, c, 0.8, 252, seed: 1); beam(a, e, w * 0.7, mix(c, F3(1, 1, 1), 0.7), 1, 253, seed: 5)
        }
        if let g = sim.lesson?.goal { let c = F3(1, 0.8, 0.4), q = plane(g), b = 0.75 + 0.25 * sin(time * 5); fx(.shaft, q, depth(g) + 1, c, b, F4(1, 0, 0, 0), F4(0.6, 2.4, 0, 2.4)); fx(.sigil, q, 15, c, 0.95, F4(2, 0, time * 0.8, 0.95), WFX.disc(0.95)); fx(.glow, q, 14, c, 0.8 * b, .zero, F4(1.5, 0.95, 0, 0)) }
    }

    private func effects() {
        for l in slashes {
            let k = l.t / max(0.05, l.dur), e = min(1, k * 1.7), go = 1 - (1 - e) * (1 - e), fade = 1 - smooth(0.5, 0.95, k), p = plane(l.p, 0.55); if k < 0.1 { continue }
            if l.spear { let u = Vec2.fromAngle(Double(l.a)), a = plane(l.p + u * 0.25, 0.6), b = plane(l.p + u * Double(l.r * min(1.05, go * 1.15)), 0.6), d = b - a; fx(.streak, (a + b) / 2, 250, l.c, fade, F4(3, 0, 0, 0), F4(Float((d.x * d.x + d.y * d.y).squareRoot()) / 2, 0.34, 0, 0), turn: Float(atan2(d.y, d.x))); continue }
            let s = WFX.cone(Double(l.r), Double(l.a), Double(abs(l.half) * 2))
            fx(.slash, p, 249, l.c * 0.4, 0.55 * fade, F4(go, l.half, l.a, l.r), s, add: false); fx(.slash, p, 250, l.c, 0.62 * fade, F4(go, l.half, l.a, l.r), s)
            if let x = l.extra, tier < 2 { let R = l.r * 1.12; fx(.slash, p, 251, x, 0.4 * fade, F4(go, l.half, l.a, R), WFX.cone(Double(R), Double(l.a), Double(abs(l.half) * 2))) }
        }
        for m in marks where m.t >= m.delay {
            let k = (m.t - m.delay) / m.dur, e = 1 - (1 - k) * (1 - k), rad = mix(m.r0, m.r1, e), a = m.a * min(1, k * 9) * (1 - smooth(m.hold, 1, k)), p = plane(m.p, Double(m.h)), z: Float = m.front ? 260 : 18
            switch m.f {
            case .flame, .shaft: let t = m.tall * min(1, k * 6 + 0.3) / 2; fx(m.f, p, depth(m.p) + 0.2, m.c, a, m.k, F4(rad * (m.f == .shaft ? 1.5 : 1), t, 0, t), add: m.add)
            case .dome, .glow: fx(m.f, p, z, m.c, a, m.k, F4(rad, rad, 0, 0), add: m.add)
            case .band: beam(p, plane(Vec2(Double(m.k.x), Double(m.k.y)), 0.7), rad * (1 - k * 0.6), m.c, a, z, seed: m.k.x)
            case .ring: fx(.ring, p, z, m.c, a, F4(m.k.x * (1 - k) + 0.05, m.k.y, 0, rad), WFX.disc(rad), add: m.add)
            default: fx(m.f, p, m.f == .fog ? 14 : z, m.c, a, F4(m.k.x, m.k.y, m.k.z + m.spin * m.t, rad), WFX.disc(rad), add: m.add)
            }
        }
        for b in bits {
            let q = Vec2(Double(b.p.x), Double(b.p.z)), f = min(1, b.life / (b.max * 0.5)); if b.glow { let p = plane(q, Double(b.p.y)); fx(.glow, p, depth(q) + 0.5, b.c, 0.85 * f, .zero, F4(0.13, 0.13, 0, 0)) }
            object("cub", b.size, q, Double(b.p.y), z: depth(q) + 0.6, scale: b.s * (0.35 + 0.65 * f), paint: b.c)
        }
        for n in pops {
            let k = n.t / 0.7, up = Double(1 - (1 - k) * (1 - k)) * 0.55, pop = n.size * (k < 0.14 ? 0.7 + 4 * k : max(1, 1.26 - (k - 0.14) * 2)), a = 1 - smooth(0.65, 1, k), w = 0.235 * pop, q = plane(n.p, Double(n.h) + up), x0 = Float(q.x) + n.dx - w * Float(n.text.count - 1) / 2
            for (j, d) in n.text.enumerated() { var i = WatchItem(kind: .body, z: 400 + n.t, x: x0 + w * Float(j), y: Float(q.y), sheet: WatchObjects.file, key: WatchObjects.key("cifra", d)); i.sx = pop; i.sy = pop; i.light = Self.paint(n.c); i.alpha = a; items.append(i) }
        }
    }
    /// Praful viu al zonei, ceața din prim-plan, săgețile de la margine.
    private func overlay() {
        let rise: Float = sim.mission.zone == "forja" ? 0.55 : sim.mission.zone == "ghetar" ? -0.5 : 0.14, c = mix(theme.accent, F3(1, 1, 1), 0.35)
        if tier < 2 { for (k, m) in motes.enumerated() where rich || k < 16 && (tier == 0 || k % 2 == 0) {
            // plutesc mai aproape decât scena, deci alunecă mai repede decât ea
            let w = Float(view.x) + 0.6, h = Float(view.y) + 0.6, far = 0.35 + 0.5 * m.z, x = Shade.fract(m.x + (0.12 * sin(time * 0.6 + m.w) - Float(camera.x) * far) / w), y = Shade.fract(m.y + (time * rise * m.z - Float(camera.y) * far) / h), s = 0.05 + 0.07 * m.z
            fx(.glow, SIMD2(camera.x + Double((x - 0.5) * w), camera.y + Double((y - 0.5) * h)), 320, c, (0.35 + 0.35 * sin(time * 1.7 + m.w * 3)) * m.z, .zero, F4(s, s, 0, 0))
        } }
        if rich { // raze care cad oblic prin praf; stau pe locul lor în lume
            let i0 = Int((camera.x / 4.2).rounded(.down)), j0 = Int((camera.y / 5.6).rounded(.down)), sun = mix(theme.sun, theme.accent, 0.35), top = max(0.01, max(sun.x, sun.y, sun.z))
            for i in (i0 - 1)...(i0 + 1) { for j in (j0 - 1)...(j0 + 1) {
                let s = hash(i, j, 41); if s < 0.38 { continue }
                let q = SIMD2((Double(i) + 0.5 + Double(hash(i, j, 42) - 0.5) * 0.7) * 4.2, (Double(j) + 0.5 + Double(hash(i, j, 43) - 0.5) * 0.5) * 5.6), a: Float = 0.34 + 0.08 * sin(time * 0.5 + s * 20)
                fx(.shaft, q, 319, sun / top, a, F4(s * 9, 0, 0, 0), F4(0.45 + 0.5 * s, 3.1, 0, 0), turn: .pi - 0.42)
            } }
        }
        let hp = Float(max(0, sim.hero.hp / max(1, sim.stats.maxHP))), low = hp < 0.3 ? (0.32 + 0.14 * sin(time * 5)) * (1 - hp / 0.3 * 0.5) : 0
        fx(.veil, camera, 350, mix(mood.mist, F3(repeating: 0.5), 0.15), tier <= 0 ? 0.42 : 0, F4(min(0.9, max(low, heroHit * 0.55)), 0, Float(camera.x) * 0.45, Float(camera.y) * 0.45), F4(Float(view.x) / 2 + 0.05, Float(view.y) / 2 + 0.05, 0, 0), add: false)
        var n = 0
        func point(_ p: SIMD2<Double>, _ c: F3, _ big: Bool) {
            let d = p - camera, w = view.x / 2, h = view.y / 2; guard n < 5, abs(d.x) > w - 0.12 || abs(d.y) > h - 0.18 else { return }; n += 1
            // pe un oval, ca săgeata să nu ajungă sub colțurile rotunjite
            let k = 1 / ((d.x / (w - 0.34)) * (d.x / (w - 0.34)) + (d.y / (h - 0.4)) * (d.y / (h - 0.4))).squareRoot(), q = camera + d * k, s: Float = big ? 1.15 + 0.12 * sin(time * 9) : 0.75
            var i = WatchItem(kind: .body, z: 500, x: Float(q.x), y: Float(q.y), sheet: WatchObjects.file, key: WatchObjects.key("varf")); i.turn = Float(atan2(d.y, d.x)); i.sx = s; i.sy = s; i.light = Self.paint(c); i.alpha = big ? 1 : 0.7; items.append(i)
        }
        for e in sim.enemies where e.alive && (e.state == .windup || e.state == .act) { point(plane(e.pos, 0.5), F3(1, 0.26, 0.16), true) }
        for p in sim.projectiles where p.hostile && p.vel.dot(sim.hero.pos - p.pos) > 0 { point(plane(p.pos, 0.6), F3(1, 0.5, 0.2), true) }
        for e in sim.enemies where e.alive && e.state != .windup && e.state != .act && e.state != .asleep { point(plane(e.pos, 0.5), F3(0.85, 0.8, 0.95), false) }
        if let g = sim.lesson?.goal { point(plane(g), F3(1, 0.8, 0.35), true) }
    }
}
