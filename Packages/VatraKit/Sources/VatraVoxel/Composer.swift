import Foundation
import VatraCore

func w3(_ p: Vec2, _ y: Float = 0) -> F3 { F3(Float(p.x), y, Float(p.y)) }
public func elementColor(_ e: Element) -> F3 {
    switch e {
    case .physical: F3(0.95, 0.72, 0.42); case .fire: F3(1, 0.42, 0.1); case .poison: F3(0.55, 1, 0.25); case .frost: F3(0.35, 0.85, 1)
    case .lightning: F3(0.6, 0.75, 1); case .light: F3(1, 0.85, 0.45); case .shadow: F3(0.8, 0.35, 1)
    }
}
public func rarityColor(_ r: Rarity) -> F3 { switch r { case .comun: F3(0.75, 0.82, 0.9); case .rar: F3(0.25, 0.6, 1); case .unic: F3(1, 0.55, 0.1); case .mitic: F3(1, 0.24, 0.78) } }
/// Venele de lumină ale obiectelor fermecate: albastre la rare, de jar la unice, trandafirii la mitice.
func charm(_ r: Rarity) -> Float { switch r { case .comun: 0; case .rar: -0.8; case .unic: 1; case .mitic: 2 } }
/// Lumina de contur a eroului: cu fiecare renaștere jarul devine tot mai alb.
func heroRim(_ rebirths: Int) -> F3 { mix(F3(1.15, 1.0, 0.72), F3(0.86, 0.93, 1.05), min(1, Float(rebirths) / 5)) }

/// Transformă starea simulării și evenimentele ei în cadre de desenat. Independent de platformă.
public final class SceneComposer {
    public struct Particle { var p: F3, v: F3, c: F3, e: Float, size: Float, life: Float, max: Float, gravity: Float, spin: Float, drag: Float }
    struct Slash { var pos: Vec2, angle: Float, range: Float, arc: Float, t: Float, dur: Float, combo: Int, style: String, c: F3, rune: F3? = nil, motes: F3? = nil }
    struct Ring { var p: F3, r: Float, t: Float, dur: Float, c: F3 }
    struct Bolt { var pts: [F3], t: Float, dur: Float, c: F3, width: Float, jag: Float }
    struct Popup { var p: F3, value: Double, plus: Bool, crit: Bool, c: F3, t: Float, size: Float, slot: Int; var text: String { let n = Int(value.rounded()); return (plus ? "+" : "") + (n >= 10000 ? "\(n / 1000)k" : "\(n)") + (crit ? "!" : "") } }
    struct Flash { var p: F3, c: F3, r: Float, t: Float, dur: Float, power: Float }
    struct Anim { var walk: Float = 0, strike: Float = 0, prev = Vec2.zero, last = EnemyState.asleep, seen = true, windMax: Float = 1 }
    struct Corpse { var model: String, p: Vec2, a: Float, scale: Float, t: Float, dir: Vec2, dur: Float = 0.55, boss = false, phase = 0, done = false }

    public let lib = ModelLibrary.shared
    public private(set) var theme: Theme, chunks: [WorldChunk] = [], worldVersion = -1
    public var quality = Quality.high, reduceEffects = false, showNumbers = true, shakeScale: Float = 1
    public private(set) var hitStop = 0.0
    public private(set) var time: Float = 0
    var particles: [Particle] = [], slashes: [Slash] = [], rings: [Ring] = [], bolts: [Bolt] = [], popups: [Popup] = [], flashes: [Flash] = [], corpses: [Corpse] = []
    var anims: [Int: Anim] = [:], heroWalk: Float = 0, heroPrev = Vec2.zero, bowT: Float = 0, ghosts: [Int: [Instance]] = [:], swingInfo = (combo: 0, style: "sword"), focus = F3.zero, shake: Float = 0, zoom: Float = 1, emitters: [(pos: F3, color: F3)] = [], buckets: [[Instance]] = [], hurt: Float = 0, squash: Float = 0, landed = false, features: [Feature] = [], trail: Set<Int>?, marks: [Mark] = [], spikes: [Spike] = [], castT: Float = 0, outlines: [Int: [Instance]] = [:], lean = F3.zero, guide: Vec2?, guideT: Float = 0, guideA: Float = 0, guideAngle: Float = 0
    var rng = SeededRNG(seed: 42)
    public var cameraDistance: Float = 15.5, cameraOffset = F3.zero
    /// Cât se mută eroul față de centrul ecranului, ca butoanele să nu acopere lupta (dreapta, sus), în unități de lume.
    public var framing = SIMD2<Float>(0, 0)
    /// Așezarea din luptă: eroul stă în stânga centrului, ca dușmanii din dreapta lui să nu ajungă sub butoane.
    public static let fightFraming = SIMD2<Float>(-1.35, 0.4)
    private var lastVP = Mat4(F4(1, 0, 0, 0), F4(0, 1, 0, 0), F4(0, 0, 1, 0), F4(0, 0, 0, 1)), eyeNow = F3(0, 0, 0)
    /// Locul unui punct din lume pe ecran, în fracțiuni (0...1, de sus în jos).
    public func screen(_ p: Vec2, _ h: Float = 0.6) -> SIMD2<Float> { let c = lastVP * F4(Float(p.x), h, Float(p.y), 1), w = max(0.01, c.w); return SIMD2(0.5 + c.x / w * 0.5, 0.5 - c.y / w * 0.5) }
    /// Câte zone au fost terminate: tabăra crește odată cu ele.
    public var campStage = 0
    /// Când e pusă, cadrul arată alcovul din meniuri în locul lumii.
    public var showcase: Showcase?
    /// Torțele cu umbre, pe Ultra. `beat` = câte bătăi de 1/60 s au trecut de la cadrul dinainte: la 120 de cadre se nasc tot atâtea scântei pe secundă.
    private var torches = TorchPicker(), beat = 1.0
    var forgeT: Float = -1, forgeHits = 0

    public init(_ s: GameSim) { theme = Theme.of(s.dungeon.zone); rebuild(s); focus = w3(s.hero.pos); heroPrev = s.hero.pos; buckets = Array(repeating: [], count: lib.meshes.count) }
    private var builtTiles: [Tile] = []
    private(set) var lamps: [(p: F3, c: F3, r: Float)] = []
    /// Prima dată construiește tot; apoi doar bucățile din jurul tile-urilor schimbate (porți, ziduri sparte).
    func rebuild(_ s: GameSim) {
        let d = s.dungeon, m = WorldMesher(d, stage: campStage, trail: trail)
        emitters = m.emitters; lamps = m.lamps; features = m.features; trail = m.trail; worldVersion = d.version
        if builtTiles.count == d.tiles.count {
            var dirty: Set<IPoint> = []
            for i in d.tiles.indices where d.tiles[i] != builtTiles[i] { let x = i % d.width, y = i / d.width; for a in [-2, 2] { for b in [-2, 2] { dirty.insert(IPoint(max(0, x + a) / WorldMesher.chunk, max(0, y + b) / WorldMesher.chunk)) } } }
            for k in chunks.indices where dirty.contains(IPoint(chunks[k].x, chunks[k].y)) { if var c = m.chunk(chunks[k].x, chunks[k].y) { c.revision = chunks[k].revision + 1; chunks[k] = c } }
        } else { chunks = m.build() }
        builtTiles = d.tiles
        if s.mode == .arena || s.mode == .lesson { floorTiles = (0..<d.tiles.count).filter { d.tiles[$0].walkable }.map { SIMD2(Float($0 % d.width) + 0.5, Float($0 / d.width) + 0.5) } }
    }
    func r(_ a: Float, _ b: Float) -> Float { Float(rng.range(Double(a), Double(b))) }

    // MARK: Particule
    func burst(_ p: F3, _ c: F3, _ n: Int, speed: Float = 3, size: Float = 0.09, life: Float = 0.6, up: Float = 2, e: Float = 0.4, gravity: Float = 9, spread: Float = 0.15) {
        let k = reduceEffects ? max(1, n / 3) : n
        for _ in 0..<k where particles.count < quality.particles {
            let a = r(0, 6.283), s = r(0.3, 1) * speed
            particles.append(Particle(p: p + F3(r(-spread, spread), r(-spread, spread), r(-spread, spread)), v: F3(cos(a) * s, r(0.3, 1) * up, sin(a) * s), c: c * r(0.75, 1.15), e: e, size: size * r(0.6, 1.3), life: life * r(0.6, 1.2), max: life, gravity: gravity, spin: r(-8, 8), drag: 1.5))
        }
    }
    func mote(_ p: F3, _ c: F3, size: Float = 0.06, life: Float = 1.6, up: Float = 0.6) {
        guard particles.count < quality.particles * 4 / 5 else { return }
        particles.append(Particle(p: p, v: F3(r(-0.25, 0.25), up * r(0.6, 1.3), r(-0.25, 0.25)), c: c, e: 1, size: size, life: life, max: life, gravity: 0, spin: r(-2, 2), drag: 0.3))
    }
    func addShake(_ v: Float) { shake = min(1, max(shake, reduceEffects ? v * 0.3 : v)) }
    private func stop(_ t: Double) { if !reduceEffects { hitStop = max(hitStop, t) } }
    /// Aplicația întreabă la fiecare cadru dacă simularea trebuie înghețată (hit-stop).
    public func consumeHitStop(_ dt: Double) -> Bool { if hitStop > 0 { hitStop -= dt; return true }; return false }

    // MARK: Evenimente
    public func consume(_ events: [SimEvent], _ s: GameSim) {
        for ev in events {
            switch ev {
            case .swing(let combo, let style, let angle, let range, let arc, let dur):
                swingInfo = (combo, style)
                let fx = s.stats.meleeFX, w = s.loadout.melee
                let rune: F3? = fx[.burn] != nil ? F3(1, 0.42, 0.08) : fx[.frost] != nil ? F3(0.4, 0.88, 1) : fx[.chain] != nil ? F3(0.55, 0.68, 1) : fx[.poison] != nil ? F3(0.55, 1, 0.25) : fx[.lifesteal] != nil ? F3(1, 0.3, 0.42) : nil
                slashes.append(Slash(pos: s.hero.pos, angle: Float(angle), range: Float(range), arc: Float(arc), t: 0, dur: Float(dur), combo: combo, style: style, c: Self.weaponColor(style), rune: rune, motes: rune ?? (w.rarity == .comun ? nil : rarityColor(w.rarity))))
            case .shoot(let p, let a, let hostile): bowT = hostile ? bowT : 0.35; burst(w3(p + Vec2.fromAngle(a) * 0.5, 0.7), F3(1, 0.9, 0.6), hostile ? 3 : 5, speed: 1.5, size: 0.05, life: 0.25, up: 0.6)
            case .hit(_, let p, let amt, let crit, let el, let heavy):
                let c = elementColor(el), big = heavy || crit
                burst(w3(p, 0.7), c, big ? 16 : 7, speed: big ? 4.5 : 3, size: big ? 0.11 : 0.08, e: el == .physical ? 0.25 : 0.9)
                if el != .physical { impact(el, p, 0.42, strong: false) } else { mark(Mark(kind: FX.sigil, p: w3(p, 0.75) + Self.viewDir * 0.5, r0: 0.12, r1: big ? 0.62 : 0.36, dur: big ? 0.2 : 0.13, c: crit ? F3(1, 0.8, 0.3) : F3(1, 0.92, 0.75), a: 0.8, z: 1, w: r(0, 6), hold: 0.3)) }
                if big { stop(crit ? 0.055 : 0.04); addShake(crit ? 0.35 : 0.25); flashes.append(Flash(p: w3(p, 0.9), c: c, r: 3, t: 0, dur: 0.14, power: 2.2)) } else if el == .physical { stop(0.018) }
                number(amt, w3(p, 1.35), crit ? F3(1, 0.75, 0.1) : el == .physical ? F3(1, 1, 1) : mix(c, F3(1, 1, 1), 0.25), size: crit ? 1.5 : heavy ? 1.2 : el == .physical ? 1 : 0.8, crit: crit)
            case .blocked(let p): burst(w3(p, 0.8), F3(0.7, 0.9, 1), 8, speed: 3, size: 0.06); rings.append(Ring(p: w3(p, 0.7), r: 0.7, t: 0, dur: 0.2, c: F3(0.6, 0.85, 1)))
            case .heroHit(let p, let a): burst(w3(p, 0.8), F3(1, 0.2, 0.12), 14, speed: 3.5, size: 0.09); addShake(0.5); stop(0.05); hurt = 1; number(a, w3(p, 1.5), F3(1, 0.25, 0.2), size: 1.1, crit: false)
            case .heal(let p, let a, let hero): for _ in 0..<4 { mote(w3(p, 0.4) + F3(r(-0.4, 0.4), 0, r(-0.4, 0.4)), F3(0.35, 1, 0.45), size: 0.08, life: 0.9, up: 1.4) }; if hero && a >= 1 { number(a, w3(p, 1.5), F3(0.4, 1, 0.5), size: 0.85, crit: false, plus: true) }
            case .dodge(let p): burst(w3(p, 0.6), F3(0.8, 0.9, 1), 8, speed: 2, size: 0.06, life: 0.35)
            case .enemyDied(let p, let def, let scale, let elite, let boss, let ang):
                let c = Self.deathColor(def)
                corpses.append(Corpse(model: def, p: p, a: Float(ang), scale: Float(scale), t: 0, dir: Vec2.fromAngle(ang), dur: boss ? 1.7 : 0.55, boss: boss, phase: boss ? 2 : 0))
                burst(w3(p, boss ? 1.4 : 0.6), c, boss ? 60 : elite ? 40 : 20, speed: boss ? 5 : 3.4, size: boss ? 0.16 : 0.11, life: 0.9, up: boss ? 5 : 3.6, e: 0.15, spread: boss ? 1 : 0.35)
                for _ in 0..<(boss ? 30 : 5) { mote(w3(p, 0.6) + F3(r(-0.4, 0.4), 0, r(-0.4, 0.4)), F3(0.4, 0.95, 1), size: 0.07, life: 1, up: 1.6) }
                if boss { addShake(1); stop(0.18); flashes.append(Flash(p: w3(p, 2), c: Self.bossTone(def), r: 14, t: 0, dur: 1.7, power: 4)); bossMoment(def, p, 1) } else if elite { addShake(0.35); stop(0.06); ringMark(p, c, 2); mark(Mark(kind: FX.sigil, p: w3(p, 0.05), r0: 1, r1: 1.5, dur: 1, c: c, z: 1, spin: 2)) }
            case .explosion(let p, let rad, let el):
                let c = elementColor(el), q = Float(rad)
                impact(el, p, q, strong: true)
                burst(w3(p, 0.3), c, Int(6 + q * 5), speed: 2.2 * q, size: 0.11, life: 0.6, up: 4.5, e: 0.95, spread: q * 0.3)
                burst(w3(p, 0.2), theme.floor * 0.7, Int(q * 6), speed: 2 * q, size: 0.12, life: 0.8, up: 4, e: 0, spread: q * 0.4)
                flashes.append(Flash(p: w3(p, 0.8), c: c, r: q * 2.6, t: 0, dur: 0.3, power: 3.5))
                addShake(min(0.6, 0.16 * q))
            case .lightning(let pts): bolts.append(Bolt(pts: pts.map { w3($0, 0.8) }, t: 0, dur: 0.24, c: F3(0.62, 0.78, 1), width: 0.09, jag: 0.28)); for p in pts.dropFirst() { flashes.append(Flash(p: w3(p, 1), c: F3(0.6, 0.75, 1), r: 4, t: 0, dur: 0.2, power: 3)) }
            case .beam(let a, let b, let el): let c = elementColor(el); bolts.append(Bolt(pts: [w3(a, 0.65), w3(b, 0.65)], t: 0, dur: 0.3, c: c, width: el == .physical ? 0.16 : 0.32, jag: 0)); addShake(0.22); let n = 10; for k in 0...n { burst(w3(a.lerp(b, Double(k) / Double(n)), 0.4), c, 2, speed: 1.6, size: 0.08, life: 0.45, e: 0.9) }
            case .shockwave(let p, let rad, let el): ringMark(p, elementColor(el), Float(rad), dur: 0.4); if el == .physical { impact(el, p, Float(rad) * 0.8, strong: true) }; burst(w3(p, 0.15), theme.floor, 10, speed: Float(rad) * 1.6, size: 0.09, life: 0.5, up: 2.2, e: 0)
            case .roll(let p): burst(w3(p, 0.1), theme.floor * 1.1, 9, speed: 1.6, size: 0.1, life: 0.45, up: 1.2, e: 0, gravity: 3)
            case .potion: healing(s.hero.pos, 1.1); for _ in 0..<14 { mote(w3(s.hero.pos, 0.2) + F3(r(-0.4, 0.4), 0, r(-0.4, 0.4)), F3(1, 0.35, 0.45), size: 0.08, life: 1, up: 1.7) }
            case .perfect, .lesson, .lessonWin, .lessonHint, .noArrows, .notReady, .warn, .telegraph, .interact, .tutorial, .heroDied, .missionComplete, .missionFailed: break
            case .relic(let id, let p, let rad): relicFX(id, p, Float(rad), s)
            case .pickup(let k, let p): let c: F3 = switch k { case .coin: F3(1, 0.8, 0.25); case .item(let i): rarityColor(i.rarity); case .heart: F3(1, 0.3, 0.4); case .relic: F3(0.4, 1, 0.9); default: F3(0.8, 0.9, 1) }; burst(w3(p, 0.6), c, 6, speed: 1.4, size: 0.06, life: 0.4, up: 1.8, e: 1, gravity: 2)
            case .chestOpened(let p, let rar): chestMoment(p, rar)
            case .crateBroken(let p): burst(w3(p, 0.4), hex(0xB9854C), 18, speed: 3, size: 0.13, life: 0.8, up: 3.4, e: 0, spread: 0.3)
            case .wallBroken(let p): burst(w3(p, 0.7), theme.wall, 40, speed: 3.6, size: 0.2, life: 1.1, up: 4.5, e: 0, spread: 0.5); addShake(0.5)
            case .hearthLit(let p, _): hearthMoment(p)
            case .gateOpened(let p), .gateClosed(let p): burst(w3(p, 0.8), F3(1, 0.6, 0.25), 30, speed: 2.5, size: 0.11, life: 0.9, up: 3.5, e: 1, spread: 0.7); addShake(0.35)
            case .bossIntro(let id): addShake(0.8); if let b = s.enemies.first(where: { $0.boss != nil }) { bossMoment(id, b.pos, 0) }
            case .bossPhase(let n, let p): addShake(0.9); stop(0.12); bossMoment(s.enemies.first { $0.boss != nil }?.boss?.id ?? "", p, max(1, n))
            case .bossDefeated: break
            case .summon(let p), .burrow(let p): burst(w3(p, 0.15), theme.floorAlt, 14, speed: 2, size: 0.11, life: 0.6, up: 3, e: 0)
            case .combo(_, let p): for k in 0..<3 { ringMark(p, F3(1, 0.75, 0.3), 1.2 + Float(k) * 0.9, dur: 0.7, delay: Float(k) * 0.12) }; mark(Mark(kind: FX.sigil, p: w3(p, 0.05), r0: 0.6, r1: 2.4, dur: 1.6, c: F3(1, 0.8, 0.4), z: 3, spin: 3)); burst(w3(p, 0.8), F3(1, 0.8, 0.35), 40, speed: 3, up: 4, e: 1); flashes.append(Flash(p: w3(p, 1), c: F3(1, 0.8, 0.45), r: 7, t: 0, dur: 0.7, power: 3))
            case .secret(_, let p):
                for k in 0..<4 { ringMark(p, k % 2 == 0 ? F3(0.6, 1, 0.92) : F3(1, 0.85, 0.5), 1.4 + Float(k), dur: 0.9, delay: Float(k) * 0.14) }
                mark(Mark(kind: FX.sigil, p: w3(p, 0.05), r0: 0.5, r1: 3, dur: 2.4, c: F3(0.6, 1, 0.92), z: 1, spin: 2)); mark(Mark(kind: FX.shaft, p: w3(p, 0), r0: 0.5, r1: 0.9, dur: 2, c: F3(0.7, 1, 0.9), a: 0.7, height: 6)); burst(w3(p, 0.8), F3(0.6, 1, 0.9), 60, speed: 4, size: 0.1, life: 1.3, up: 5, e: 1); flashes.append(Flash(p: w3(p, 1.2), c: F3(0.6, 1, 0.9), r: 9, t: 0, dur: 1, power: 3.5)); addShake(0.3)
            case .stone(let p, let ok): ringMark(p, ok ? F3(0.5, 1, 0.8) : F3(0.7, 0.6, 0.75), ok ? 2 : 1.1, dur: 0.6); burst(w3(p, 0.8), ok ? F3(0.5, 1, 0.8) : F3(repeating: 0.4), ok ? 20 : 12, speed: 2.4, size: 0.08, life: 0.6, up: 2.6, e: ok ? 1 : 0)
            case .warp(let p, _): for k in 0..<3 { ringMark(p, F3(0.55, 0.9, 1), 2.5 + Float(k) * 2, dur: 0.8, delay: Float(k) * 0.08) }; mark(Mark(kind: FX.dome, p: w3(p, 0.8), r0: 0.5, r1: 3.4, dur: 0.8, c: F3(0.6, 0.9, 1), a: 0.7))
            case .rising(let p): ringMark(p, F3(0.6, 0.4, 1), 1, dur: 0.6)
            case .lastStand(let p): healing(p, 1.6); ringMark(p, F3(1, 0.85, 0.5), 3.2, dur: 0.7); mark(Mark(kind: FX.dome, p: w3(p, 0.8), r0: 0.3, r1: 1.7, dur: 0.7, c: F3(1, 0.8, 0.45), a: 0.9)); burst(w3(p, 0.8), F3(1, 0.75, 0.3), 50, speed: 5, up: 4, e: 1); flashes.append(Flash(p: w3(p, 1.2), c: F3(1, 0.8, 0.5), r: 8, t: 0, dur: 0.7, power: 4)); addShake(0.6); stop(0.1)
            case .blink(let p): burst(w3(p, 0.8), F3(0.75, 0.3, 1), 22, speed: 2.4, size: 0.1, life: 0.6, up: 2, e: 1, gravity: 0, spread: 0.3)
            case .respawn(let p): rings.append(Ring(p: w3(p, 0.1), r: 3, t: 0, dur: 0.6, c: F3(1, 0.7, 0.3))); burst(w3(p, 0.5), F3(1, 0.7, 0.3), 30, up: 5, e: 1); focus = w3(p)
            case .tide(let up): ringMark(s.hero.pos, F3(0.35, 0.8, 1), up ? 7 : 4, dur: 1.1); for _ in 0..<14 { mote(w3(s.hero.pos, 0.1) + F3(r(-4, 4), 0, r(-4, 4)), F3(0.6, 0.95, 1), size: 0.08, life: 1.1, up: up ? 1.4 : 0.5) }
            case .pulse(let p): burst(w3(p, 0.3), F3(0.6, 0.35, 1), 24, speed: 4, size: 0.1, life: 0.6, up: 2.4, e: 1); addShake(0.25)
            case .trap(let p): burst(w3(p, 0.2), F3(1, 0.8, 0.4), 6, speed: 1.4, size: 0.06, life: 0.4, up: 1.6)
            case .hatch(let p): burst(w3(p, 0.6), hex(0xE8A02C), 26, speed: 3.6, size: 0.13, life: 0.8, up: 3.6, e: 0.3, spread: 0.3); addShake(0.2)
            case .shielded(let p): mark(Mark(kind: FX.dome, p: w3(p, 0.7), r0: 0.5, r1: 0.75, dur: 0.22, c: F3(0.55, 0.75, 1), a: 0.6))
            case .allyHit(let p, let a): burst(w3(p, 0.8), F3(1, 0.5, 0.2), 8, speed: 2.6, size: 0.08); number(a, w3(p, 1.4), F3(1, 0.5, 0.3), size: 0.9, crit: false)
            case .allyDied(let p): burst(w3(p, 0.8), F3(1, 0.6, 0.25), 40, speed: 3, size: 0.12, life: 1.1, up: 4, e: 1); addShake(0.6)
            case .goal: ringMark(s.hero.pos, F3(1, 0.8, 0.35), 2.6, dur: 0.6)
            case .nextBoss: ringMark(s.hero.pos, theme.accent, 5, dur: 0.8); addShake(0.4)
            case .wave: rings.append(Ring(p: w3(s.hero.pos, 0.1), r: 5, t: 0, dur: 0.6, c: theme.accent))
            }
        }
    }
    static func deathColor(_ id: String) -> F3 {
        let h: UInt32 = switch id { case "muced": 0x86B055; case "sporar": 0xB45CC4; case "pandar", "ciotar": 0x7A5636; case "licurig": 0xFFD23C; case "mazga", "matca": 0x3FB4D4; case "clontar": 0xE0703F; case "scufar": 0xC98A3C; case "meduz": 0xA08AF8; case "cartita": 0x9A7480; case "cioplitor", "vraci", "ocnasul": 0xF0D2CC; case "taciunar", "mesterul": 0xFF6A1E; case "clopotar": 0xD9A03C; case "ecou": 0x9CC4E8; case "vanatoare": 0xFF8A3C; case "colos": 0x8E8892; case "umbrar", "stingatorul": 0x6A3FC0; case "prisma": 0xC070FF; case "garbovul": 0x6FA64A; case "turtur", "colt", "zapor", "crivatul": 0xA8DCF4; case "acar", "cocon", "cerar", "trantor", "regina": 0xF0A82C; case "pecete", "copist", "fila", "rasfoitor", "arhivarul": 0xE6D8B0; case "titirez", "arcar", "minutar", "pendular", "ceasornicareasa": 0xCBA05A; case "stins", "cenusar", "purtator": 0x8A8088; case "dintaiul": 0xD83A48; case "cosas", "gradinarul": 0xE4D8F4; default: 0xD9B25A }
        return hex(h)
    }
    /// Locuri fixe în jurul țintei, ca cifrele să nu se suprapună (în unități de lume, pe planul ecranului).
    static let slots: [SIMD2<Float>] = [[0, 0], [-0.72, 0.12], [0.72, 0.12], [-0.38, 0.52], [0.38, 0.52], [0, 0.98], [-1.1, 0.6], [1.1, 0.6], [-0.75, 1.05], [0.75, 1.05], [-1.45, 0.1], [1.45, 0.1], [0, -0.5], [-1.5, 1.0], [1.5, 1.0]]
    private func number(_ v: Double, _ p: F3, _ c: F3, size: Float, crit: Bool, plus: Bool = false) {
        guard showNumbers else { return }
        // loviturile mici și dese pe aceeași țintă se adună într-o singură cifră
        if !crit, let i = popups.firstIndex(where: { !$0.crit && $0.t < 0.3 && $0.c == c && length($0.p - p) < 0.8 }) { popups[i].value += v; popups[i].t = min(popups[i].t, 0.06); return }
        guard popups.count < 22 else { return }
        func at(_ q: F3, _ s: Int) -> SIMD2<Float> { SIMD2<Float>(dot(q, Self.right), dot(q, Self.up)) + Self.slots[s] }
        func half(_ v: Double, _ z: Float) -> Float { Float(String(Int(max(1, v))).count) * 0.11 * z + 0.05 }
        let mine = half(v, size)
        func free(_ s: Int) -> Bool {
            let a = at(p, s)
            for o in popups where o.t < 0.75 { // cifrele urcă: se compară și locul de acum, și cel de pornire
                let d: SIMD2<Float> = at(o.p, o.slot) - a, w = mine + half(o.value, o.size), h = 0.24 * (size + o.size), k = 1 - o.t / 0.85, up = 0.75 * (1 - k * k)
                if Swift.abs(d.x) < w, Swift.abs(d.y) < h || Swift.abs(d.y + up) < h { return false }
            }
            return true
        }
        guard let slot = Self.slots.indices.first(where: free) ?? (crit ? 5 : nil) else { // nu mai e loc: se adună la cea mai apropiată
            if let i = popups.indices.filter({ !popups[$0].crit && popups[$0].plus == plus }).min(by: { length(popups[$0].p - p) < length(popups[$1].p - p) }) { popups[i].value += v }
            return
        }
        popups.append(Popup(p: p, value: v, plus: plus, crit: crit, c: c, t: 0, size: size, slot: slot))
    }

    // MARK: Avans în timp
    /// Ceasul și particulele, comune jocului și scenei din meniuri.
    func advance(_ dt: Float) {
        time += dt
        for i in particles.indices.reversed() {
            var q = particles[i]
            q.life -= dt; if q.life <= 0 { particles.swapAt(i, particles.count - 1); particles.removeLast(); continue }
            q.v.y -= q.gravity * dt; q.v *= max(0, 1 - q.drag * dt); q.p += q.v * dt
            if q.p.y < 0.04 && q.gravity > 0 { q.p.y = 0.04; q.v = F3(q.v.x * 0.6, abs(q.v.y) * 0.35, q.v.z * 0.6) }
            particles[i] = q
        }
    }
    public func update(_ dt64: Double, _ s: GameSim) {
        let dt = Float(dt64)
        beat = min(2, dt64 * 60); torches.step(dt, lamps, focus: focus, limit: quality.ultra ? UltraUniforms.torches : 0)
        advance(dt)
        if s.dungeon.version != worldVersion { rebuild(s) }
        func tick<T>(_ a: inout [T], _ f: (inout T) -> Bool) { for i in a.indices.reversed() where !f(&a[i]) { a.remove(at: i) } }
        tick(&slashes) { $0.t += dt; $0.pos = s.hero.pos; return $0.t < $0.dur * 0.95 }
        tick(&rings) { $0.t += dt; return $0.t < $0.dur }; tick(&bolts) { $0.t += dt; return $0.t < $0.dur }; tick(&flashes) { $0.t += dt; return $0.t < $0.dur }
        tick(&popups) { $0.t += dt; return $0.t < ($0.crit ? 1.1 : 0.85) }; tickEffects(dt)
        for l in slashes { if let c = l.motes, !reduceEffects, l.t > l.dur * 0.12, l.t < l.dur * 0.55 { let h = Animator.ease(l.t / l.dur), rev: Float = l.combo == 1 ? 1 : -1, a = l.angle + rev * l.arc * (h - 0.5), q = l.range * r(0.6, 1); mote(w3(l.pos, 0.6) + F3(cos(a) * q, 0, sin(a) * q), c, size: 0.055, life: 0.5, up: 0.5) } }
        for i in corpses.indices { let c = corpses[i]; corpses[i].t += dt
            if c.boss { if rng.chance(Double(dt) * 40) { burst(w3(c.p, r(0.4, 2.6)) + F3(r(-0.8, 0.8), 0, r(-0.8, 0.8)), Self.bossTone(c.model), 2, speed: 2, size: 0.12, life: 0.7, up: 3, e: 1) }; if c.t > 1.15, !c.done { corpses[i].done = true; let k = Self.bossTone(c.model); burst(w3(c.p, 1.4), Self.deathColor(c.model), 130, speed: 7, size: 0.2, life: 1.6, up: 7, e: 0.15, spread: 1); burst(w3(c.p, 1.4), k, 60, speed: 8, size: 0.13, life: 1.4, up: 7, e: 1, spread: 0.6); for q in 0..<4 { ringMark(c.p, k, 5 + Float(q) * 2, dur: 1, delay: Float(q) * 0.09) }; for q in 0..<9 { mark(Mark(kind: FX.shaft, p: w3(c.p, 0.6), r0: 0.14, r1: 0.5, dur: 1.3, c: k, a: 0.9, z: Float(q), w: (Float(q) - 4) * 0.45, height: 6, hold: 0.4)) }; flashes.append(Flash(p: w3(c.p, 2), c: k, r: 15, t: 0, dur: 1.2, power: 7)); addShake(1) } } }
        corpses.removeAll { $0.t >= $0.dur }
        for (n, trim) in [(rings.count, 0), (flashes.count, 1), (bolts.count, 2)] where n > 40 { switch trim { case 0: rings.removeFirst(n - 40); case 1: flashes.removeFirst(n - 40); default: bolts.removeFirst(n - 40) } }
        shake = max(0, shake - dt * 2.6); hurt = max(0, hurt - dt * 2.2); bowT = max(0, bowT - dt)

        // mersul: faza avansează cu distanța parcursă
        let hv = s.hero.pos - heroPrev; heroPrev = s.hero.pos; heroWalk += Float(hv.length) * 0.55
        if s.hero.rolling { landed = false } else if !landed { landed = true; squash = 1 }
        squash = max(0, squash - dt * 6)
        for k in anims.keys { anims[k]!.seen = false }
        for e in s.enemies {
            var a = anims[e.id] ?? { var n = Anim(); n.prev = e.pos; n.walk = Float(e.id % 7) / 7; return n }()
            a.walk += Float(e.pos.distance(a.prev)) * 0.6 / Float(max(0.6, e.scale)); a.prev = e.pos; a.seen = true
            if a.last == .windup && e.state != .windup { a.strike = 1 }
            if a.last != .windup && e.state == .windup { a.windMax = Float(max(0.05, e.t)) }
            a.strike = max(0, a.strike - dt * 3.5); a.last = e.state; anims[e.id] = a
            if e.burnT > 0 && rng.chance(dt64 * 14) { mote(w3(e.pos, 0.6) + F3(r(-0.3, 0.3), 0, r(-0.3, 0.3)), F3(1, 0.45, 0.1), life: 0.6, up: 1.5) }
            if e.poisonT > 0 && rng.chance(dt64 * 8) { mote(w3(e.pos, 0.6) + F3(r(-0.3, 0.3), 0, r(-0.3, 0.3)), F3(0.5, 1, 0.2), life: 0.7, up: 0.9) }
            if e.state == .burrowed && rng.chance(dt64 * 30) { burst(w3(e.pos, 0.05), theme.floor, 1, speed: 1, size: 0.14, life: 0.5, up: 2.4, e: 0) }
        }
        anims = anims.filter { $0.value.seen }
        guideT -= dt; if guideT <= 0 { guideT = 0.5; guide = s.guidance() }
        guideA += ((guide == nil ? 0 : 1) - guideA) * min(1, dt * 4)
        if let g = guide { guideAngle += Float(angleDelta(Double(guideAngle), g.angle)) * min(1, dt * 6) }
        ambient(dt64, s)

        // camera: privește puțin înainte, iar la boss se depărtează
        let look = w3(s.hero.pos + s.hero.vel * 0.22 + Vec2.fromAngle(s.hero.facing) * 0.35)
        focus = mix(focus, look, min(1, dt * 6))
        let far: Float = s.bossActive ? 1.3 : 1
        zoom += (far - zoom) * min(1, dt * 1.6)
        // în luptă, privirea trage puțin spre dușmanii apropiați
        var pull = Vec2.zero, count = 0.0
        for e in s.enemies where e.state != .asleep && e.state != .burrowed && e.pos.distance(s.hero.pos) < 6 { pull += e.pos - s.hero.pos; count += 1 }
        let want = count > 0 ? w3(pull * (1 / count) * 0.32) : .zero
        lean = mix(lean, length(want) > 1.3 ? normalize(want) * 1.3 : want, min(1, dt * 2.5))
    }
    private func ambient(_ dt: Double, _ s: GameSim) {
        let k = reduceEffects ? 0.3 : quality.ultra ? 2.2 : 1
        for e in emitters where abs(e.pos.x - focus.x) < 9 && abs(e.pos.z - focus.z) < 9 && rng.chance(dt * 1.6 * k) { mote(e.pos + F3(r(-0.4, 0.4), 0.1, r(-0.4, 0.4)), e.color, size: 0.05, life: 1.8, up: 0.7) }
        if rng.chance(dt * 7 * k) { mote(focus + F3(r(-8, 8), r(0, 2), r(-8, 8)), mix(theme.accent, F3(1, 1, 1), 0.3) * 0.6, size: 0.035, life: 3, up: s.dungeon.zone == "forja" ? 0.8 : 0.15) }
        for p in s.props where p.pos.distance(s.hero.pos) < 13 {
            if p.kind == .hearth {
                if p.used { for _ in 0..<2 where rng.chance(dt * 26 * k) { let a = r(0, 6.283), q = r(0, 0.45); mote(w3(p.pos, 0.35) + F3(cos(a) * q, 0, sin(a) * q), mix(F3(1, 0.25, 0.04), F3(1, 0.75, 0.25), r(0, 1)), size: r(0.08, 0.2), life: r(0.45, 0.9), up: 2.2) } }
                else if p.t > 0, rng.chance(dt * 60) { mote(w3(s.hero.pos, 0.6).lerp3(w3(p.pos, 0.5), r(0, 1)), F3(1, 0.6, 0.2), size: 0.07, life: 0.5, up: 0.8) }
            }
            if p.kind == .exit, rng.chance(dt * 20 * k) { let a = r(0, 6.283); mote(w3(p.pos, 1.1) + F3(cos(a) * 0.5, sin(a) * 0.9, 0), F3(1, 0.65, 0.25), life: 0.8) }
        }
        for z in s.zones where rng.chance(dt * 9 * z.radius * k) {
            let a = r(0, 6.283), q = Float(z.radius) * r(0, 0.95), c: F3 = switch z.kind { case .fire: F3(1, 0.4, 0.08); case .frost: F3(0.5, 0.9, 1); case .poison: F3(0.5, 1, 0.2); case .heal: F3(0.4, 1, 0.5) }
            mote(w3(z.pos, 0.05) + F3(cos(a) * q, 0, sin(a) * q), c, size: z.kind == .fire ? r(0.08, 0.17) : 0.07, life: 0.6, up: z.kind == .fire ? 1.6 : 0.8)
        }
        if s.hero.hasteT > 0, rng.chance(dt * 40) { mote(w3(s.hero.pos, 0.15), F3(1, 0.85, 0.3), size: 0.07, life: 0.4, up: 0.4) }
        if s.hero.whirlT > 0 { for _ in 0..<2 { let a = time * 9 + r(0, 6.283), q = r(1, 2.6); if particles.count < quality.particles { particles.append(Particle(p: w3(s.hero.pos, r(0.2, 1.2)) + F3(cos(a) * q, 0, sin(a) * q), v: F3(-sin(a), 0.1, cos(a)) * 6, c: F3(0.7, 0.55, 0.8), e: 0.6, size: 0.12, life: 0.35, max: 0.35, gravity: 0, spin: 9, drag: 0)) } } }
    }

    // MARK: Compunerea cadrului
    public func frame(_ s: GameSim, aspect: Float) -> RenderFrame {
        if let showcase { return showcaseFrame(showcase, aspect: aspect) }
        for i in buckets.indices { buckets[i].removeAll(keepingCapacity: true) }
        ghosts.removeAll(keepingCapacity: true); outlines.removeAll(keepingCapacity: true)
        var lights: [PointLight] = [], blend: [FXVertex] = [], add: [FXVertex] = []
        // Cameră
        let dir = normalize(F3(1, 1.28, 1))
        let sh = shake * shake * 0.35 * shakeScale
        let jitter = F3(sin(time * 71) * sh, sin(time * 83 + 1) * sh, sin(time * 97 + 2) * sh)
        let right = normalize(cross(-dir, F3(0, 1, 0))), up = cross(right, -dir), flatUp = normalize(F3(-1, 0, -1))
        let framed: F3 = right * framing.x + flatUp * framing.y, moved: F3 = focus + cameraOffset + lean, target: F3 = moved - framed + F3(0, 0.55, 0) + jitter, dist = cameraDistance * zoom
        let eye = target + dir * dist
        let view = Mat4.look(from: eye, to: target)
        let vp = Mat4.perspective(fovY: 0.5, aspect: aspect, near: 2, far: 70) * view
        let sunDir = normalize(F3(0.30, 1, 0.62)), shSize: Float = 30
        // aliniere la texeli, ca umbrele să nu tremure
        let texel = shSize / Float(quality.shadowSize), sc = F3((focus.x / texel).rounded() * texel, 0, (focus.z / texel).rounded() * texel)
        let sm = Mat4.ortho(shSize, shSize, near: 1, far: 60) * Mat4.look(from: sc + sunDir * 30, to: sc)

        func near(_ p: Vec2, _ d: Double = 15) -> Bool { abs(p.x - Double(focus.x)) < d && abs(p.y - Double(focus.z)) < d }
        func put(_ mesh: Int, _ m: Affine, _ tint: F4 = F4(1, 1, 1, 0), _ fx: F4 = .zero) { buckets[mesh].append(Instance(m, tint: tint, fx: fx)) }
        func shadowBlob(_ p: Vec2, _ r: Float, _ a: Float = 0.42) { disc(&blend, w3(p, 0.03), r, F4(0, 0, 0.02, a)) }

        lastVP = vp; eyeNow = eye
        hero(s, put, &blend, &lights)
        if s.hero.alive { shadowBlob(s.hero.pos, 0.48) }
        for e in s.enemies where near(e.pos) { enemy(e, put, &blend, &add, &lights, right, up); if e.state != .burrowed { shadowBlob(e.pos, Float(e.radius) * 1.35) } }
        for q in s.rising where near(q.pos) { let k = 1 - Float(q.t) / Float(max(0.1, s.data.rules.modes.shadeDelay)), e: Float = 0.5 + 0.5 * k, p = w3(q.pos, 0.05); quadUV(&add, p + F3(-e, 0, -e), p + F3(e, 0, -e), p + F3(e, 0, e), p + F3(-e, 0, e), F4(0.6, 0.35, 1, 0.35 + 0.6 * k), FX.sigil, v0: -1, v1: 1, z: 1, w: time * (1 + 4 * k)) }
        for c in corpses where near(c.p) {
            let m = lib.model(c.model), k = c.t / c.dur; var p = Pose(); p.time = c.t; p.phase = c.phase
            var root = Affine.move(w3(c.p + c.dir * Double(c.boss ? 0 : k * 0.7), 0)) * .rotY(c.a) * .scale(c.scale), dis = smooth(0.15, 1, k)
            if c.boss { p.windup = 0.6 + 0.4 * sin(c.t * 40); root = root * .move(0.05 * sin(c.t * 63), -0.35 * smooth(0.4, 1, k), 0.05 * sin(c.t * 51)); dis = smooth(0.3, 0.75, k) }
            else { switch m.gait { // fiecare fel de trup cade altfel
            case .biped, .still: root = root * .rotX(-1.5 * smooth(0, 0.55, k)) * .move(0, 0.12 * k, 0)
            case .blob: root = root * .scale(1 + 1.1 * smooth(0, 0.6, k), max(0.06, 1 - smooth(0, 0.6, k)), 1 + 1.1 * smooth(0, 0.6, k))
            case .flyer: root = root * .move(0, -0.8 * k * k, 0) * .rotZ(k * 7)
            case .floaty: root = root * .move(0, 0.9 * k, 0) * .scale(1 - 0.5 * k, 1 + 0.6 * k, 1 - 0.5 * k)
            case .crystal: root = root * .rotY(k * 5) * .scale(1 + 0.6 * k)
            case .crawler: root = root * .move(0, 0.5 * sin(k * .pi), 0) * .rotZ(3.1 * smooth(0, 0.7, k)) * .move(0, -0.4 * k, 0)
            } }
            for (i, t) in Animator.solve(m, root: root, p).parts.enumerated() where m.parts[i].from <= p.phase && p.phase <= m.parts[i].to { put(m.parts[i].mesh, t, F4(1, 1, 1, c.boss ? 0.25 * k : 0), F4(max(0, 0.5 - c.t * 5), dis, 0, 0)) }
        }
        props(s, put, near, &blend, &add, &lights)
        scenery(put, &blend, &add, &lights, right, up)
        drawEffects(put, &blend, &add)
        for p in s.pickups where near(p.pos) { pickup(p, put, &add, &lights); shadowBlob(p.pos, 0.2, 0.3) }
        for p in s.projectiles where near(p.pos) {
            let a = yaw(p.vel.angle), c = elementColor(p.element)
            if p.hook, let o = s.enemies.first(where: { $0.id == p.owner }) { // cârlig cu lanț până la cel care l-a aruncat
                let from = w3(o.pos, 0.8), to = w3(p.pos, 0.7), d = to - from, n = max(1, Int(length(d) / 0.22)); for k in 0..<n { put(0, .move(from + d * (Float(k) / Float(n))) * .rotY(a) * .rotX(k % 2 == 0 ? 0 : .pi / 2) * .scale(0.09, 0.05, 0.05), F4(0.42, 0.36, 0.5, 0.1)) }
                put(lib.mesh("carlig"), .move(to) * .rotY(a) * .scale(1.2), F4(1, 1, 1, 0.2)); lights.append(PointLight(to, radius: 2.2, color: c, intensity: 0.9))
            } else if !p.hostile && !p.wisp && p.element != .fire { put(lib.mesh("sageata"), .move(w3(p.pos, 0.7)) * .rotY(a) * .scale(1.35), F4(1, 1, 1, 0.3)); streak(&add, p, c * 0.6, 0.05) }
            else { let q = p.element == .physical ? F3(1, 0.75, 0.4) : c; put(lib.mesh("sfera"), .move(w3(p.pos, 0.7)) * .rotY(time * 6) * .scale(Float(p.radius) * 4.2), F4(q.x, q.y, q.z, 1)); streak(&add, p, q, Float(p.radius)); lights.append(PointLight(w3(p.pos, 0.8), radius: 3, color: q, intensity: 1.3)) }
        }
        for w in s.wisps where w.totem { put(lib.mesh("r_totem"), .move(w3(w.pos)) * .rotY(sin(time) * 0.4) * .scale(1.15), F4(1, 1, 1, 0.2)); lights.append(PointLight(w3(w.pos, 1), radius: 4, color: F3(1, 0.5, 0.15), intensity: 1.6)); if !reduceEffects, rng.chance(0.25 * beat) { mote(w3(w.pos, 1), F3(1, 0.6, 0.2), size: 0.05, life: 0.7, up: 1.2) } }
        for w in s.wisps where !w.totem { let p = w3(w.pos, 1.15 + 0.1 * sin(time * 4)); put(lib.mesh("licar"), .move(p) * .rotY(time * 2)); lights.append(PointLight(p, radius: 4, color: F3(1, 0.8, 0.4), intensity: 1.5)); disc(&add, p, 0.5, F4(1, 0.75, 0.3, 0.35), billboard: (right, up)) }
        for p in particles {
            let f = min(1, p.life / (p.max * 0.5)), sz = p.size * f
            put(0, .move(p.p) * .rotY(p.spin * p.life) * .rotX(p.spin * p.life * 0.7) * .scale(sz), F4(p.c.x, p.c.y, p.c.z, p.e))
        }
        mechanics(s, near, put, &blend, &add, &lights, right, up)
        ground(s, &blend, &add, &lights)
        effects(s, &add, &blend, eye)
        numbers(&blend, right, up, dir)
        for f in flashes { let k = 1 - f.t / f.dur; lights.append(PointLight(f.p, radius: f.r, color: f.c, intensity: f.power * k * k)) }

        lights.sort { l, q in weight(l) > weight(q) }
        if lights.count > quality.lights { lights.removeLast(lights.count - quality.lights) }
        var u = Uniforms(viewProj: vp, shadow: sm, eye: F4(eye.x, eye.y, eye.z, time), sun: F4(sunDir.x, sunDir.y, sunDir.z, theme.sunPower), sunColor: F4(theme.sun.x, theme.sun.y, theme.sun.z, Float(lights.count)), sky: F4(theme.sky.x, theme.sky.y, theme.sky.z, 0), ground: F4(theme.ground.x, theme.ground.y, theme.ground.z, 0), fog: F4(theme.fog.x, theme.fog.y, theme.fog.z, theme.fogDensity), focus: F4(focus.x, focus.y, focus.z, hurt), params: F4(quality.shadows ? 1 : 0, 0.86, quality.bloom ? 1 : 0, s.hero.alive ? 1.02 : max(0.15, 1 - Float(s.hero.deadT))))
        u.sky.w = Float(quality.shadowSize); u.mist = F4(theme.mist.x, theme.mist.y, theme.mist.z, theme.mistAmount); u.abyss = F4(theme.abyss.x, theme.abyss.y, theme.abyss.z, 0)
        u.shade = F4(theme.shade.x, theme.shade.y, theme.shade.z, theme.caustics); u.glow = F4(theme.glow.x, theme.glow.y, theme.glow.z, reduceEffects ? 0 : theme.heat)
        let dark = 0.3 + 0.7 * Float(s.hero.light) // Beznă: lumea se stinge odată cu lumina eroului
        if dark < 1 { u.sun.w *= dark; u.sky = F4(u.sky.x * dark, u.sky.y * dark, u.sky.z * dark, u.sky.w); u.ground = F4(u.ground.x * dark, u.ground.y * dark, u.ground.z * dark, u.ground.w) }
        var out = RenderFrame(uniforms: u)
        out.lights = lights; if quality.ultra { out.torches = torches.on.map { var t = $0; t.c *= dark; return t }; out.wet = Theme.wet(s.dungeon.zone, camp: s.mode == .camp) }
        let cap = FXBudget.vertices / 2 / 3 * 3 - 3 // fiecare listă are jumătate din buffer
        out.blended = blend.count > cap ? Array(blend.prefix(cap)) : blend; out.additive = add.count > cap ? Array(add.prefix(cap)) : add
        for (i, c) in chunks.enumerated() {
            // se desenează doar bucățile al căror volum atinge ecranul
            var lo = F3(repeating: 9), hi = F3(repeating: -9)
            for k in 0..<8 { let q = F3(k & 1 == 0 ? c.mesh.lo.x : c.mesh.hi.x, k & 2 == 0 ? max(-6, c.mesh.lo.y) : c.mesh.hi.y, k & 4 == 0 ? c.mesh.lo.z : c.mesh.hi.z), v = vp * F4(q.x, q.y, q.z, 1), w = max(0.1, v.w), n = F3(v.x / w, v.y / w, 0); lo = pointwiseMin(lo, n); hi = pointwiseMax(hi, n) }
            if lo.x < 1, hi.x > -1, lo.y < 1, hi.y > -1 { out.chunks.append(i) }
        }
        out.outlines = outlines.sorted { $0.key < $1.key }.map { Batch(mesh: $0.key, instances: $0.value, castsShadow: false) }
        out.silhouettes = ghosts.sorted { $0.key < $1.key }.map { Batch(mesh: $0.key, instances: $0.value, castsShadow: false) }
        var budget = quality.maxInstances
        for (i, b) in buckets.enumerated().reversed() where !b.isEmpty { // particulele (mesh 0) sunt ultimele la buget
            let n = min(b.count, budget); budget -= n
            if n > 0 { out.batches.append(Batch(mesh: i, instances: n == b.count ? b : Array(b.prefix(n)), castsShadow: i != 0)) }
        }
        return out
    }
    /// Decorul mare din față nu are voie să acopere podeaua arenei.
    private func covers(_ f: Feature) -> Bool {
        guard let id: String = switch f.kind { case .mushroom: "d_ciuperca"; case .crystal: "d_cristal"; case .shard: "d_ciob"; case .ice: "d_gheata"; case .comb: "d_fagure"; case .book: "d_carte"; case .dial: "d_cadran"; case .tree: "d_copac"; case .rib: "d_coasta"; case .gear: "d_roata"; case .rune: "d_runa0"; default: nil } else { return false }
        let m = lib.meshes[lib.mesh(id)], r = max(m.hi.x, m.hi.z, -m.lo.x, -m.lo.z) * f.scale * 0.95, y0 = f.p.y + m.lo.y * f.scale, y1 = f.p.y + m.hi.y * f.scale, d = floorTiles
        func q(_ p: F3) -> SIMD2<Float> { SIMD2(dot(p, Self.right), dot(p, Self.up)) }
        let c = q(F3(f.p.x, 0, f.p.z)), top = c.y + y1 * Self.up.y + r * 0.6, low = c.y + y0 * Self.up.y - r * 0.6
        return d.contains { t in let p = q(F3(t.x, 0, t.y)); return t.x + t.y < f.p.x + f.p.z && abs(p.x - c.x) < r + 0.3 && p.y < top && p.y > low }
    }
    private var floorTiles: [SIMD2<Float>] = []
    /// Doar locul, fără personaje: fundalul ceasului. Aceeași lume, aceleași lumini și aceeași gradare ca pe telefon.
    func backdrop(viewProj vp: Mat4, shadow: Mat4, eye: F3, center: F3) -> RenderFrame {
        for i in buckets.indices { buckets[i].removeAll(keepingCapacity: true) }
        outlines.removeAll(); ghosts.removeAll(); particles.removeAll(); focus = center; time = 3
        var lights: [PointLight] = [], blend: [FXVertex] = [], add: [FXVertex] = []
        features.removeAll(where: covers)
        scenery({ m, t, c, x in self.buckets[m].append(Instance(t, tint: c, fx: x)) }, &blend, &add, &lights, Self.right, Self.up)
        let sun = normalize(F3(0.30, 1, 0.62)), h = theme
        var u = Uniforms(viewProj: vp, shadow: shadow, eye: F4(eye.x, eye.y, eye.z, time), sun: F4(sun.x, sun.y, sun.z, h.sunPower), sunColor: F4(h.sun.x, h.sun.y, h.sun.z, 0), sky: F4(h.sky.x, h.sky.y, h.sky.z, 2048), ground: F4(h.ground.x, h.ground.y, h.ground.z, 0), fog: F4(h.fog.x, h.fog.y, h.fog.z, h.fogDensity * 0.75), focus: F4(center.x, 0, center.z, 0), params: F4(1, 0.95, 1, 1.05))
        u.mist = F4(h.mist.x, h.mist.y, h.mist.z, h.mistAmount * 0.7); u.abyss = F4(h.abyss.x, h.abyss.y, h.abyss.z, 0); u.shade = F4(h.shade.x, h.shade.y, h.shade.z, h.caustics); u.glow = F4(h.glow.x, h.glow.y, h.glow.z, 0)
        var f = RenderFrame(uniforms: u); f.chunks = Array(chunks.indices); f.lights = lights; f.blended = blend; f.additive = add
        for (i, b) in buckets.enumerated() where !b.isEmpty { f.batches.append(Batch(mesh: i, instances: b, castsShadow: true)) }
        return f
    }
    private func contour(_ mesh: Int, _ t: Affine, _ c: F3, _ width: Float = 1) { outlines[mesh, default: []].append(Instance(t, tint: F4(c.x, c.y, c.z, 1), fx: F4(width, 0, 0, 0))) }
    static func bossRim(_ id: String) -> F3 { switch id { case "mesterul": F3(0.45, 0.8, 1.2); case "matca": F3(1, 0.62, 0.7); case "ocnasul": F3(1, 0.75, 0.4); case "stingatorul": F3(1, 0.5, 1); case "crivatul": F3(1, 0.78, 0.5); case "regina": F3(0.75, 0.6, 1.2); case "arhivarul": F3(1, 0.85, 0.5); case "ceasornicareasa": F3(0.5, 0.9, 1.25); case "dintaiul": F3(1, 0.42, 0.4); case "gradinarul": F3(0.8, 0.65, 1.2); default: F3(0.75, 1.1, 0.4) } }
    /// Decorul mișcător: raze, ceață, roți, ciuperci, rune, cioburi.
    private func scenery(_ put: (Int, Affine, F4, F4) -> Void, _ blend: inout [FXVertex], _ add: inout [FXVertex], _ lights: inout [PointLight], _ right: F3, _ up: F3) {
        let c = theme.accent, one = F4(1, 1, 1, 0)
        for f in features where abs(f.p.x - focus.x) < 17 && abs(f.p.z - focus.z) < 17 {
            switch f.kind {
            case .shaft:
                guard quality.shadows else { continue }
                let out = f.angle == 0 ? F3(0, 0, 1) : F3(1, 0, 0), side = f.angle == 0 ? F3(1, 0, 0) : F3(0, 0, -1), k = mix(theme.sun, c, 0.3)
                for (w, o, a) in [(Float(0.34), Float(0), Float(0.26)), (0.2, 0.16, 0.2), (0.24, -0.15, 0.18)] { let a0 = f.p + side * o, b0 = f.p + out * 2.5 + side * (o * 2.2) - F3(0, 1.7, 0); quadFX(&add, a0 - side * w * 0.7 + F3(0, 0.25, 0), a0 + side * w * 0.7 + F3(0, 0.25, 0), b0 + side * w * 1.5, b0 - side * w * 1.5, F4(k.x, k.y, k.z, a), FX.shaft, z: f.seed * 9 + o) }
                disc(&add, F3(f.p.x, 0.05, f.p.z) + out * 2.2, 0.95, F4(k.x, k.y, k.z, 0.16))
            case .fogBank: guard quality.shadows else { continue }; let r = f.scale, m = theme.mist; quadFX(&blend, f.p + F3(-r, 0, -r), f.p + F3(r, 0, -r), f.p + F3(r, 0, r), f.p + F3(-r, 0, r), F4(m.x, m.y, m.z, 0.42), FX.fog, z: f.seed)
            case .gear: put(lib.mesh("d_roata"), .move(f.p) * .rotY(f.angle) * .rotZ(time * (f.seed < 0 ? -1.15 : 0.7) + f.seed) * .scale(f.scale), one, .zero)
            case .mushroom: let q = 0.02 * sin(time * 0.9 + f.angle); put(lib.mesh("d_ciuperca"), .move(f.p) * .rotY(f.angle) * .rotX(q) * .rotZ(q * 0.7) * .scale(f.scale), F4(0.85 + 0.3 * f.seed, 1, 1, 0), .zero); lights.append(PointLight(f.p + F3(0, 1.8 * f.scale, 0), radius: 3.4 * f.scale, color: c, intensity: 0.75))
            case .crystal: put(lib.mesh("d_cristal"), .move(f.p) * .rotY(f.angle) * .scale(f.scale), one, .zero); if f.scale > 0.6 { lights.append(PointLight(f.p + F3(0, 1.1 * f.scale, 0), radius: 2.6 * f.scale, color: c, intensity: 0.6)) }
            case .shard: put(lib.mesh("d_ciob"), .move(f.p + F3(0, 0.16 * sin(time * 0.8 + f.seed), 0)) * .rotY(f.angle + time * 0.12) * .rotX(0.12 * sin(time * 0.5 + f.seed)) * .scale(f.scale), one, .zero)
            case .rune: let p = f.p + F3(0, 0.12 * sin(time * 1.3 + f.seed), 0), w = 0.75 + 0.25 * sin(time * 2 + f.seed); put(lib.mesh("d_runa\(Int(abs(f.seed)) % 4)"), .move(p) * .rotY(0.785 + 0.5 * sin(time * 0.6 + f.seed)) * .scale(f.scale), F4(w, w, w, 0), .zero); disc(&add, p, 0.55 * f.scale, F4(c.x, c.y, c.z, 0.3 * w), billboard: (right, up)); lights.append(PointLight(p, radius: 2.4, color: c, intensity: 0.6 * w))
            case .spray: if !reduceEffects, abs(f.p.x - focus.x) < 9, abs(f.p.z - focus.z) < 9, rng.chance(0.1 * beat) { particles.append(Particle(p: f.p + F3(r(-0.4, 0.4), 0.05, r(-0.4, 0.4)), v: F3(r(-0.3, 0.3), r(0.8, 1.6), r(-0.3, 0.3)), c: F3(0.55, 0.85, 0.95), e: 0.5, size: 0.05, life: 0.6, max: 0.6, gravity: 4, spin: 1, drag: 0.2)) }
            case .ice: put(lib.mesh("d_gheata"), .move(f.p) * .rotY(f.angle) * .scale(f.scale), one, .zero); if f.scale > 0.9 { lights.append(PointLight(f.p + F3(0, 1.2 * f.scale, 0), radius: 2.4 * f.scale, color: c, intensity: 0.5)) }
            case .comb: put(lib.mesh("d_fagure"), .move(f.p) * .rotY(f.angle) * .scale(f.scale), one, .zero); if f.scale > 0.9 { lights.append(PointLight(f.p + F3(0, 0.9 * f.scale, 0), radius: 2.6 * f.scale, color: c, intensity: 0.7)) }
            case .book: put(lib.mesh("d_carte"), .move(f.p + F3(0, 0.12 * sin(time * 0.9 + f.seed), 0)) * .rotY(f.angle + 0.35 * sin(time * 0.4 + f.seed)) * .rotX(0.35 + 0.1 * sin(time * 0.7 + f.seed)) * .scale(f.scale), F4(0.8 + 0.4 * hash(Int(f.seed), 3), 0.8 + 0.4 * hash(Int(f.seed), 5), 1, 0), .zero)
            case .dial: put(lib.mesh("d_cadran"), .move(f.p) * .rotY(f.angle) * .scale(f.scale), one, .zero)
                for (rate, l) in [(Float(0.5), Float(0.42)), (0.06, 0.28)] { put(lib.mesh("d_limba"), .move(f.p) * .rotY(f.angle) * .move(0, 0, 0.16 * f.scale) * .rotZ(-(time * rate + f.seed).rounded(.down) * 0.5236) * .rotX(.pi / 2) * .scale(l * f.scale * 1.6), one, .zero) }
            case .tree: let q = 0.018 * sin(time * 0.8 + f.angle); put(lib.mesh("d_copac"), .move(f.p) * .rotY(f.angle) * .rotX(q) * .rotZ(q * 0.7) * .scale(f.scale), one, .zero); lights.append(PointLight(f.p + F3(0, 2 * f.scale, 0), radius: 3 * f.scale, color: c, intensity: 0.5))
                if !reduceEffects, abs(f.p.x - focus.x) < 9, abs(f.p.z - focus.z) < 9, rng.chance(0.03 * beat) { particles.append(Particle(p: f.p + F3(r(-1.6, 1.6), 2.6 * f.scale, r(-1.6, 1.6)), v: F3(r(-0.1, 0.4), -0.45, r(-0.2, 0.2)), c: F3(0.88, 0.78, 1), e: 0.25, size: 0.06, life: 3.4, max: 3.4, gravity: 0, spin: 2, drag: 0.1)) }
            case .rib: put(lib.mesh("d_coasta"), .move(f.p) * .rotY(f.angle) * .scale(f.scale), one, .zero)
            case .embers: if !reduceEffects, abs(f.p.x - focus.x) < 9, abs(f.p.z - focus.z) < 9, rng.chance(0.05 * beat) { mote(f.p + F3(r(-0.5, 0.5), 0.1, r(-0.5, 0.5)), F3(1, 0.5, 0.12), size: 0.05, life: 1.8, up: 1) }
            case .smoke: if !reduceEffects, rng.chance(0.05 * beat) { particles.append(Particle(p: f.p, v: F3(0.1, 0.5, 0), c: F3(repeating: 0.2), e: 0, size: 0.14, life: 2, max: 2, gravity: 0, spin: 1, drag: 0.2)) }
            }
        }
    }
    private func quadFX(_ o: inout [FXVertex], _ a: F3, _ b: F3, _ c: F3, _ d: F3, _ k: F4, _ kind: Float, z: Float = 0, w: Float = 0) { let v = [FXVertex(a, k, -1, kind == FX.fog || kind == FX.circle || kind == FX.sigil || kind == FX.cone || kind == FX.dome ? -1 : 0, kind: kind, z: z, w: w), FXVertex(b, k, 1, kind == FX.fog || kind == FX.circle || kind == FX.sigil || kind == FX.cone || kind == FX.dome ? -1 : 0, kind: kind, z: z, w: w), FXVertex(c, k, 1, 1, kind: kind, z: z, w: w), FXVertex(d, k, -1, 1, kind: kind, z: z, w: w)]; o += [v[0], v[1], v[2], v[0], v[2], v[3]] }
    private func weight(_ l: PointLight) -> Float { let d = F3(l.p.x, l.p.y, l.p.z) - focus; return l.c.w * l.p.w / (2 + length(d)) }

    /// Când bossul acoperă eroul, eroul se desenează mai aproape de cameră, pe aceeași rază: rămâne în același loc pe ecran, dar în fața bossului.
    private func forward(_ s: GameSim) -> Affine {
        guard s.hero.alive, let b = s.enemies.first(where: { $0.boss != nil && $0.alive && $0.state != .asleep }) else { return .scale(1) }
        let d = b.pos - s.hero.pos, front = Float(d.x + d.y) * 0.7071, side = abs(Float(d.x - d.y)) * 0.7071, R = Float(b.radius) * Float(b.scale), tall: Float = 4.6
        let k = smooth(-R - 0.8, -R * 0.4, front) * (1 - smooth(tall * 0.85, tall * 1.1, front)) * (1 - smooth(R + 0.4, R + 1.2, side))
        guard k > 0.01 else { return .scale(1) }
        let q = min(0.5, k * (max(0, front) + R + 2.2) / max(1, length(eyeNow - w3(s.hero.pos, 0.6))))
        return .move(eyeNow * q) * .scale(1 - q)
    }
    private func hero(_ s: GameSim, _ put: (Int, Affine, F4, F4) -> Void, _ blend: inout [FXVertex], _ lights: inout [PointLight]) {
        let h = s.hero, m = lib.model("hero_" + s.loadout.armor.definition().style), near = forward(s)
        var p = Pose(); p.time = time; p.walk = heroWalk; p.speed = Float(min(1, h.vel.length / 4))
        if h.swinging { p.attack = Float(h.swingT / max(0.01, h.swingDuration)); p.combo = h.combo; p.style = swingInfo.style }
        if h.rolling { p.roll = Float(h.rollT / 0.34) }
        p.draw = bowT > 0 ? 1 : 0; p.squash = squash * 0.5; if castT > 0, !h.swinging, !h.rolling { p.cast = min(1, 1 - castT / 0.9 + 0.1) }
        var root = Affine.move(w3(h.pos)) * .rotY(yaw(h.facing)) * .scale(1.02)
        if !h.alive { let k = min(1, Float(h.deadT) * 2.2); root = root * .rotX(-k * 1.5) * .move(0, k * 0.1, 0) }
        let pose = Animator.solve(m, root: root, p)
        let blink: Float = h.invulnerable > 0 && !h.rolling && h.lastHurt < 0.5 && Int(time * 24) % 2 == 0 ? 0.55 : 0
        var tint = F4(1, 1, 1, 0), fx = F4(max(blink, Float(h.hurtFlash) * 0.6), 0, 0.55, 0)
        if h.shield > 0 { tint = F4(0.95, 0.95, 1.1, 0.12); fx.z = 1.2 }
        if h.rageT > 0 { tint = F4(1.25, 0.72, 0.66, 0.2); fx.z = 1.2 }
        if h.ghostT > 0 { tint = F4(0.6, 0.85, 1.15, 0.45); fx.z = 1.6 }
        for (i, t0) in pose.parts.enumerated() { let t = near * t0; put(m.parts[i].mesh, t, tint, fx); ghosts[m.parts[i].mesh, default: []].append(Instance(t, tint: F4(1, 0.62, 0.25, 0.6))); contour(m.parts[i].mesh, t, heroRim(s.loadout.rebirths), s.bossActive ? 1.7 : 1.3) }
        for (id, t, c) in lib.honors(s.loadout.rebirths, pose.parts, time) { put(lib.mesh(id), near * t, c, .zero) }
        if s.loadout.rebirths > 0, !reduceEffects, rng.chance(0.03 * beat * Double(min(5, s.loadout.rebirths))) { mote(w3(h.pos, r(0.3, 1.3)) + F3(r(-0.3, 0.3), 0, r(-0.3, 0.3)), heroRim(s.loadout.rebirths), size: 0.04, life: 1, up: 0.8) }
        let w = s.loadout.melee, style = w.definition().style, shape = w.definition().model, idle = s.mode == .camp && !h.swinging
        let rim = heroRim(s.loadout.rebirths)
        func hold(_ id: String, _ t0: Affine, _ r: Rarity) { let t = near * t0; put(lib.mesh(id), t, F4(1, 1, 1, 0), F4(fx.x, 0, 0.55, charm(r))); contour(lib.mesh(id), t, r == .comun ? rim : rarityColor(r), 0.8) }
        let back = pose.parts[0] * .move(0, 0.34, -0.33)
        if bowT > 0 { let r = s.loadout.ranged; hold(r.definition().model, pose.offhand * .rotX(1.55), r.rarity) }
        else if idle { // în tabără arma stă pe spate, în diagonală
            hold(shape, back * .rotZ(style == "spear" || style == "scythe" ? 0.5 : 2.45) * .move(0, style == "spear" || style == "scythe" ? 0 : -0.3, 0), w.rarity)
        } else {
            let grip: Affine = h.swinging ? .rotX(2.75) : .rotX(0.95) * .rotZ(-0.28)
            hold(shape, pose.hand * grip, w.rarity)
            if style == "daggers" { hold(shape, pose.offhand * (h.swinging ? .rotX(2.75) : .rotX(0.95) * .rotZ(0.28)), w.rarity) }
        }
        if w.rarity != .comun { let c = rarityColor(w.rarity), q = idle ? w3(h.pos, 0.8) : pose.hand.apply(F3(0, 0.3, 0.4)); lights.append(PointLight(q, radius: 2.6, color: c, intensity: w.rarity >= .unic ? 1 : 0.7)); if !reduceEffects, rng.chance(0.10 * beat) { mote(q + F3(r(-0.25, 0.25), r(-0.3, 0.3), r(-0.25, 0.25)), c, size: 0.045, life: 0.8, up: 0.5) } }
        // jarul din piept luminează în jurul eroului
        let flick = 1 + 0.08 * sin(time * 11) + 0.05 * sin(time * 17)
        lights.append(PointLight(w3(h.pos, 1.15), radius: 6.5 * (0.45 + 0.55 * Float(h.light)), color: mix(F3(1, 0.66, 0.36), F3(1, 0.86, 0.7), min(1, Float(s.loadout.rebirths) / 5)), intensity: 1.25 * flick))
        // săgeți care arată drumul spre obiectiv
        if guideA > 0.05 { let u = Vec2.fromAngle(Double(guideAngle)); for k in 0..<3 { let ph = (time * 1.2 + Float(k) / 3).truncatingRemainder(dividingBy: 1), a = w3(h.pos + u * (1.15 + Double(ph) * 1.1), 0.04), q = w3(u.perpendicular) * 0.17, c = F4(1, 0.72, 0.28, guideA * sin(ph * .pi) * 0.85); tri(&blend, a + q, a - q, a + w3(u) * 0.24, c) } }
        // săgeată de direcție discretă
        if h.alive && s.mode != .camp { let u = Vec2.fromAngle(h.facing), a = w3(h.pos + u * 0.78, 0.03), q = w3(u.perpendicular) * 0.11; tri(&blend, a + q, a - q, a + w3(u) * 0.2, F4(1, 0.85, 0.5, 0.55)) }
    }

    private func enemy(_ e: Enemy, _ put: (Int, Affine, F4, F4) -> Void, _ blend: inout [FXVertex], _ add: inout [FXVertex], _ lights: inout [PointLight], _ right: F3, _ up: F3) {
        let id = e.boss?.id ?? e.def.id, m = lib.model(id), a = anims[e.id] ?? Anim()
        if e.state == .burrowed { put(lib.mesh("sfera"), .move(w3(e.pos, -0.15)) * .rotY(time) * .scale(1.5), F4(theme.floor.x, theme.floor.y, theme.floor.z, -1), .zero); return }
        var p = Pose(); p.time = time + Float(e.id % 10); p.walk = a.walk; p.speed = Float(min(1, e.vel.length / 2.5))
        if e.state == .windup { p.windup = smooth(0, 0.6, 1 - Float(e.t) / a.windMax) }
        p.strike = a.strike
        if e.def.behavior == .dummy { p.strike = Float(max(0, 1 - e.lastHit * 2.5)) }
        var sc = Float(e.scale)
        p.phase = e.boss != nil ? e.phase : 0
        var tint = F4(1, 1, 1, 0), fx = F4(Float(e.flash * e.flash) * (e.boss != nil ? 0.16 : 0.42), 0, e.boss != nil ? -0.45 : -0.35, 0)
        var rise: Float = 0, drop: Affine = .identity
        if e.state == .spawning && e.boss == nil { // fiecare fel de trup apare altfel
            let k = min(1, max(0.02, 1 - Float(e.t) / 0.55)); fx.y = max(0, 0.75 - k)
            switch m.gait {
            case .blob: drop = .scale(1.6 - 0.6 * k, max(0.08, k * (1 + 0.3 * sin(k * .pi))), 1.6 - 0.6 * k)
            case .flyer, .floaty: rise = 2.4 * (1 - k) * (1 - k)
            case .crystal: drop = .rotY((1 - k) * 6) * .scale(max(0.05, k))
            case .crawler: rise = -0.7 * (1 - k); drop = .rotX(-0.7 * (1 - k))
            default: rise = -1.1 * (1 - k); drop = .rotY((1 - k) * 0.9)
            }
        }
        if e.def.behavior == .bomber && e.state == .windup { let q = 0.5 + 0.5 * sin(time * 38); sc *= 1 + 0.22 * p.windup; fx.x = max(fx.x, q * 0.7) }
        if e.freezeT > 0 { tint = F4(0.5, 0.85, 1.3, 0.25); p.time = 0 } else if e.frostT > 0 { tint = F4(0.7, 0.9, 1.15, 0.05) }
        if e.shade { tint = F4(0.34, 0.30, 0.62, 0.12); fx.y = max(fx.y, 0.16 + 0.06 * sin(time * 5 + Float(e.id))); if !reduceEffects, rng.chance(0.2 * beat) { mote(w3(e.pos, r(0.2, 1.1)) + F3(r(-0.3, 0.3), 0, r(-0.3, 0.3)), F3(0.5, 0.4, 0.95), size: 0.07, life: 0.7, up: 0.7) } } // ridicat din moarte: doar conturul și ochii au rămas
        if e.ward > 0 { let q = Self.right * (Float(e.radius) + 0.5), v = Self.up * (m.height * sc * 0.62 + 0.15), o = w3(e.pos, m.height * sc * 0.5); quadUV(&add, o - q - v, o + q - v, o + q + v, o - q + v, F4(1, 0.62, 0.2, 0.55 + 0.12 * sin(time * 4)), FX.dome, v0: -1, v1: 1) }
        if let el = e.elite { // elitele: coroană proprie, semn rotitor sub picioare, lumină
            let c = Self.eliteColor(el.id); fx.z = 0.7; fx.w = c.x > c.z ? 0.35 : -0.35
            quadUV(&add, w3(e.pos, 0.05) + F3(-1, 0, -1) * Float(e.radius) * 2, w3(e.pos, 0.05) + F3(1, 0, -1) * Float(e.radius) * 2, w3(e.pos, 0.05) + F3(1, 0, 1) * Float(e.radius) * 2, w3(e.pos, 0.05) + F3(-1, 0, 1) * Float(e.radius) * 2, F4(c.x, c.y, c.z, 0.6), FX.sigil, v0: -1, v1: 1, z: 1, w: time * 0.8)
            put(lib.mesh("e_" + el.id), .move(w3(e.pos, m.height * sc + 0.02 + 0.03 * sin(time * 3))) * .rotY(el.id == "insetat" || el.id == "iute" ? yaw(e.facing) : time * 1.6) * .scale(sc), F4(1, 1, 1, 0), .zero)
            lights.append(PointLight(w3(e.pos, 0.3), radius: 3, color: c, intensity: 0.55)); if !reduceEffects, rng.chance(0.12 * beat) { mote(w3(e.pos, 0.2) + F3(r(-0.4, 0.4), 0, r(-0.4, 0.4)), c, size: 0.06, life: 0.8, up: 1.4) }
        }
        if e.invulnerable > 0 { fx.x = max(fx.x, 0.07 + 0.06 * sin(time * 22)); fx.z = -0.8 } // schimbarea fazei: contur aprins, forma rămâne vizibilă
        if id == "ocnasul", e.freezeT <= 0, e.frostT <= 0 { tint = F4(0.52, 0.47, 0.58, tint.w) } // sare umedă, mai închisă decât sala
        if id == "mesterul", e.freezeT <= 0, e.frostT <= 0 { tint = F4(0.46, 0.40, 0.44, tint.w) } // zgură arsă: jarul din crăpături rămâne singurul luminos
        if id == "stingatorul", e.freezeT <= 0, e.frostT <= 0 { tint = F4(0.78, 0.74, 0.82, tint.w) }
        if e.boss != nil && e.state == .asleep { tint = F4(0.75, 0.75, 0.8, 0) }
        var lift: Float = 0
        if e.boss != nil, e.state == .windup, let b = e.boss, e.attack >= 0, b.phases[e.phase].attacks[e.attack].kind == .leap { let k = 1 - Float(e.t) / a.windMax; lift = k > 0.4 ? sin((k - 0.4) / 0.6 * .pi) * 2.6 : 0 }
        let root = Affine.move(w3(e.pos, lift + rise)) * .rotY(yaw(e.facing)) * .scale(sc) * drop
        let pose = Animator.solve(m, root: root, p)
        for (i, t) in pose.parts.enumerated() where m.parts[i].from <= p.phase && p.phase <= m.parts[i].to { put(m.parts[i].mesh, t, tint, fx); contour(m.parts[i].mesh, t, e.elite.map { Self.eliteColor($0.id) } ?? (e.boss != nil ? Self.bossRim(id) : e.shade ? F3(0.45, 0.4, 0.95) : F3(0.42, 0.10, 0.07)), e.elite != nil || e.boss != nil ? 1.5 : 0.8); if e.boss == nil && e.state != .asleep { ghosts[m.parts[i].mesh, default: []].append(Instance(t, tint: F4(1, 0.2, 0.15, 0.32))) } }
        switch id {
        case "pandar": put(lib.mesh("w_bow"), pose.offhand * .rotX(1.4), tint, fx)
        case "vanatoare": put(lib.mesh("w_bow"), pose.offhand * .rotX(1.4), tint, fx); lights.append(PointLight(w3(e.pos, 1.1), radius: 3, color: F3(1, 0.45, 0.12), intensity: 0.9))
        case "scufar": put(lib.mesh("scut"), root * .move(0.1, 0.72, 0.42) * .rotX(-0.35 * p.windup - (e.state == .recover ? 0.6 : 0)), tint, fx); put(lib.mesh("w_spear"), pose.hand * .rotX(1.5) * .scale(0.85), tint, fx)
        case "cioplitor": put(lib.mesh("w_pick"), pose.hand * .rotX(1.0), tint, fx)
        case "ocnasul": put(lib.mesh("w_boss_pick"), pose.hand * .rotX(0.9), tint, fx)
        case "mesterul": put(lib.mesh("w_boss_hammer"), pose.hand * .rotX(0.9), tint, fx)
        case "licurig": lights.append(PointLight(w3(e.pos, 0.9), radius: 2.6, color: F3(1, 0.8, 0.25), intensity: 0.9))
        case "taciunar", "colos": lights.append(PointLight(w3(e.pos, 1.1), radius: 3, color: F3(1, 0.45, 0.12), intensity: 0.9))
        case "prisma", "meduz": lights.append(PointLight(w3(e.pos, 1), radius: 2.8, color: F3(0.75, 0.45, 1), intensity: 0.8 + p.windup))
        case "acar", "cerar", "trantor", "cocon": lights.append(PointLight(w3(e.pos, 0.8), radius: 2.4, color: F3(1, 0.7, 0.2), intensity: 0.6 + p.windup))
        case "turtur", "zapor": lights.append(PointLight(w3(e.pos, 0.9), radius: 2.4, color: F3(0.5, 0.85, 1), intensity: 0.5 + p.windup))
        case "copist", "fila", "rasfoitor": lights.append(PointLight(w3(e.pos, 0.9), radius: 2.4, color: F3(0.35, 0.95, 0.8), intensity: 0.5 + p.windup))
        case "titirez", "arcar", "minutar", "pendular": lights.append(PointLight(w3(e.pos, 0.9), radius: 2.4, color: F3(0.55, 0.8, 1), intensity: 0.45 + p.windup))
        case "stins", "cenusar", "purtator": lights.append(PointLight(w3(e.pos, 0.9), radius: 2.6, color: F3(1, 0.28, 0.32), intensity: 0.6 + p.windup))
        case "sporar": if e.state == .windup { lights.append(PointLight(w3(e.pos, 0.8), radius: 3, color: F3(1, 0.4, 0.8), intensity: 1.6 * p.windup)) }
        default: break
        }
        if e.boss != nil { let dim: Float = id == "mesterul" ? 0.5 : 1; lights.append(PointLight(w3(e.pos, 2.2), radius: 6.5, color: Self.bossTone(id), intensity: (0.7 + 0.25 * Float(e.phase)) * dim)); lights.append(PointLight(w3(e.pos, 2.4) + F3(1.6, 0.6, 1.6), radius: 4.6, color: F3(1, 0.93, 0.85), intensity: 0.45 * dim)) }
        if e.target2 { // însemnat la vânătoare: ochi de jar deasupra și cerc sub picioare
            let q = w3(e.pos, m.height * sc + 0.75 + 0.08 * sin(time * 3)), g = F4(1, 0.55, 0.15, 0.95), v = right * 0.2, h = up * 0.28; tri(&blend, q - v, q + v, q - h, g); tri(&blend, q - v, q + h, q + v, g); arc(&add, w3(e.pos, 0.06), Float(e.radius) + 0.45, 0.08, time * 1.5, 4.6, F4(1, 0.55, 0.15, 0.9))
        }
        if e.cut > 0 { let o = w3(e.pos, m.height * sc * 0.5), x = Self.right * (Float(e.radius) + 0.38), y = Self.up * (m.height * sc * 0.55 + 0.1); quadUV(&add, o - x - y, o + x - y, o + x + y, o - x + y, F4(0.25, 0.85, 0.78, 0.26), FX.dome, v0: -1, v1: 1) }
        // bară de viață
        if e.boss == nil && e.def.behavior != .dummy && (e.hp < e.maxHP * 0.995 || e.elite != nil) {
            let top = w3(e.pos, m.height * sc + 0.28), w: Float = e.elite != nil ? 0.62 : 0.42, f = Float(max(0, e.hp / e.maxHP)), hh: Float = 0.045
            func bar(_ x0: Float, _ x1: Float, _ g: Float, _ c: F4) { quad(&blend, top + right * x0 - up * (hh + g), top + right * x1 - up * (hh + g), top + right * x1 + up * (hh + g), top + right * x0 + up * (hh + g), c) }
            bar(-w - 0.03, w + 0.03, 0.03, F4(0.03, 0.02, 0.05, 0.85)); let c = e.elite.map { Self.eliteColor($0.id) } ?? F3(0.95, 0.22, 0.18); bar(-w, -w + 2 * w * f, 0, F4(c.x, c.y, c.z, 1))
        }
    }
    static func eliteColor(_ id: String) -> F3 { switch id { case "iute": F3(1, 0.9, 0.3); case "blindat": F3(0.6, 0.75, 0.95); case "arzator": F3(1, 0.4, 0.1); case "insetat": F3(1, 0.15, 0.3); case "fulgerator": F3(0.5, 0.65, 1); default: F3(0.8, 0.35, 1) } }

    private func props(_ s: GameSim, _ put: (Int, Affine, F4, F4) -> Void, _ near: (Vec2, Double) -> Bool, _ blend: inout [FXVertex], _ add: inout [FXVertex], _ lights: inout [PointLight]) {
        let one = F4(1, 1, 1, 0), z = F4.zero
        for p in s.props where near(p.pos, 16) {
            let at = Affine.move(w3(p.pos))
            switch p.kind {
            case .chest, .secretChest, .campChest, .ancient:
                let m = lib.model(p.kind == .chest ? "cufar" : "cufar_secret"); var q = Pose(); q.open = p.used ? min(1, Float(p.t) * 2.5) : 0
                for (i, t) in Animator.solve(m, root: at * .rotY(0.785) * .scale(1.05), q).parts.enumerated() { put(m.parts[i].mesh, t, one, F4(0, 0, p.used ? 0 : 0.6, 0)) }
                lights.append(PointLight(w3(p.pos, 0.9), radius: 3, color: p.kind == .chest ? F3(1, 0.75, 0.3) : F3(0.4, 1, 0.9), intensity: p.used ? 0.5 : 0.9))
            case .stela:
                put(lib.mesh("stela"), at * .rotY(0.785), F4(0.86, 0.9, 0.95, 0.22 + 0.1 * sin(time * 1.7)), z); lights.append(PointLight(w3(p.pos, 0.9) + F3(0.6, 0, 0.6), radius: 3.2, color: F3(0.4, 1, 0.9), intensity: 1.5))
                if !reduceEffects, rng.chance(0.04 * beat) { mote(w3(p.pos, 0.6) + F3(r(-0.4, 0.4), 0, r(-0.4, 0.4)), F3(0.55, 1, 0.9), size: 0.04, life: 1.6, up: 0.6) }
            case .runestone:
                put(lib.mesh("piatra_semn"), at * .rotY(0.785), one, z); let on = p.used, k = Self.signs[max(0, p.tag) % 4]
                put(lib.mesh("semn\(max(0, p.tag) % 4)"), at * .rotY(0.785) * .move(0, 0.5, 0.21 + 0.02) * .scale(1.15), on ? F4(1, 1, 1, 0.2 + 0.1 * sin(time * 5)) : F4(0.62, 0.62, 0.66, -0.45), z)
                if on { lights.append(PointLight(w3(p.pos, 0.8) + F3(0.4, 0, 0.4), radius: 3, color: k, intensity: 1.3)) }
            case .crate: if !p.used { put(lib.mesh("lada"), at * .rotY(hash(p.id, 3) * 1.5) * .scale(0.95), one, z) }
            case .hearth:
                let lit = p.used || s.mode == .camp, k = Float(p.t / 0.9), hot: Float = lit ? 1 : 0
                put(lib.mesh("vatra"), at * .rotY(0.785), F4(lit ? 1 : 0.8, lit ? 1 : 0.8, lit ? 1 : 0.9, lit ? 0 : -0.75), z)
                put(lib.mesh("jar"), at * .move(0, 0.2, 0) * .rotY(0.785), lit ? F4(1, 1, 1, 0.1 * sin(time * 9)) : F4(0.35, 0.3, 0.36, -1), z)
                if lit {
                    for q in 0..<(reduceEffects ? 4 : 8) { let a = Float(q) * 0.785 + 0.3, d: Float = q == 0 ? 0 : 0.42, h: Float = (q == 0 ? 1.75 : 1.05) + 0.12 * sin(time * 7 + Float(q)), b = w3(p.pos, 0.34) + F3(cos(a) * d, 0, sin(a) * d), sd = Self.right * (q == 0 ? 0.5 : 0.3); quadUV(&add, b - sd, b + sd, b + sd + F3(0, h, 0), b - sd + F3(0, h, 0), F4(1, 0.36, 0.05, 0.9), FX.flame, v0: 0, v1: 1, z: Float(q) * 3.1) }
                    if !reduceEffects, rng.chance(0.22 * beat) { mote(w3(p.pos, 1.2) + F3(r(-0.4, 0.4), 0, r(-0.4, 0.4)), F3(1, 0.6, 0.18), size: 0.05, life: 1.7, up: 1.2) }
                    disc(&add, w3(p.pos, 0.04), 3.4, F4(1, 0.42, 0.1, 0.16 * hot)); quadUV(&add, w3(p.pos, 0.045) + F3(-2, 0, -2), w3(p.pos, 0.045) + F3(2, 0, -2), w3(p.pos, 0.045) + F3(2, 0, 2), w3(p.pos, 0.045) + F3(-2, 0, 2), F4(1, 0.5, 0.14, 0.3 + 0.08 * sin(time * 2)), FX.sigil, v0: -1, v1: 1, z: 2, w: time * 0.12)
                    if s.mode == .camp, s.loadout.rebirths > 0 { hearthHonors(w3(p.pos), min(5, s.loadout.rebirths), put, &add, &lights) }
                    lights.append(PointLight(w3(p.pos, 1.5), radius: 9, color: F3(1, 0.55, 0.2), intensity: 2.1 + 0.2 * sin(time * 13) + 0.15 * sin(time * 7.3)))
                } else if k > 0 { ringFlat(&add, w3(p.pos, 0.06), 2.3, 0.1, F4(1, 0.6, 0.2, 0.35)); arc(&add, w3(p.pos, 0.07), 1.55, 0.16, 0, k * 6.283, F4(1, 0.7, 0.25, 0.9)) }
                else { quadUV(&add, w3(p.pos, 0.05) + F3(-1.8, 0, -1.8), w3(p.pos, 0.05) + F3(1.8, 0, -1.8), w3(p.pos, 0.05) + F3(1.8, 0, 1.8), w3(p.pos, 0.05) + F3(-1.8, 0, 1.8), F4(1, 0.6, 0.2, 0.35 + 0.2 * sin(time * 3)), FX.sigil, v0: -1, v1: 1, z: 2) }
            case .exit:
                put(lib.mesh("portal"), at * .rotY(0.785), one, z); put(lib.mesh("portal_miez"), at * .rotY(0.785) * .move(0, 0, 0.02 * sin(time * 4)), F4(1, 1, 1, 0.3 + 0.2 * sin(time * 5)), z); lights.append(PointLight(w3(p.pos, 1.3), radius: 6, color: F3(1, 0.6, 0.25), intensity: 2))
            case .blacksmith, .merchant:
                let smith = p.kind == .blacksmith, m = lib.model(smith ? "fierar" : "negustor"); var q = Pose(); q.time = time + Float(p.id)
                if smith { q.windup = max(0, sin(time * 2.6)) * 0.8; q.strike = max(0, sin(time * 2.6 + 2)) }
                let face = p.pos.distance(s.hero.pos) < 4 ? yaw((s.hero.pos - p.pos).angle) : 0.785
                let pose = Animator.solve(m, root: at * .rotY(face), q); for (i, t) in pose.parts.enumerated() { put(m.parts[i].mesh, t, one, F4(0, 0, 0.4, 0)) }
                if smith { put(lib.mesh("w_hammer"), pose.hand * .rotX(1.2) * .scale(0.8), one, z); put(lib.mesh("nicovala"), .move(w3(p.pos + Vec2(0.95, 0.75))) * .rotY(0.5) * .scale(1.15), one, z); lights.append(PointLight(w3(p.pos + Vec2(0.9, 0.7), 1), radius: 3.5, color: F3(1, 0.5, 0.15), intensity: 1.0));
                    let o = w3(GameSim.campForge); put(lib.mesh("cuptor"), .move(o) * .rotY(0.4), one, z); lights.append(PointLight(o + F3(0.6, 0.6, 1.1), radius: 4.2, color: F3(1, 0.45, 0.12), intensity: 1.7 + 0.2 * sin(time * 11)))
                    if rng.chance(0.3 * beat) { particles.append(Particle(p: o + F3(r(-0.1, 0.1), 2.6, r(-0.1, 0.1)), v: F3(r(0, 0.25), r(0.5, 0.8), r(-0.1, 0.1)), c: F3(repeating: r(0.18, 0.3)), e: 0, size: 0.17, life: 2.2, max: 2.2, gravity: 0, spin: 1, drag: 0.2)) }
                    if sin(time * 2.6 + 2) > 0.97 { burst(w3(p.pos + Vec2(0.95, 0.75), 0.75), F3(1, 0.7, 0.2), 3, speed: 2, size: 0.05, life: 0.4, up: 3, e: 1) } }
                else { put(lib.mesh("taraba"), .move(w3(p.pos + Vec2(-0.2, -1.15))) * .scale(0.95), one, z) }
            case .map: put(lib.mesh("harta"), at * .rotY(0.785), one, z); lights.append(PointLight(w3(p.pos, 1.3), radius: 3, color: F3(1, 0.8, 0.5), intensity: 0.9))
            default: break
            }
            if s.nearby?.id == p.id { ringFlat(&add, w3(p.pos, 0.06), 0.95, 0.07, F4(1, 0.85, 0.4, 0.6 + 0.3 * sin(time * 6))) }
        }
        if s.mode == .camp { camp(s, put, &add, &lights) }
        drawEcho(s, put, &blend, &add)
        // porți închise
        let fx = Int(focus.x), fz = Int(focus.z)
        for y in max(0, fz - 14)...max(0, min(s.dungeon.height - 1, fz + 14)) { for x in max(0, fx - 14)...max(0, min(s.dungeon.width - 1, fx + 14)) where s.dungeon[x, y] == .gate {
            let along = s.dungeon[x - 1, y] == .gate || s.dungeon[x + 1, y] == .gate, c = F3(Float(x) + 0.5, 0, Float(y) + 0.5)
            put(lib.mesh("bariera"), .move(c) * .rotY(along ? 0 : .pi / 2) * .scale(1, 0.9 + 0.03 * sin(time * 6), 1), F4(1, 1, 1, 0.15 + 0.15 * sin(time * 5 + Float(x))), z); lights.append(PointLight(c + F3(0, 1, 0), radius: 3.5, color: F3(1, 0.5, 0.2), intensity: 1.1))
        } }
    }
    /// Culorile celor patru semne de pe pietre.
    static let signs = [F3(0.4, 1, 0.75), F3(1, 0.8, 0.3), F3(1, 0.42, 0.55), F3(0.45, 0.7, 1)]
    /// Ecoul: o copie de umbră a eroului, pe urmele lui.
    private func drawEcho(_ s: GameSim, _ put: (Int, Affine, F4, F4) -> Void, _ blend: inout [FXVertex], _ add: inout [FXVertex]) {
        guard let e = s.echo, e.pos.distance(s.hero.pos) > 0.4 else { return }
        let m = lib.model("hero_" + s.loadout.armor.definition().style), k: Float = e.live ? (e.rest > 0 ? 0.35 : 1) : 0.2
        var p = Pose(); p.time = time; p.walk = time * 9; p.speed = 0.8
        let pose = Animator.solve(m, root: .move(w3(e.pos)) * .rotY(yaw(e.facing)) * .scale(1.02), p)
        for (i, t) in pose.parts.enumerated() { put(m.parts[i].mesh, t, F4(0.16, 0.1, 0.3, 0.05 + 0.25 * k), F4(0, 0, 1.4 * k, 0)); if k > 0.5 { contour(m.parts[i].mesh, t, F3(1, 0.44, 0.05), 1.1) } }
        disc(&blend, w3(e.pos, 0.04), 0.7, F4(0.1, 0.04, 0.2, 0.5 * k)); if e.live { ringFlat(&add, w3(e.pos, 0.06), Float(s.mechanic.size), 0.07, F4(1, 0.44, 0.05, 0.8 * k)) }
        if !reduceEffects, rng.chance(0.3 * beat * Double(k)) { mote(w3(e.pos, r(0.2, 1.2)) + F3(r(-0.25, 0.25), 0, r(-0.25, 0.25)), F3(0.6, 0.4, 1), size: 0.06, life: 0.8, up: 0.5) }
    }
    /// Vatra din tabără ține minte fiecare renaștere: pietre cu rune în jur, apoi o coroană de jar, apoi o coloană de foc alb.
    private func hearthHonors(_ p: F3, _ n: Int, _ put: (Int, Affine, F4, F4) -> Void, _ add: inout [FXVertex], _ lights: inout [PointLight]) {
        let white = heroRim(n)
        for k in 0..<(n + 2) { // o piatră în plus la fiecare viață
            let a = Float(k) / Float(n + 2) * 6.2832 + 0.4, q = p + F3(cos(a), 0, sin(a)) * 1.62
            put(lib.mesh("d_menhir"), .move(q) * .rotY(-a + .pi / 2) * .scale(0.85 + 0.12 * Float(k % 3)), F4(1, 1, 1, 0.12 + 0.12 * sin(time * 2 + Float(k))), .zero)
        }
        for k in 0..<(2 * n) { let a = time * 0.7 + Float(k) / Float(2 * n) * 6.2832, q = p + F3(cos(a) * 0.95, 1.75 + 0.12 * sin(time * 2 + Float(k)), sin(a) * 0.95); put(lib.mesh("d_ciobjar"), .move(q) * .rotY(-a) * .scale(0.9), F4(white.x, white.y, white.z, 0.5), .zero) }
        let h: Float = 1.7 + 0.35 * Float(n), sd = Self.right * 0.42
        quadUV(&add, p + F3(0, 0.4, 0) - sd, p + F3(0, 0.4, 0) + sd, p + F3(0, 0.4 + h, 0) + sd, p + F3(0, 0.4 + h, 0) - sd, F4(white.x, white.y * 0.8, white.z * 0.7, 0.35 + 0.09 * Float(n)), FX.flame, v0: 0, v1: 1, z: 40)
        if n >= 3 { let w = Self.right * 0.5; quadUV(&add, p - w, p + w, p + F3(0, 6, 0) + w, p + F3(0, 6, 0) - w, F4(white.x, white.y, white.z, 0.1 + 0.05 * Float(n)), FX.shaft, v0: 0, v1: 1, z: 7) }
        lights.append(PointLight(p + F3(0, 2.2, 0), radius: 7, color: white, intensity: 0.35 * Float(n)))
    }
    /// Tabăra crește: la fiecare zonă terminată apare un trofeu pe soclul lui, un felinar în plus și focuri mai vii.
    private func camp(_ s: GameSim, _ put: (Int, Affine, F4, F4) -> Void, _ add: inout [FXVertex], _ lights: inout [PointLight]) {
        let one = F4(1, 1, 1, 0), z = F4.zero, n = campStage
        put(lib.mesh("cort"), .move(w3(GameSim.campTent)) * .rotY(0.785), one, z); lights.append(PointLight(w3(GameSim.campTent, 0.8) + F3(0.7, 0, 0.7), radius: 2.8, color: F3(1, 0.7, 0.35), intensity: 0.9))
        // fiecare zonă terminată aprinde o rună lângă vatră și întinde o ghirlandă în culoarea ei
        let ids = Theme.zones, posts = GameSim.campDecor.compactMap { d -> F3? in if case .lantern = d.kind { return w3(d.pos, 1.95) }; return nil }
        if let h = s.props.first(where: { $0.kind == .hearth }) {
            for k in 0..<10 {
                let a = Float(k) * 0.6283 + 0.5, c = Theme.of(ids[k]).accent, on = k < n, q = w3(h.pos, 0.05) + F3(cos(a), 0, sin(a)) * (k % 2 == 0 ? 2.0 : 2.3), e: Float = 0.42, g = c * c
                quadUV(&add, q + F3(-e, 0, -e), q + F3(e, 0, -e), q + F3(e, 0, e), q + F3(-e, 0, e), F4(g.x, g.y, g.z, on ? 0.95 : 0.16), FX.sigil, v0: -1, v1: 1, z: Float(k % 3), w: on ? time * 0.5 : 0.3)
                if on { put(lib.mesh("d_runa1"), .move(q + F3(0, 0.42 + 0.05 * sin(time * 1.8 + a), 0)) * .rotY(0.785 + 0.5 * sin(time * 0.6 + a)) * .scale(0.8), F4(g.x, g.y, g.z, 0.25), z); if rng.chance(0.05 * beat) { mote(q + F3(r(-0.2, 0.2), 0.1, r(-0.2, 0.2)), c, size: 0.05, life: 1.4, up: 0.9) } }
            }
        }
        for (k, l) in [(0, 1), (0, 2), (1, 3), (2, 4), (4, 3)].enumerated() where k < n && l.0 < posts.count && l.1 < posts.count {
            let a = posts[l.0], b = posts[l.1], c0 = Theme.of(ids[k]).accent, c1 = k + 5 < n ? Theme.of(ids[k + 5]).accent : c0, d = b - a, m = max(4, Int(length(d) / 0.46)), turn = Affine.rotY(atan2(-d.z, d.x))
            for i in 0...m { let u = Float(i) / Float(m), sag = -0.62 * 4 * u * (1 - u), p = mix(a, b, u) + F3(0, sag, 0), v: Float = i % 2 == 0 ? 1 : 0.62, c = i % 2 == 0 ? c0 : c1; put(lib.mesh("fanion"), .move(p) * turn * .rotX(0.16 * sin(time * 2.2 + Float(i) * 0.8)), F4(0.05 + 1.0 * c.x * c.x * v, 0.04 + 1.0 * c.y * c.y * v, 0.05 + 1.0 * c.z * c.z * v, 0), z) }
        }
        for (k, d) in GameSim.campDecor.enumerated() {
            let p = w3(d.pos), done = k < n, t = Affine.move(p)
            switch d.kind {
            case .trophy(let i):
                put(lib.mesh("soclu"), t, i < n ? one : F4(0.8, 0.8, 0.85, 0), z); guard i < n else { continue }
                let top = p + F3(0, 0.68, 0), c = Theme.of(ids[i]).accent, bob: Float = 0.05 * sin(time * 1.5 + Float(i))
                switch i {
                case 0: put(lib.mesh("d_ciuperca"), .move(top) * .scale(0.3), one, z)
                case 1: put(lib.mesh("cupa_apa"), .move(top), one, z); if rng.chance(0.25 * beat) { mote(top + F3(r(-0.25, 0.25), 0.6, r(-0.25, 0.25)), F3(0.5, 0.9, 1), size: 0.05, life: 0.9, up: 0.9) }
                case 2: put(lib.mesh("d_cristal"), .move(top) * .rotY(0.4) * .scale(0.42), one, z)
                case 3: put(lib.mesh("d_roata"), .move(top + F3(0, 0.52, 0)) * .rotY(0.785) * .rotZ(time * 0.6) * .scale(0.6), one, z)
                case 5: put(lib.mesh("d_gheata"), .move(top) * .rotY(0.4) * .scale(0.42), one, z)
                case 6: put(lib.mesh("d_fagure"), .move(top) * .rotY(0.785) * .scale(0.42), one, z)
                case 7: put(lib.mesh("d_carte"), .move(top + F3(0, 0.45 + bob, 0)) * .rotY(0.785 + 0.4 * sin(time * 0.6)) * .rotX(0.3) * .scale(1.1), one, z)
                case 8: put(lib.mesh("d_cadran"), .move(top + F3(0, 0.55, 0)) * .rotY(0.785) * .scale(0.5), one, z)
                case 9: put(lib.mesh("inima"), .move(top + F3(0, 0.6 + bob, 0)) * .rotY(0.785 + 0.4 * sin(time * 0.7)) * .scale(1.9 + 0.12 * sin(time * 4)), F4(1.1, 0.7, 0.6, 0.35), z)
                default: put(lib.mesh("d_runa1"), .move(top + F3(0, 0.6 + bob, 0)) * .rotY(0.785 + 0.4 * sin(time * 0.7)) * .scale(1.2), one, z)
                }
                lights.append(PointLight(top + F3(0.3, 0.6, 0.3), radius: 2.8, color: c, intensity: 0.9)); disc(&add, p + F3(0, 0.03, 0), 0.9, F4(c.x, c.y, c.z, 0.2))
            case .lantern(let need): guard n >= need else { continue }; put(lib.mesh("felinar"), t * .rotY(0.785), one, z); lights.append(PointLight(p + F3(0.1, 1.3, 0.1), radius: 3.6, color: F3(1, 0.72, 0.34), intensity: 1.0 + 0.08 * sin(time * 9 + Float(k)))); disc(&add, p + F3(0.12, 1.34, -0.12), 0.35, F4(1, 0.7, 0.3, 0.4), billboard: (Self.right, Self.up))
            case .barrel: put(lib.mesh("butoi"), t * .rotY(Float(k)), one, z); if n >= 2 { put(lib.mesh("butoi"), t * .move(0.05, 0.86, 0.02) * .rotY(Float(k) + 1) * .scale(0.8), one, z) }
            case .crate: put(lib.mesh("lada"), t * .rotY(0.2 * Float(k)), one, z); if n >= 1 { put(lib.mesh(done ? "lada" : "butoi"), t * .move(0.04, 0.72, 0) * .rotY(0.5) * .scale(0.72), one, z) }
            }
        }
    }
    private func pickup(_ p: Pickup, _ put: (Int, Affine, F4, F4) -> Void, _ add: inout [FXVertex], _ lights: inout [PointLight]) {
        let hop = Float(max(0, 0.45 - p.age)) * 2 * Float(p.age) * 4, y = 0.32 + 0.07 * sin(time * 3 + Float(p.id)) + hop, m = Affine.move(w3(p.pos, y)) * .rotY(time * 2.4 + Float(p.id))
        switch p.kind {
        case .coin: put(lib.mesh("moneda"), m, F4(1, 1, 1, 0.1), .zero)
        case .arrows: put(lib.mesh("sageti"), m, F4(1, 1, 1, 0.15), .zero)
        case .heart: put(lib.mesh("inima"), m, F4(1, 1, 1, 0.2), .zero)
        case .essence: put(lib.mesh("esenta"), m, F4(1, 1, 1, 0.2), .zero)
        case .relic: put(lib.mesh("relicva"), m * .move(0, 0.2, 0) * .scale(1.2), F4(1, 1, 1, 0.2), .zero); ray(&add, p.pos, F3(0.35, 1, 0.9), 3.4); lootSign(&add, p.pos, F3(0.35, 1, 0.9), 2); lights.append(PointLight(w3(p.pos, 1), radius: 4, color: F3(0.35, 1, 0.9), intensity: 1.6))
        case .item(let i): put(lib.mesh("prada_" + i.rarity.rawValue), m * .move(0, 0.12, 0) * .scale(1.15), F4(1, 1, 1, 0.15), .zero); let c = rarityColor(i.rarity); if i.rarity != .comun { ray(&add, p.pos, c, i.rarity == .mitic ? 5.6 : i.rarity == .unic ? 4.4 : 3); lootSign(&add, p.pos, c, i.rarity >= .unic ? 2 : 1); lights.append(PointLight(w3(p.pos, 1), radius: 4, color: c, intensity: i.rarity >= .unic ? 2 : 1.3)) } else { ringFlat(&add, w3(p.pos, 0.05), 0.35, 0.05, F4(c.x, c.y, c.z, 0.5)) }
        }
    }

    // MARK: Mecanicile zonelor și însoțitorul
    private func mechanics(_ s: GameSim, _ near: (Vec2, Double) -> Bool, _ put: (Int, Affine, F4, F4) -> Void, _ blend: inout [FXVertex], _ add: inout [FXVertex], _ lights: inout [PointLight], _ right: F3, _ up: F3) {
        let one = F4(1, 1, 1, 0), z = F4.zero, m = s.mechanic
        for v in s.vents where near(v.pos, 14) {
            switch m.kind {
            case .spori: // bășica se umflă cât se reîncarcă și tremură înainte să se spargă
                let k = Float(1 - max(0, v.cd) / max(0.1, m.every)), hot = s.telegraphs.contains { $0.wild && $0.pos == v.pos }, q: Float = hot ? 1.25 + 0.07 * sin(time * 40) : (0.45 + 0.55 * k) * (1 + 0.04 * sin(time * 2 + Float(v.id)))
                put(lib.mesh("d_basica"), .move(w3(v.pos)) * .rotY(Float(v.id)) * .scale(q, q * (hot ? 1.1 : 1), q), F4(1, 1, 1, hot ? 0.4 : 0.08 * k), z); if k > 0.9 { lights.append(PointLight(w3(v.pos, 0.5), radius: 1.8, color: F3(0.75, 0.95, 0.3), intensity: 0.5)) }
            case .guri:
                let hot = s.telegraphs.first { $0.wild && $0.pos == v.pos }.map { Float($0.t / $0.duration) } ?? 0
                put(lib.mesh("d_gura"), .move(w3(v.pos)), F4(1 + hot, 1 + 0.4 * hot, 1, 0.35 * hot), z); disc(&add, w3(v.pos, 0.06), 0.55, F4(1, 0.4, 0.08, 0.2 + 0.6 * hot)); if hot > 0 { lights.append(PointLight(w3(v.pos, 0.6), radius: 2.6, color: F3(1, 0.5, 0.15), intensity: 1.4 * hot)); if !reduceEffects, rng.chance(0.4 * beat) { mote(w3(v.pos, 0.1) + F3(r(-0.3, 0.3), 0, r(-0.3, 0.3)), F3(1, 0.6, 0.15), size: 0.05, life: 0.8, up: 2) } }
            case .glife:
                guard let o = v.partner else { break }
                let hot = s.telegraphs.first { $0.wild && $0.pos == v.pos }.map { Float($0.t / $0.duration) } ?? 0, a = w3(v.pos, 0.05), b = w3(o, 0.05), w: Float = 0.5 + 0.5 * hot
                for q in [a, b] { put(lib.mesh("d_glifa"), .move(q - F3(0, 0.05, 0)), F4(1, 1, 1, 0.15 + 0.6 * hot), z); quadUV(&add, q + F3(-0.5, 0.02, -0.5), q + F3(0.5, 0.02, -0.5), q + F3(0.5, 0.02, 0.5), q + F3(-0.5, 0.02, 0.5), F4(0.6, 0.55, 1, 0.35 + 0.6 * hot), FX.sigil, v0: -1, v1: 1, z: 1, w: time * (0.4 + 3 * hot)) }
                let d = normalize(b - a), n = F3(-d.z, 0, d.x) * 0.045; band(&add, a, b, n, F4(0.55, 0.5, 1, 0.22 * w)); if hot > 0 { lights.append(PointLight(a + F3(0, 0.5, 0), radius: 2.4, color: F3(0.6, 0.6, 1), intensity: 1.3 * hot)) }
            default: break
            }
        }
        if m.kind == .maree, s.tide > 0 { // apa urcă din maluri: strat subțire pe dalele joase, cu spumă la margine
            let k = Float(s.tide), fx = Int(focus.x), fz = Int(focus.z), h = 0.02 + 0.09 * k, c = theme.liquid
            for y in (fz - 10)...(fz + 10) { for x in (fx - 10)...(fx + 10) where s.dungeon.cover(x, y) == 3 {
                let a = F3(Float(x), h, Float(y)); quad(&blend, a, a + F3(1, 0, 0), a + F3(1, 0, 1), a + F3(0, 0, 1), F4(c.x * 0.55, c.y * 0.6, c.z * 0.65, 0.62 * k))
                for (dx, dy, p, q, i) in [(1, 0, F3(1, 0, 0), F3(1, 0, 1), F3(-0.13, 0, 0)), (-1, 0, F3(0, 0, 0), F3(0, 0, 1), F3(0.13, 0, 0)), (0, 1, F3(0, 0, 1), F3(1, 0, 1), F3(0, 0, -0.13)), (0, -1, F3(0, 0, 0), F3(1, 0, 0), F3(0, 0, 0.13))] as [(Int, Int, F3, F3, F3)] where s.dungeon[x + dx, y + dy].walkable && s.dungeon.cover(x + dx, y + dy) != 3 {
                    let w = 0.8 + 0.4 * sin(time * 2 + Float(x + y)); quad(&blend, a + p, a + q, a + q + i * w, a + p + i * w, F4(0.8, 0.95, 1, 0.6 * k))
                }
                let g = (time * 0.5 + hash(x, y)).truncatingRemainder(dividingBy: 1); if quality.shadows, hash(x, y, Int(time * 0.5 + hash(x, y))) > 0.8 { ringFlat(&add, a + F3(0.5, 0.01, 0.5), 0.1 + 0.4 * g, 0.03, F4(0.6, 0.9, 1, 0.5 * (1 - g) * k)) }
            } }
        }
        for h in s.hands where near(h.pos, 15) {
            let l = Float(h.length), u = w3(Vec2.fromAngle(h.angle)), n = w3(Vec2.fromAngle(h.angle).perpendicular), p = w3(h.pos, 0.04)
            put(lib.mesh("d_butuc"), .move(w3(h.pos)) * .rotY(-Float(h.angle)), one, z); put(lib.mesh("d_limba"), .move(w3(h.pos, 0.42)) * .rotY(-Float(h.angle)) * .scale(l, 1.6, 1.6), F4(1, 1, 1, 0.12), F4(0, 0, 0.7, 0))
            ringFlat(&blend, p, l, 0.05, F4(1, 0.8, 0.35, 0.35)) // până unde ajunge
            let side = n * Float(h.rate > 0 ? 1 : -1); for k in 1...3 { let o = side * (0.22 * Float(k)); band(&add, p + u * 0.4 + o, p + u * l + o * (1 + 0.6 * Float(k)), side * 0.1, F4(1, 0.72, 0.28, 0.34 / Float(k))) } // partea spre care se rotește
            lights.append(PointLight(w3(h.pos, 0.9), radius: 3.4, color: F3(1, 0.8, 0.45), intensity: 0.9))
        }
        for p in s.pulses where p.r > 0 { // cercul întunecat: miez negru, margini aprinse
            let c = theme.accent, q = w3(p.pos, 0.07), f = min(1, Float((p.reach - p.r) / 2)), r = Float(p.r)
            ringFlat(&blend, q, r, 0.42, F4(0.04, 0.0, 0.02, 0.8 * f)); ringFlat(&add, q + F3(0, 0.02, 0), r + 0.3, 0.09, F4(c.x, c.y, c.z, 0.95 * f)); ringFlat(&add, q + F3(0, 0.02, 0), max(0.05, r - 0.42), 0.05, F4(c.x, c.y, c.z, 0.45 * f))
            if r > 0.6 { let n = min(26, 6 + Int(r * 3)); for k in 0..<n { let a = Float(k) / Float(n) * 6.2832 + time * 0.3, u = F3(cos(a), 0, sin(a)), t = F3(-u.z, 0, u.x) * 0.1; tri(&add, q + u * r + t, q + u * r - t, q + u * r + F3(0, 0.45, 0), F4(c.x, c.y * 0.7, c.z * 0.8, 0.65 * f)) } }
        }
        for t in s.traps where near(t.pos, 14) { let on = t.t > s.data.rules.modes.trapArm; put(lib.mesh("capcana"), .move(w3(t.pos)) * .rotY(Float(t.id)), F4(1, 1, 1, on ? 0.15 + 0.15 * sin(time * 9) : 0), z); if on { arc(&blend, w3(t.pos, 0.05), Float(s.data.rules.modes.trapReach), 0.05, time, 5, F4(1, 0.3, 0.15, 0.7)) } }
        if let a = s.ally {
            let m = lib.model("ucenic"); var p = Pose(); p.time = time; p.walk = time * 1.6; p.speed = Float(min(1, a.vel.length / 2))
            let f: Float = a.alive ? 0 : 1, root = Affine.move(w3(a.pos)) * .rotY(yaw(a.facing)) * .rotX(-1.4 * f)
            for (i, t) in Animator.solve(m, root: root, p).parts.enumerated() { put(m.parts[i].mesh, t, one, F4(Float(a.flash * a.flash) * 0.4, 0, 0.55, 0)); contour(m.parts[i].mesh, t, F3(1, 0.8, 0.4)) }
            disc(&blend, w3(a.pos, 0.03), 0.42, F4(0, 0, 0, 0.45)); guard a.alive else { return }
            lights.append(PointLight(w3(a.pos, 1.1), radius: 4.2, color: F3(1, 0.65, 0.28), intensity: 1.5 + 0.15 * sin(time * 10))); ringFlat(&add, w3(a.pos, 0.05), 0.62, 0.06, F4(1, 0.8, 0.35, a.threatened ? 0.4 + 0.5 * abs(sin(time * 6)) : 0.55))
            let top = w3(a.pos, m.height + 0.3), hh: Float = 0.055, w: Float = 0.5, k = Float(max(0, a.hp / a.maxHP))
            func bar(_ x0: Float, _ x1: Float, _ g: Float, _ c: F4) { quad(&blend, top + right * x0 - up * (hh + g), top + right * x1 - up * (hh + g), top + right * x1 + up * (hh + g), top + right * x0 + up * (hh + g), c) }
            bar(-w - 0.03, w + 0.03, 0.03, F4(0.03, 0.02, 0.05, 0.9)); bar(-w, -w + 2 * w * k, 0, k < 0.35 ? F4(1, 0.5, 0.15, 1) : F4(1, 0.82, 0.35, 1))
        }
    }

    // MARK: Zone pe podea
    private func ground(_ s: GameSim, _ blend: inout [FXVertex], _ add: inout [FXVertex], _ lights: inout [PointLight]) {
        for z in s.zones {
            let c: F3 = switch z.kind { case .fire: F3(1, 0.32, 0.05); case .frost: F3(0.35, 0.8, 1); case .poison: F3(0.45, 0.9, 0.15); case .heal: F3(0.3, 1, 0.45) }
            let f = Float(min(1, min(z.life * 1.5, (z.maxLife - z.life) * 5 + 0.2))), p = w3(z.pos, 0.035), r = Float(z.radius)
            switch z.kind { // fiecare zonă are altă formă, nu doar altă culoare
            case .fire:
                disc(&blend, p, r * 1.08, F4(0.05, 0.02, 0.01, 0.6 * f), hard: 1); disc(&add, p, r, F4(c.x, c.y, c.z, 0.45 * f * (0.85 + 0.15 * sin(time * 9 + Float(z.id)))))
                let n = min(reduceEffects ? 4 : 12, 3 + Int(r * 5)); for k in 0..<n { let a = Float(k) * 2.4 + Float(z.id), q = r * 0.9 * (Float(k) / Float(n)).squareRoot(), h = (0.55 + 0.35 * hash(k, z.id)) * f, b = p + F3(cos(a) * q, 0, sin(a) * q); quadUV(&add, b - Self.right * 0.24, b + Self.right * 0.24, b + F3(0, h, 0) + Self.right * 0.24, b + F3(0, h, 0) - Self.right * 0.24, F4(1, 0.36, 0.05, 0.85 * f), FX.flame, v0: 0, v1: 1, z: Float(k) * 3.7) }
            case .frost: disc(&blend, p, r * 1.05, F4(0.55, 0.85, 1, 0.42 * f), hard: 1); quadUV(&add, p + F3(-r, 0.01, -r), p + F3(r, 0.01, -r), p + F3(r, 0.01, r), p + F3(-r, 0.01, r), F4(c.x, c.y, c.z, 0.7 * f), FX.sigil, v0: -1, v1: 1, z: 1, w: 0.3)
            case .poison: quadUV(&blend, p + F3(-r, 0, -r) * 1.25, p + F3(r, 0, -r) * 1.25, p + F3(r, 0, r) * 1.25, p + F3(-r, 0, r) * 1.25, F4(0.22, 0.42, 0.04, f), FX.fog, v0: -1, v1: 1, z: Float(z.id)); disc(&blend, p, r, F4(0.25, 0.5, 0.05, 0.5 * f), hard: 1); ringFlat(&add, p, r * (0.97 + 0.03 * sin(time * 3)), 0.05, F4(c.x, c.y, c.z, 0.7 * f)); for k in 0..<5 { let ph = Shade.fract(time * 0.7 + hash(k, z.id)), a = Float(k) * 2.4 + Float(z.id), b = p + F3(cos(a), 0, sin(a)) * r * 0.65 + F3(0, 0.05 + 0.3 * ph, 0), s = 0.05 + 0.15 * ph; quadUV(&add, b - Self.right * s - Self.up * s, b + Self.right * s - Self.up * s, b + Self.right * s + Self.up * s, b - Self.right * s + Self.up * s, F4(0.6, 1, 0.25, (1 - ph) * f), FX.dome, v0: -1, v1: 1) }
            case .heal: disc(&add, p, r, F4(c.x, c.y, c.z, 0.3 * f)); quadUV(&add, p + F3(-r, 0.01, -r), p + F3(r, 0.01, -r), p + F3(r, 0.01, r), p + F3(-r, 0.01, r), F4(c.x, c.y, c.z, 0.75 * f), FX.sigil, v0: -1, v1: 1, z: 2, w: time * 0.4)
            }
            if z.radius > 1 { lights.append(PointLight(w3(z.pos, 0.6), radius: r * 1.8, color: c, intensity: 1.1 * f)) }
        }
        for t in s.telegraphs {
            let k = Float(min(1, t.t / t.duration)), mine = t.hitsEnemies
            let base = mine ? F3(0.4, 0.8, 1) : t.peaceful ? F3(1, 0.62, 0.15) : t.wild ? F3(1, 0.44, 0.04) : t.harmless ? F3(1, 0.30, 0.05) : F3(1, 0.16, 0.08) // auriu doar când nu urmează nicio lovitură
            let a: Float = (t.harmless && !mine ? 0.55 : 0.85) * min(1, Float(t.t) * 8), c = F4(base.x, base.y, base.z, a), p = w3(t.pos, 0.05)
            switch t.shape {
            case .circle(let r): let q = Float(r) * 1.0; quadFX(&blend, p + F3(-q, 0, -q), p + F3(q, 0, -q), p + F3(q, 0, q), p + F3(-q, 0, q), c, FX.circle, z: k, w: q)
            case .cone(let r, let an): let q = Float(r), u = w3(Vec2.fromAngle(t.angle)) * q, n = w3(Vec2.fromAngle(t.angle).perpendicular) * q; quadFX(&blend, p - u - n, p + u - n, p + u + n, p - u + n, c, FX.cone, z: k, w: (Float(an) * 50).rounded() * 32 + min(31, q))
            case .rect(let l, let w):
                let u = w3(Vec2.fromAngle(t.angle)) * Float(l), n = w3(Vec2.fromAngle(t.angle).perpendicular) * Float(w / 2), pw = (Float(l) * 10).rounded() * 64 + min(63, Float(w) * 10), v = [FXVertex(p - n, c, 0, -1, kind: FX.rect, z: k, w: pw), FXVertex(p + u - n, c, 1, -1, kind: FX.rect, z: k, w: pw), FXVertex(p + u + n, c, 1, 1, kind: FX.rect, z: k, w: pw), FXVertex(p + n, c, 0, 1, kind: FX.rect, z: k, w: pw)]
                blend += [v[0], v[1], v[2], v[0], v[2], v[3]]
            }
        }
        for b in s.beams {
            let tone = s.enemies.first { $0.id == b.owner }.map { $0.boss.map { Self.bossTone($0.id) } ?? elementColor(.shadow) } ?? F3(0.75, 0.25, 1)
            let u = w3(Vec2.fromAngle(b.angle)), a = w3(b.pos, 0.7) + u * 0.6, e = w3(b.pos, 0.7) + u * Float(b.length), n = w3(Vec2.fromAngle(b.angle).perpendicular) * Float(b.width) * (0.6 + 0.08 * sin(time * 40))
            for (q, c) in [(n, F4(tone.x, tone.y, tone.z, 0.75)), (n * 0.4, F4(mix(tone.x, 1, 0.75), mix(tone.y, 1, 0.75), mix(tone.z, 1, 0.75), 1))] { band(&add, a, e, q, c) }
            for k in 1...3 { lights.append(PointLight(mix(a, e, Float(k) / 3.5), radius: 3.5, color: tone, intensity: 1.5)) }
        }
        if s.hero.whirlT > 0 { for k in 0..<3 { arc(&add, w3(s.hero.pos, 0.3 + 0.35 * Float(k)), 1.5 + 0.45 * Float(k), 0.35, time * (9 - Float(k)) + Float(k) * 2, 2.4, F4(0.65, 0.45, 0.85, 0.45)) } }
        if let v = s.stats.all[.aura], v > 0, s.hero.alive { ringFlat(&add, w3(s.hero.pos, 0.05), 2.2, 0.12, F4(1, 0.4, 0.08, 0.35 + 0.1 * sin(time * 6))); disc(&add, w3(s.hero.pos, 0.04), 2.2, F4(1, 0.3, 0.05, 0.16)) }
        // stări date de relicve și de efectele Mitice, desenate ca inele joase, ca să nu acopere eroul
        do { let h = s.hero, q = w3(h.pos, 0.09)
            if h.reflectT > 0 { for k in 0..<3 { arc(&add, q + F3(0, 0.35 + 0.3 * Float(k), 0), 0.95, 0.12, time * 5 + Float(k) * 2.1, 1.7, F4(0.7, 0.92, 1, 0.8)) } }
            if h.thornsT > 0 { for k in 0..<8 { let a = time * 1.4 + Float(k) * 0.785, u = F3(cos(a), 0, sin(a)); tri(&add, q + u * 0.75 + F3(-u.z, 0, u.x) * 0.1, q + u * 0.75 - F3(-u.z, 0, u.x) * 0.1, q + u * 1.25 + F3(0, 0.25, 0), F4(0.95, 0.4, 0.2, 0.85)) } }
            if h.warpT > 0 { for k in 0..<2 { arc(&add, q, 1.3 + 0.5 * Float(k), 0.08, -time * 0.7 + Float(k), 5, F4(0.55, 0.9, 1, 0.55)) } }
            if h.frenzy > 3 { arc(&add, q, 0.8, 0.1, time * 11, Float(min(15, h.frenzy)) * 0.4, F4(1, 0.35, 0.55, 0.8)) }
            if let v = s.stats.all[.stillness], v > 0, h.still > s.data.rules.combat.stillTime { arc(&add, q, 0.85, 0.09, time * 0.5, 6.2, F4(1, 0.72, 0.3, 0.75)) }
        }
        if s.hero.shield > 0 { let b = w3(s.hero.pos, 0.72), x = Self.right * 0.95, y = Self.up * 1.0; quadUV(&add, b - x - y, b + x - y, b + x + y, b - x + y, F4(0.62, 0.8, 1, 0.8), FX.dome, v0: -1, v1: 1); ringFlat(&add, w3(s.hero.pos, 0.05), 0.85, 0.06, F4(0.62, 0.8, 1, 0.8)) }
    }

    // MARK: Efecte
    private func effects(_ s: GameSim, _ add: inout [FXVertex], _ blend: inout [FXVertex], _ eye: F3) {
        drawSlashes(&add, &blend)
        for g in rings { let k = g.t / g.dur, e = 1 - (1 - k) * (1 - k); ringFlat(&add, g.p, g.r * e, 0.32 * (1 - k) + 0.04, F4(g.c.x, g.c.y, g.c.z, 1 - k)); if g.r > 1.5 { disc(&add, g.p, g.r * e, F4(g.c.x, g.c.y, g.c.z, 0.3 * (1 - k))) } }
        for b in bolts {
            let f = 1 - b.t / b.dur
            for i in 0..<(b.pts.count - 1) {
                let a = b.pts[i], e = b.pts[i + 1], n = b.jag > 0 ? max(3, Int(length(e - a) * 2.2)) : 1
                var prev = a
                for k in 1...n {
                    var q = mix(a, e, Float(k) / Float(n)); if k < n { q += F3(r(-1, 1), r(-1, 1), r(-1, 1)) * b.jag }
                    let side = normalize(cross(q - prev, eye - q))
                    band(&add, prev, q, side * b.width * 2.6, F4(b.c.x, b.c.y, b.c.z, 0.55 * f)); band(&add, prev, q, side * b.width * 0.8, F4(1, 1, 1, f)); prev = q
                }
            }
        }
    }
    private func numbers(_ o: inout [FXVertex], _ right: F3, _ up: F3, _ dir: F3) {
        for p in popups {
            let life: Float = p.crit ? 1.1 : 0.85, k = p.t / life, pop = 1 + (p.crit ? 1.1 : 0.6) * max(0, 1 - p.t * 8), px: Float = 0.050 * p.size * pop, a = 1 - smooth(0.62, 1, k), slot = Self.slots[p.slot]
            let c = PixelFont.pixels(p.text), wob: Float = p.crit ? 0.04 * sin(p.t * 38) * max(0, 1 - p.t * 3) : 0
            let rise: Float = slot.y + 0.75 * (1 - (1 - k) * (1 - k)), aside: Float = slot.x + wob - c.width * px / 2, base: F3 = p.p + dir * 4 + up * rise + right * aside
            if p.crit { // criticul stă pe o stea runică și are două culori
                let m = base + right * (c.width * px / 2) + up * (px * 2.5) - dir * 0.05, s = px * 7.5; quadUV(&o, m - right * s - up * s, m + right * s - up * s, m + right * s + up * s, m - right * s + up * s, F4(1, 0.36, 0.08, 0.95 * a), FX.sigil, v0: -1, v1: 1, z: 1, w: p.t * 2.5)
                disc(&o, m, s * 0.75, F4(0.28, 0.03, 0.02, 0.85 * a), hard: 1, billboard: (right, up))
            }
            for (pad, dark, off) in [(px * 0.6, true, Float(-0.02)), (0, false, 0)] { for (x, y) in c.cells {
                let q = base + right * (x * px) + up * (y * px) + dir * off, t = y / 4, v = dark ? F3(0.05, 0.02, 0.05) : p.crit ? mix(F3(1, 0.42, 0.06), F3(1, 0.93, 0.5), t) : p.c * (0.82 + 0.18 * t)
                quad(&o, q - (right + up) * pad, q + right * (px + pad) - up * pad, q + (right + up) * (px + pad), q + up * (px + pad) - right * pad, F4(v.x, v.y, v.z, dark ? a * 0.92 : a))
            } }
        }
    }

    // MARK: Primitive
    func tri(_ o: inout [FXVertex], _ a: F3, _ b: F3, _ c: F3, _ k: F4) { o += [FXVertex(a, k), FXVertex(b, k), FXVertex(c, k)] }
    private func quad(_ o: inout [FXVertex], _ a: F3, _ b: F3, _ c: F3, _ d: F3, _ k: F4) { o += [FXVertex(a, k), FXVertex(b, k), FXVertex(c, k), FXVertex(a, k), FXVertex(c, k), FXVertex(d, k)] }
    func band(_ o: inout [FXVertex], _ a: F3, _ b: F3, _ n: F3, _ k: F4) { let v = [FXVertex(a - n, k, 0, -1, kind: 2), FXVertex(b - n, k, 1, -1, kind: 2), FXVertex(b + n, k, 1, 1, kind: 2), FXVertex(a + n, k, 0, 1, kind: 2)]; o += [v[0], v[1], v[2], v[0], v[2], v[3]] }
    func disc(_ o: inout [FXVertex], _ p: F3, _ r: Float, _ k: F4, hard: Float = 0, billboard: (F3, F3)? = nil) { let x = (billboard?.0 ?? F3(1, 0, 0)) * r, z = (billboard?.1 ?? F3(0, 0, 1)) * r; let v = [FXVertex(p - x - z, k, -1, -1, kind: 1, z: hard), FXVertex(p + x - z, k, 1, -1, kind: 1, z: hard), FXVertex(p + x + z, k, 1, 1, kind: 1, z: hard), FXVertex(p - x + z, k, -1, 1, kind: 1, z: hard)]; o += [v[0], v[1], v[2], v[0], v[2], v[3]] }
    func ringFlat(_ o: inout [FXVertex], _ p: F3, _ r: Float, _ w: Float, _ k: F4) { arc(&o, p, r, w, 0, 6.2832, k) }
    private func arc(_ o: inout [FXVertex], _ p: F3, _ r: Float, _ w: Float, _ a0: Float, _ sweep: Float, _ k: F4) {
        let n = max(6, Int(abs(sweep) / 6.2832 * 32))
        for i in 0..<n {
            let a = a0 + sweep * Float(i) / Float(n), b = a0 + sweep * Float(i + 1) / Float(n), u = F3(cos(a), 0, sin(a)), v = F3(cos(b), 0, sin(b)), ri = max(0, r - w)
            let q = [FXVertex(p + u * ri, k, 0, -1, kind: 2), FXVertex(p + v * ri, k, 0, -1, kind: 2), FXVertex(p + v * (r + w), k, 0, 1, kind: 2), FXVertex(p + u * (r + w), k, 0, 1, kind: 2)]
            o += [q[0], q[1], q[2], q[0], q[2], q[3]]
        }
    }
    private func ray(_ o: inout [FXVertex], _ p: Vec2, _ c: F3, _ h: Float) {
        let b = w3(p, 0.05), k: Float = 0.8 + 0.2 * sin(time * 4), u = F3(0, h, 0)
        for (w, a, q) in [(Float(0.5), Float(0.75), c), (0.2, 0.95, mix(c, F3(1, 1, 1), 0.5))] { quadUV(&o, b - Self.right * w * 0.6, b + Self.right * w * 0.6, b + u + Self.right * w, b + u - Self.right * w, F4(q.x, q.y, q.z, a * k), FX.shaft, v0: 0, v1: 1, z: Float(p.x)) }
    }
    /// Semnul rarității pe podea: stea la rare, coroană la unice și relicve.
    private func lootSign(_ o: inout [FXVertex], _ p: Vec2, _ c: F3, _ design: Float) { let r: Float = design > 1.5 ? 0.95 : 0.75, b = w3(p, 0.05); quadUV(&o, b + F3(-r, 0, -r), b + F3(r, 0, -r), b + F3(r, 0, r), b + F3(-r, 0, r), F4(c.x, c.y, c.z, 0.9), FX.sigil, v0: -1, v1: 1, z: design, w: time * 0.7) }
    private func streak(_ o: inout [FXVertex], _ p: Projectile, _ c: F3, _ w: Float) { let u = p.vel.normalized, a = w3(p.pos, 0.7), b = w3(p.pos - u * 0.9, 0.7), n = w3(u.perpendicular) * w * 1.4 + F3(0, w * 0.6, 0); let c0 = F4(c.x, c.y, c.z, 0.7), c1 = F4(c.x, c.y, c.z, 0); let v = [FXVertex(b - n, c1, 0, -1, kind: 2), FXVertex(a - n, c0, 1, -1, kind: 2), FXVertex(a + n, c0, 1, 1, kind: 2), FXVertex(b + n, c1, 0, 1, kind: 2)]; o += [v[0], v[1], v[2], v[0], v[2], v[3]] }
}
extension F3 { func lerp3(_ b: F3, _ t: Float) -> F3 { mix(self, b, t) } }
