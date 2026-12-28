import Foundation
import VatraCore

func w3(_ p: Vec2, _ y: Float = 0) -> F3 { F3(Float(p.x), y, Float(p.y)) }
public func elementColor(_ e: Element) -> F3 {
    switch e {
    case .physical: F3(1, 0.92, 0.75); case .fire: F3(1, 0.42, 0.1); case .poison: F3(0.55, 1, 0.25); case .frost: F3(0.35, 0.85, 1)
    case .lightning: F3(0.6, 0.75, 1); case .light: F3(1, 0.85, 0.45); case .shadow: F3(0.8, 0.35, 1)
    }
}
public func rarityColor(_ r: Rarity) -> F3 { switch r { case .comun: F3(0.75, 0.82, 0.9); case .rar: F3(0.25, 0.6, 1); case .unic: F3(1, 0.55, 0.1) } }

/// Transformă starea simulării și evenimentele ei în cadre de desenat. Independent de platformă.
public final class SceneComposer {
    public struct Particle { var p: F3, v: F3, c: F3, e: Float, size: Float, life: Float, max: Float, gravity: Float, spin: Float, drag: Float }
    struct Slash { var pos: Vec2, angle: Float, range: Float, arc: Float, t: Float, dur: Float, combo: Int, style: String, c: F3 }
    struct Ring { var p: F3, r: Float, t: Float, dur: Float, c: F3 }
    struct Bolt { var pts: [F3], t: Float, dur: Float, c: F3, width: Float, jag: Float }
    struct Popup { var p: F3, text: String, c: F3, t: Float, size: Float, vx: Float }
    struct Flash { var p: F3, c: F3, r: Float, t: Float, dur: Float, power: Float }
    struct Anim { var walk: Float = 0, strike: Float = 0, prev = Vec2.zero, last = EnemyState.asleep, seen = true, windMax: Float = 1 }
    struct Corpse { var model: String, p: Vec2, a: Float, scale: Float, t: Float, dir: Vec2 }

    public let lib = ModelLibrary.shared
    public private(set) var theme: Theme, chunks: [WorldChunk] = [], worldVersion = -1
    public var quality = Quality.high, reduceEffects = false, showNumbers = true, shakeScale: Float = 1
    public private(set) var hitStop = 0.0
    public private(set) var time: Float = 0
    var particles: [Particle] = [], slashes: [Slash] = [], rings: [Ring] = [], bolts: [Bolt] = [], popups: [Popup] = [], flashes: [Flash] = [], corpses: [Corpse] = []
    var anims: [Int: Anim] = [:], heroWalk: Float = 0, heroPrev = Vec2.zero, bowT: Float = 0, ghosts: [Int: [Instance]] = [:], swingInfo = (combo: 0, style: "sword"), focus = F3.zero, shake: Float = 0, zoom: Float = 1, emitters: [(pos: F3, color: F3)] = [], buckets: [[Instance]] = [], hurt: Float = 0, squash: Float = 0, landed = false, guide: Vec2?, guideT: Float = 0, guideA: Float = 0, guideAngle: Float = 0
    var rng = SeededRNG(seed: 42)
    public var cameraDistance: Float = 15.5, cameraOffset = F3.zero

    public init(_ s: GameSim) { theme = Theme.of(s.dungeon.zone); rebuild(s); focus = w3(s.hero.pos); heroPrev = s.hero.pos; buckets = Array(repeating: [], count: lib.meshes.count) }
    private var builtTiles: [Tile] = []
    /// Prima dată construiește tot; apoi doar bucățile din jurul tile-urilor schimbate (porți, ziduri sparte).
    func rebuild(_ s: GameSim) {
        let d = s.dungeon, m = WorldMesher(d)
        emitters = m.emitters; worldVersion = d.version
        if builtTiles.count == d.tiles.count {
            var dirty: Set<IPoint> = []
            for i in d.tiles.indices where d.tiles[i] != builtTiles[i] { let x = i % d.width, y = i / d.width; for a in [-2, 2] { for b in [-2, 2] { dirty.insert(IPoint(max(0, x + a) / WorldMesher.chunk, max(0, y + b) / WorldMesher.chunk)) } } }
            for k in chunks.indices where dirty.contains(IPoint(chunks[k].x, chunks[k].y)) { if var c = m.chunk(chunks[k].x, chunks[k].y) { c.revision = chunks[k].revision + 1; chunks[k] = c } }
        } else { chunks = m.build() }
        builtTiles = d.tiles
    }
    private func r(_ a: Float, _ b: Float) -> Float { Float(rng.range(Double(a), Double(b))) }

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
    private func addShake(_ v: Float) { shake = min(1, max(shake, reduceEffects ? v * 0.3 : v)) }
    private func stop(_ t: Double) { if !reduceEffects { hitStop = max(hitStop, t) } }
    /// Aplicația întreabă la fiecare cadru dacă simularea trebuie înghețată (hit-stop).
    public func consumeHitStop(_ dt: Double) -> Bool { if hitStop > 0 { hitStop -= dt; return true }; return false }

    // MARK: Evenimente
    public func consume(_ events: [SimEvent], _ s: GameSim) {
        for ev in events {
            switch ev {
            case .swing(let combo, let style, let angle, let range, let arc, let dur):
                swingInfo = (combo, style)
                let fx = s.stats.meleeFX
                let c: F3 = fx[.burn] != nil ? F3(1, 0.5, 0.15) : fx[.frost] != nil ? F3(0.5, 0.9, 1) : fx[.chain] != nil ? F3(0.65, 0.75, 1) : fx[.poison] != nil ? F3(0.6, 1, 0.35) : fx[.lifesteal] != nil ? F3(1, 0.45, 0.5) : F3(1, 0.95, 0.82)
                slashes.append(Slash(pos: s.hero.pos, angle: Float(angle), range: Float(range), arc: Float(arc), t: 0, dur: Float(dur), combo: combo, style: style, c: c))
            case .shoot(let p, let a, let hostile): bowT = hostile ? bowT : 0.35; burst(w3(p + Vec2.fromAngle(a) * 0.5, 0.7), F3(1, 0.9, 0.6), hostile ? 3 : 5, speed: 1.5, size: 0.05, life: 0.25, up: 0.6)
            case .hit(_, let p, let amt, let crit, let el, let heavy):
                let c = elementColor(el), big = heavy || crit
                burst(w3(p, 0.7), c, big ? 16 : 7, speed: big ? 4.5 : 3, size: big ? 0.11 : 0.08, e: el == .physical ? 0.25 : 0.9)
                if big { stop(crit ? 0.055 : 0.04); addShake(crit ? 0.35 : 0.25); flashes.append(Flash(p: w3(p, 0.9), c: c, r: 3, t: 0, dur: 0.14, power: 2.2)) } else if el == .physical { stop(0.018) }
                number(amt, w3(p, 1.35), crit ? F3(1, 0.75, 0.1) : el == .physical ? F3(1, 1, 1) : mix(c, F3(1, 1, 1), 0.25), size: crit ? 1.5 : heavy ? 1.2 : el == .physical ? 1 : 0.8, crit: crit)
            case .blocked(let p): burst(w3(p, 0.8), F3(0.7, 0.9, 1), 8, speed: 3, size: 0.06); rings.append(Ring(p: w3(p, 0.7), r: 0.7, t: 0, dur: 0.2, c: F3(0.6, 0.85, 1)))
            case .heroHit(let p, let a): burst(w3(p, 0.8), F3(1, 0.2, 0.12), 14, speed: 3.5, size: 0.09); addShake(0.5); stop(0.05); hurt = 1; number(a, w3(p, 1.5), F3(1, 0.25, 0.2), size: 1.1, crit: false)
            case .heal(let p, let a, let hero): for _ in 0..<6 { mote(w3(p, 0.4) + F3(r(-0.4, 0.4), 0, r(-0.4, 0.4)), F3(0.35, 1, 0.45), size: 0.08, life: 0.9, up: 1.4) }; if hero && a >= 1 { number(a, w3(p, 1.5), F3(0.4, 1, 0.5), size: 0.85, crit: false, plus: true) }
            case .dodge(let p): burst(w3(p, 0.6), F3(0.8, 0.9, 1), 8, speed: 2, size: 0.06, life: 0.35)
            case .enemyDied(let p, let def, let scale, let elite, let boss, let ang):
                let c = Self.deathColor(def)
                corpses.append(Corpse(model: def, p: p, a: Float(ang), scale: Float(scale), t: 0, dir: Vec2.fromAngle(ang)))
                burst(w3(p, boss ? 1.4 : 0.6), c, boss ? 160 : elite ? 46 : 26, speed: boss ? 7 : 3.8, size: boss ? 0.2 : 0.12, life: boss ? 1.6 : 0.9, up: boss ? 7 : 4, e: 0.15, spread: boss ? 1 : 0.35)
                for _ in 0..<(boss ? 30 : 5) { mote(w3(p, 0.6) + F3(r(-0.4, 0.4), 0, r(-0.4, 0.4)), F3(0.4, 0.95, 1), size: 0.07, life: 1, up: 1.6) }
                if boss { addShake(1); stop(0.18); flashes.append(Flash(p: w3(p, 2), c: F3(1, 0.7, 0.35), r: 14, t: 0, dur: 1, power: 6)); rings.append(Ring(p: w3(p, 0.1), r: 9, t: 0, dur: 0.9, c: F3(1, 0.7, 0.3))) } else if elite { addShake(0.35); stop(0.06) }
            case .explosion(let p, let rad, let el):
                let c = elementColor(el), q = Float(rad)
                burst(w3(p, 0.3), c, Int(10 + q * 9), speed: 2.2 * q, size: 0.13, life: 0.6, up: 4.5, e: 0.95, spread: q * 0.3)
                burst(w3(p, 0.2), theme.floor * 0.7, Int(q * 6), speed: 2 * q, size: 0.12, life: 0.8, up: 4, e: 0, spread: q * 0.4)
                rings.append(Ring(p: w3(p, 0.08), r: q, t: 0, dur: 0.32, c: c)); flashes.append(Flash(p: w3(p, 0.8), c: c, r: q * 2.6, t: 0, dur: 0.3, power: 3.5))
                addShake(min(0.6, 0.16 * q))
            case .lightning(let pts): bolts.append(Bolt(pts: pts.map { w3($0, 0.8) }, t: 0, dur: 0.24, c: F3(0.62, 0.78, 1), width: 0.09, jag: 0.28)); for p in pts.dropFirst() { flashes.append(Flash(p: w3(p, 1), c: F3(0.6, 0.75, 1), r: 4, t: 0, dur: 0.2, power: 3)) }
            case .beam(let a, let b, let el): let c = elementColor(el); bolts.append(Bolt(pts: [w3(a, 0.65), w3(b, 0.65)], t: 0, dur: 0.3, c: c, width: el == .physical ? 0.16 : 0.32, jag: 0)); addShake(0.22); let n = 10; for k in 0...n { burst(w3(a.lerp(b, Double(k) / Double(n)), 0.4), c, 2, speed: 1.6, size: 0.08, life: 0.45, e: 0.9) }
            case .shockwave(let p, let rad, let el): rings.append(Ring(p: w3(p, 0.1), r: Float(rad), t: 0, dur: 0.35, c: elementColor(el))); burst(w3(p, 0.15), theme.floor, 10, speed: Float(rad) * 1.6, size: 0.09, life: 0.5, up: 2.2, e: 0)
            case .roll(let p): burst(w3(p, 0.1), theme.floor * 1.1, 9, speed: 1.6, size: 0.1, life: 0.45, up: 1.2, e: 0, gravity: 3)
            case .potion: for _ in 0..<14 { mote(w3(s.hero.pos, 0.2) + F3(r(-0.4, 0.4), 0, r(-0.4, 0.4)), F3(1, 0.35, 0.45), size: 0.08, life: 1, up: 1.7) }
            case .noArrows, .notReady, .warn, .telegraph, .interact, .tutorial, .heroDied, .missionComplete, .missionFailed: break
            case .relic(let id, let p, let rad): relic(id, p, Float(rad))
            case .pickup(let k, let p): let c: F3 = switch k { case .coin: F3(1, 0.8, 0.25); case .item(let i): rarityColor(i.rarity); case .heart: F3(1, 0.3, 0.4); case .relic: F3(0.4, 1, 0.9); default: F3(0.8, 0.9, 1) }; burst(w3(p, 0.6), c, 6, speed: 1.4, size: 0.06, life: 0.4, up: 1.8, e: 1, gravity: 2)
            case .chestOpened(let p, let rar): let c = rar.map(rarityColor) ?? F3(1, 0.8, 0.3); for _ in 0..<26 { mote(w3(p, 0.5), c, size: 0.09, life: 1.2, up: 2.6) }; burst(w3(p, 0.7), c, 18, speed: 2, size: 0.08, up: 5, e: 1); flashes.append(Flash(p: w3(p, 1), c: c, r: 5, t: 0, dur: 0.7, power: 3))
            case .crateBroken(let p): burst(w3(p, 0.4), hex(0xB9854C), 18, speed: 3, size: 0.13, life: 0.8, up: 3.4, e: 0, spread: 0.3)
            case .wallBroken(let p): burst(w3(p, 0.7), theme.wall, 40, speed: 3.6, size: 0.2, life: 1.1, up: 4.5, e: 0, spread: 0.5); addShake(0.5)
            case .hearthLit(let p, _): burst(w3(p, 0.6), F3(1, 0.55, 0.15), 60, speed: 3.4, size: 0.12, life: 1.2, up: 6, e: 1); rings.append(Ring(p: w3(p, 0.1), r: 7, t: 0, dur: 0.8, c: F3(1, 0.6, 0.2))); flashes.append(Flash(p: w3(p, 1.5), c: F3(1, 0.6, 0.25), r: 12, t: 0, dur: 0.9, power: 4)); addShake(0.3)
            case .gateOpened(let p), .gateClosed(let p): burst(w3(p, 0.8), F3(1, 0.6, 0.25), 30, speed: 2.5, size: 0.11, life: 0.9, up: 3.5, e: 1, spread: 0.7); addShake(0.35)
            case .bossIntro: addShake(0.7)
            case .bossPhase(_, let p): addShake(0.9); stop(0.12); rings.append(Ring(p: w3(p, 0.1), r: 6, t: 0, dur: 0.6, c: F3(1, 0.35, 0.2))); burst(w3(p, 1.5), F3(1, 0.4, 0.2), 60, speed: 6, size: 0.15, life: 1, up: 5, e: 0.9); flashes.append(Flash(p: w3(p, 2), c: F3(1, 0.4, 0.2), r: 10, t: 0, dur: 0.6, power: 4))
            case .bossDefeated: break
            case .summon(let p), .burrow(let p): burst(w3(p, 0.15), theme.floorAlt, 14, speed: 2, size: 0.11, life: 0.6, up: 3, e: 0)
            case .blink(let p): burst(w3(p, 0.8), F3(0.75, 0.3, 1), 22, speed: 2.4, size: 0.1, life: 0.6, up: 2, e: 1, gravity: 0, spread: 0.3)
            case .respawn(let p): rings.append(Ring(p: w3(p, 0.1), r: 3, t: 0, dur: 0.6, c: F3(1, 0.7, 0.3))); burst(w3(p, 0.5), F3(1, 0.7, 0.3), 30, up: 5, e: 1); focus = w3(p)
            case .wave: rings.append(Ring(p: w3(s.hero.pos, 0.1), r: 5, t: 0, dur: 0.6, c: theme.accent))
            }
        }
    }
    private func relic(_ id: String, _ p: Vec2, _ rad: Float) {
        let c: F3 = switch id { case "corn": F3(0.75, 1, 0.9); case "toiag": F3(0.6, 0.75, 1); case "cizme": F3(1, 0.85, 0.3); case "inima": F3(0.8, 0.75, 0.7); case "samanta": F3(1, 0.45, 0.12); case "clopot": F3(0.45, 0.9, 1); case "ceasca": F3(0.4, 1, 0.5); case "felinar": F3(1, 0.85, 0.4); case "tolba": F3(0.7, 1, 0.45); default: F3(0.8, 0.4, 1) }
        rings.append(Ring(p: w3(p, 0.12), r: max(1.4, rad), t: 0, dur: 0.45, c: c)); burst(w3(p, 0.6), c, 22, speed: max(2.5, rad * 1.2), size: 0.09, life: 0.6, up: 2.5, e: 1, gravity: 4); flashes.append(Flash(p: w3(p, 1), c: c, r: 6, t: 0, dur: 0.35, power: 3))
        if id == "clopot" { for k in 0..<18 { let a = Float(k) / 18 * 6.283; burst(w3(p, 0.1) + F3(cos(a) * rad * 0.8, 0, sin(a) * rad * 0.8), c, 2, speed: 0.4, size: 0.2, life: 0.9, up: 2.4, e: 0.8, gravity: 6) } }
        addShake(0.2)
    }
    static func deathColor(_ id: String) -> F3 {
        let h: UInt32 = switch id { case "muced": 0x86B055; case "sporar": 0xB45CC4; case "pandar", "ciotar": 0x7A5636; case "licurig": 0xFFD23C; case "mazga", "matca": 0x3FB4D4; case "clontar": 0xE0703F; case "scufar": 0xC98A3C; case "meduz": 0xA08AF8; case "cartita": 0x9A7480; case "cioplitor", "vraci", "ocnasul": 0xF0D2CC; case "taciunar", "mesterul": 0xFF6A1E; case "clopotar": 0xD9A03C; case "umbrar", "stingatorul": 0x6A3FC0; case "prisma": 0xC070FF; case "garbovul": 0x6FA64A; default: 0xD9B25A }
        return hex(h)
    }
    private func number(_ v: Double, _ p: F3, _ c: F3, size: Float, crit: Bool, plus: Bool = false) {
        guard showNumbers, popups.count < 28 else { return }
        let n = Int(v.rounded()), t = n >= 10000 ? "\(n / 1000)k" : "\(n)"
        popups.append(Popup(p: p + F3(r(-0.25, 0.25), r(0, 0.2), r(-0.25, 0.25)), text: (plus ? "+" : "") + t + (crit ? "!" : ""), c: c, t: 0, size: size, vx: r(-0.5, 0.5)))
    }

    // MARK: Avans în timp
    public func update(_ dt64: Double, _ s: GameSim) {
        let dt = Float(dt64)
        time += dt
        if s.dungeon.version != worldVersion { rebuild(s) }
        for i in particles.indices.reversed() {
            var q = particles[i]
            q.life -= dt; if q.life <= 0 { particles.swapAt(i, particles.count - 1); particles.removeLast(); continue }
            q.v.y -= q.gravity * dt; q.v *= max(0, 1 - q.drag * dt); q.p += q.v * dt
            if q.p.y < 0.04 && q.gravity > 0 { q.p.y = 0.04; q.v = F3(q.v.x * 0.6, abs(q.v.y) * 0.35, q.v.z * 0.6) }
            particles[i] = q
        }
        func tick<T>(_ a: inout [T], _ f: (inout T) -> Bool) { for i in a.indices.reversed() where !f(&a[i]) { a.remove(at: i) } }
        tick(&slashes) { $0.t += dt; $0.pos = s.hero.pos; return $0.t < $0.dur * 0.95 }
        tick(&rings) { $0.t += dt; return $0.t < $0.dur }; tick(&bolts) { $0.t += dt; return $0.t < $0.dur }; tick(&flashes) { $0.t += dt; return $0.t < $0.dur }
        tick(&popups) { $0.t += dt; return $0.t < 0.85 }; tick(&corpses) { $0.t += dt; return $0.t < 0.35 }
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
    }
    private func ambient(_ dt: Double, _ s: GameSim) {
        let k = reduceEffects ? 0.3 : 1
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
        for i in buckets.indices { buckets[i].removeAll(keepingCapacity: true) }
        ghosts.removeAll(keepingCapacity: true)
        var lights: [PointLight] = [], blend: [FXVertex] = [], add: [FXVertex] = []
        // Cameră
        let dir = normalize(F3(1, 1.28, 1))
        let sh = shake * shake * 0.35 * shakeScale
        let jitter = F3(sin(time * 71) * sh, sin(time * 83 + 1) * sh, sin(time * 97 + 2) * sh)
        let target = focus + cameraOffset + F3(0, 0.55, 0) + jitter, dist = cameraDistance * zoom
        let eye = target + dir * dist
        let view = Mat4.look(from: eye, to: target)
        let vp = Mat4.perspective(fovY: 0.5, aspect: aspect, near: 2, far: 70) * view
        let sunDir = normalize(F3(0.30, 1, 0.62)), shSize: Float = 30
        // aliniere la texeli, ca umbrele să nu tremure
        let texel = shSize / Float(quality.shadowSize), sc = F3((focus.x / texel).rounded() * texel, 0, (focus.z / texel).rounded() * texel)
        let sm = Mat4.ortho(shSize, shSize, near: 1, far: 60) * Mat4.look(from: sc + sunDir * 30, to: sc)
        let right = normalize(cross(-dir, F3(0, 1, 0))), up = cross(right, -dir)

        func near(_ p: Vec2, _ d: Double = 15) -> Bool { abs(p.x - Double(focus.x)) < d && abs(p.y - Double(focus.z)) < d }
        func put(_ mesh: Int, _ m: Affine, _ tint: F4 = F4(1, 1, 1, 0), _ fx: F4 = .zero) { buckets[mesh].append(Instance(m, tint: tint, fx: fx)) }
        func shadowBlob(_ p: Vec2, _ r: Float, _ a: Float = 0.42) { disc(&blend, w3(p, 0.025), r, F4(0, 0, 0, a)) }

        hero(s, put, &blend, &lights)
        if s.hero.alive { shadowBlob(s.hero.pos, 0.48) }
        for e in s.enemies where near(e.pos) { enemy(e, put, &blend, &add, &lights, right, up); if e.state != .burrowed { shadowBlob(e.pos, Float(e.radius) * 1.35) } }
        for c in corpses where near(c.p) {
            let m = lib.model(c.model), k = c.t / 0.35
            let root = Affine.move(w3(c.p + c.dir * Double(k * 0.8), k * 0.5)) * .rotY(c.a) * .rotX(-k * 1.4) * .scale(c.scale * (1 - k * 0.7))
            for (i, t) in Animator.solve(m, root: root, Pose()).parts.enumerated() { put(m.parts[i].mesh, t, F4(1, 1, 1, 0.2), F4(1 - k * 0.6, k, 0, 0)) }
        }
        props(s, put, near, &blend, &add, &lights)
        for p in s.pickups where near(p.pos) { pickup(p, put, &add, &lights); shadowBlob(p.pos, 0.2, 0.3) }
        for p in s.projectiles where near(p.pos) {
            let a = yaw(p.vel.angle), c = elementColor(p.element)
            if !p.hostile && !p.wisp && p.element != .fire { put(lib.mesh("sageata"), .move(w3(p.pos, 0.7)) * .rotY(a) * .scale(1.35), F4(1, 1, 1, 0.3)); streak(&add, p, c * 0.6, 0.05) }
            else { let q = p.element == .physical ? F3(1, 0.75, 0.4) : c; put(lib.mesh("sfera"), .move(w3(p.pos, 0.7)) * .rotY(time * 6) * .scale(Float(p.radius) * 4.2), F4(q.x, q.y, q.z, 1)); streak(&add, p, q, Float(p.radius)); lights.append(PointLight(w3(p.pos, 0.8), radius: 3, color: q, intensity: 1.3)) }
        }
        for w in s.wisps { let p = w3(w.pos, 1.15 + 0.1 * sin(time * 4)); put(lib.mesh("licar"), .move(p) * .rotY(time * 2)); lights.append(PointLight(p, radius: 4, color: F3(1, 0.8, 0.4), intensity: 1.5)); disc(&add, p, 0.5, F4(1, 0.75, 0.3, 0.35), billboard: (right, up)) }
        for p in particles {
            let f = min(1, p.life / (p.max * 0.5)), sz = p.size * f
            put(0, .move(p.p) * .rotY(p.spin * p.life) * .rotX(p.spin * p.life * 0.7) * .scale(sz), F4(p.c.x, p.c.y, p.c.z, p.e))
        }
        ground(s, &blend, &add, &lights)
        effects(s, &add, &blend, eye)
        numbers(&blend, right, up, dir)
        for f in flashes { let k = 1 - f.t / f.dur; lights.append(PointLight(f.p, radius: f.r, color: f.c, intensity: f.power * k * k)) }

        lights.sort { l, q in weight(l) > weight(q) }
        if lights.count > quality.lights { lights.removeLast(lights.count - quality.lights) }
        var u = Uniforms(viewProj: vp, shadow: sm, eye: F4(eye.x, eye.y, eye.z, time), sun: F4(sunDir.x, sunDir.y, sunDir.z, theme.sunPower), sunColor: F4(theme.sun.x, theme.sun.y, theme.sun.z, Float(lights.count)), sky: F4(theme.sky.x, theme.sky.y, theme.sky.z, 0), ground: F4(theme.ground.x, theme.ground.y, theme.ground.z, 0), fog: F4(theme.fog.x, theme.fog.y, theme.fog.z, theme.fogDensity), focus: F4(focus.x, focus.y, focus.z, hurt), params: F4(quality.shadows ? 1 : 0, 0.82, quality.bloom ? 1 : 0, s.hero.alive ? 1.02 : max(0.15, 1 - Float(s.hero.deadT))))
        u.sky.w = Float(quality.shadowSize)
        var out = RenderFrame(uniforms: u)
        out.lights = lights
        let cap = FXBudget.vertices / 2 / 3 * 3 - 3 // fiecare listă are jumătate din buffer
        out.blended = blend.count > cap ? Array(blend.prefix(cap)) : blend; out.additive = add.count > cap ? Array(add.prefix(cap)) : add
        for (i, c) in chunks.enumerated() {
            let cx = Float(c.x * WorldMesher.chunk) + 6, cz = Float(c.y * WorldMesher.chunk) + 6
            if abs(cx - focus.x) < 21 * max(1, zoom) && abs(cz - focus.z) < 21 * max(1, zoom) { out.chunks.append(i) }
        }
        out.silhouettes = ghosts.sorted { $0.key < $1.key }.map { Batch(mesh: $0.key, instances: $0.value, castsShadow: false) }
        var budget = quality.maxInstances
        for (i, b) in buckets.enumerated().reversed() where !b.isEmpty { // particulele (mesh 0) sunt ultimele la buget
            let n = min(b.count, budget); budget -= n
            if n > 0 { out.batches.append(Batch(mesh: i, instances: n == b.count ? b : Array(b.prefix(n)), castsShadow: i != 0)) }
        }
        return out
    }
    private func weight(_ l: PointLight) -> Float { let d = F3(l.p.x, l.p.y, l.p.z) - focus; return l.c.w * l.p.w / (2 + length(d)) }

    private func hero(_ s: GameSim, _ put: (Int, Affine, F4, F4) -> Void, _ blend: inout [FXVertex], _ lights: inout [PointLight]) {
        let h = s.hero, m = lib.model("hero_" + s.loadout.armor.definition().style)
        var p = Pose(); p.time = time; p.walk = heroWalk; p.speed = Float(min(1, h.vel.length / 4))
        if h.swinging { p.attack = Float(h.swingT / max(0.01, h.swingDuration)); p.combo = h.combo; p.style = swingInfo.style }
        if h.rolling { p.roll = Float(h.rollT / 0.34) }
        p.draw = bowT > 0 ? 1 : 0; p.squash = squash * 0.5
        var root = Affine.move(w3(h.pos)) * .rotY(yaw(h.facing)) * .scale(1.02)
        if !h.alive { let k = min(1, Float(h.deadT) * 2.2); root = root * .rotX(-k * 1.5) * .move(0, k * 0.1, 0) }
        let pose = Animator.solve(m, root: root, p)
        let blink: Float = h.invulnerable > 0 && !h.rolling && h.lastHurt < 0.5 && Int(time * 24) % 2 == 0 ? 0.55 : 0
        var tint = F4(1, 1, 1, 0), fx = F4(max(blink, Float(h.hurtFlash) * 0.6), 0, 0.55, 0)
        if h.shield > 0 { tint = F4(0.95, 0.95, 1.1, 0.12); fx.z = 1.2 }
        for (i, t) in pose.parts.enumerated() { put(m.parts[i].mesh, t, tint, fx); ghosts[m.parts[i].mesh, default: []].append(Instance(t, tint: F4(1, 0.62, 0.25, 0.6))) }
        let style = s.loadout.melee.definition().style, glow: Float = s.loadout.melee.rarity == .unic ? 0.25 : 0
        if bowT > 0 { put(lib.mesh("w_" + s.loadout.ranged.definition().style), pose.offhand * .rotX(1.55), F4(1, 1, 1, glow), .zero) }
        else {
            let a: Float = h.swinging ? 2.75 : 1.15
            put(lib.mesh("w_" + style), pose.hand * .rotX(a), F4(1, 1, 1, glow), fx)
            if style == "daggers" { put(lib.mesh("w_daggers"), pose.offhand * .rotX(a), F4(1, 1, 1, glow), fx) }
        }
        // jarul din piept luminează în jurul eroului
        let flick = 1 + 0.08 * sin(time * 11) + 0.05 * sin(time * 17)
        lights.append(PointLight(w3(h.pos, 1.15), radius: 5.5, color: F3(1, 0.62, 0.3), intensity: 1.05 * flick))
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
        var tint = F4(1, 1, 1, 0), fx = F4(Float(e.flash) * (e.boss != nil ? 0.28 : 0.45), 0, 0.25, 0)
        if e.state == .spawning && e.boss == nil { let k = 1 - Float(e.t) / 0.55; sc *= max(0.05, k); tint.w = 0.4 * (1 - k) }
        if e.def.behavior == .bomber && e.state == .windup { let q = 0.5 + 0.5 * sin(time * 38); sc *= 1 + 0.22 * p.windup; fx.x = max(fx.x, q * 0.7) }
        if e.freezeT > 0 { tint = F4(0.5, 0.85, 1.3, 0.25); p.time = 0 } else if e.frostT > 0 { tint = F4(0.7, 0.9, 1.15, 0.05) }
        if let el = e.elite { let c = Self.eliteColor(el.id); tint = F4(mix(1, c.x, 0.35), mix(1, c.y, 0.35), mix(1, c.z, 0.35), tint.w + 0.06); fx.z = 1.4; ringFlat(&add, w3(e.pos, 0.05), Float(e.radius) * 1.7, 0.09, F4(c.x, c.y, c.z, 0.7)); lights.append(PointLight(w3(e.pos, 1), radius: 3.2, color: c, intensity: 0.9)) }
        if e.invulnerable > 0 { fx.x = 0.35 + 0.25 * sin(time * 30) }
        if e.boss != nil && e.state == .asleep { tint = F4(0.6, 0.6, 0.6, 0) }
        var lift: Float = 0
        if e.boss != nil, e.state == .windup, let b = e.boss, e.attack >= 0, b.phases[e.phase].attacks[e.attack].kind == .leap { let k = 1 - Float(e.t) / a.windMax; lift = k > 0.4 ? sin((k - 0.4) / 0.6 * .pi) * 2.6 : 0 }
        let root = Affine.move(w3(e.pos, lift)) * .rotY(yaw(e.facing)) * .scale(sc)
        let pose = Animator.solve(m, root: root, p)
        for (i, t) in pose.parts.enumerated() { put(m.parts[i].mesh, t, tint, fx); if e.boss == nil && e.state != .asleep { ghosts[m.parts[i].mesh, default: []].append(Instance(t, tint: F4(1, 0.2, 0.15, 0.32))) } }
        switch id {
        case "pandar": put(lib.mesh("w_bow"), pose.offhand * .rotX(1.4), tint, fx)
        case "scufar": put(lib.mesh("scut"), root * .move(0.1, 0.72, 0.42) * .rotX(-0.35 * p.windup - (e.state == .recover ? 0.6 : 0)), tint, fx); put(lib.mesh("w_spear"), pose.hand * .rotX(1.5) * .scale(0.85), tint, fx)
        case "cioplitor": put(lib.mesh("w_pick"), pose.hand * .rotX(1.0), tint, fx)
        case "ocnasul": put(lib.mesh("w_boss_pick"), pose.hand * .rotX(0.9), tint, fx)
        case "mesterul": put(lib.mesh("w_boss_hammer"), pose.hand * .rotX(0.9), tint, fx)
        case "licurig": lights.append(PointLight(w3(e.pos, 0.9), radius: 2.6, color: F3(1, 0.8, 0.25), intensity: 0.9))
        case "taciunar": lights.append(PointLight(w3(e.pos, 1.1), radius: 3, color: F3(1, 0.45, 0.12), intensity: 0.9))
        case "prisma", "meduz": lights.append(PointLight(w3(e.pos, 1), radius: 2.8, color: F3(0.75, 0.45, 1), intensity: 0.8 + p.windup))
        case "sporar": if e.state == .windup { lights.append(PointLight(w3(e.pos, 0.8), radius: 3, color: F3(1, 0.4, 0.8), intensity: 1.6 * p.windup)) }
        default: break
        }
        if e.boss != nil { lights.append(PointLight(w3(e.pos, 2.2), radius: 6, color: elementColor(id == "matca" ? .frost : id == "mesterul" ? .fire : id == "stingatorul" ? .shadow : id == "garbovul" ? .poison : .light), intensity: 1.1)) }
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
            case .chest, .secretChest, .campChest:
                let m = lib.model(p.kind == .chest ? "cufar" : "cufar_secret"); var q = Pose(); q.open = p.used ? min(1, Float(p.t) * 2.5) : 0
                for (i, t) in Animator.solve(m, root: at * .rotY(0.785) * .scale(1.05), q).parts.enumerated() { put(m.parts[i].mesh, t, one, F4(0, 0, p.used ? 0 : 0.6, 0)) }
                lights.append(PointLight(w3(p.pos, 0.9), radius: 3, color: p.kind == .chest ? F3(1, 0.75, 0.3) : F3(0.4, 1, 0.9), intensity: p.used ? 0.5 : 0.9))
            case .crate: if !p.used { put(lib.mesh("lada"), at * .rotY(hash(p.id, 3) * 1.5) * .scale(0.95), one, z) }
            case .hearth:
                put(lib.mesh("vatra"), at, one, z)
                if p.used || s.mode == .camp { put(lib.mesh("jar"), at * .move(0, 0.17, 0) * .rotY(time * 0.3) * .scale(1 + 0.05 * sin(time * 9)), F4(1, 1, 1, 0.4), z); lights.append(PointLight(w3(p.pos, 1.3), radius: 8.5, color: F3(1, 0.55, 0.2), intensity: 2.3 + 0.25 * sin(time * 13) + 0.2 * sin(time * 7.3))) }
                else { put(lib.mesh("jar"), at * .move(0, 0.17, 0) * .scale(0.6), F4(0.12, 0.1, 0.12, -1), z); let k = Float(p.t / 0.9); if k > 0 { ringFlat(&add, w3(p.pos, 0.06), 2.3, 0.1, F4(1, 0.6, 0.2, 0.35)); arc(&add, w3(p.pos, 0.07), 1.35, 0.16, 0, k * 6.283, F4(1, 0.7, 0.25, 0.9)) } else { ringFlat(&add, w3(p.pos, 0.06), 1.35, 0.06, F4(1, 0.6, 0.2, 0.25 + 0.15 * sin(time * 3))) } }
            case .exit:
                put(lib.mesh("portal"), at * .rotY(0.785), one, z); put(lib.mesh("portal_miez"), at * .rotY(0.785) * .move(0, 0, 0.02 * sin(time * 4)), F4(1, 1, 1, 0.3 + 0.2 * sin(time * 5)), z); lights.append(PointLight(w3(p.pos, 1.3), radius: 6, color: F3(1, 0.6, 0.25), intensity: 2))
            case .blacksmith, .merchant:
                let smith = p.kind == .blacksmith, m = lib.model(smith ? "fierar" : "negustor"); var q = Pose(); q.time = time + Float(p.id)
                if smith { q.windup = max(0, sin(time * 2.6)) * 0.8; q.strike = max(0, sin(time * 2.6 + 2)) }
                let face = p.pos.distance(s.hero.pos) < 4 ? yaw((s.hero.pos - p.pos).angle) : 0.785
                let pose = Animator.solve(m, root: at * .rotY(face), q); for (i, t) in pose.parts.enumerated() { put(m.parts[i].mesh, t, one, F4(0, 0, 0.4, 0)) }
                if smith { put(lib.mesh("w_hammer"), pose.hand * .rotX(1.2) * .scale(0.8), one, z); put(lib.mesh("nicovala"), .move(w3(p.pos + Vec2(0.95, 0.75))) * .rotY(0.5) * .scale(1.15), one, z); lights.append(PointLight(w3(p.pos + Vec2(0.9, 0.7), 1), radius: 3.5, color: F3(1, 0.5, 0.15), intensity: 1.2)); if sin(time * 2.6 + 2) > 0.97 { burst(w3(p.pos + Vec2(0.95, 0.75), 0.75), F3(1, 0.7, 0.2), 3, speed: 2, size: 0.05, life: 0.4, up: 3, e: 1) } }
                else { put(lib.mesh("taraba"), .move(w3(p.pos + Vec2(-0.2, -1.15))) * .scale(0.95), one, z) }
            case .map: put(lib.mesh("harta"), at * .rotY(0.785), one, z); lights.append(PointLight(w3(p.pos, 1.3), radius: 3, color: F3(1, 0.8, 0.5), intensity: 0.9))
            default: break
            }
            if s.nearby?.id == p.id { ringFlat(&add, w3(p.pos, 0.06), 0.95, 0.07, F4(1, 0.85, 0.4, 0.6 + 0.3 * sin(time * 6))) }
        }
        if s.mode == .camp { put(lib.mesh("cort"), .move(w3(GameSim.campTent)) * .rotY(0.785), one, z) }
        // porți închise
        let fx = Int(focus.x), fz = Int(focus.z)
        for y in max(0, fz - 14)...max(0, min(s.dungeon.height - 1, fz + 14)) { for x in max(0, fx - 14)...max(0, min(s.dungeon.width - 1, fx + 14)) where s.dungeon[x, y] == .gate {
            let along = s.dungeon[x - 1, y] == .gate || s.dungeon[x + 1, y] == .gate, c = F3(Float(x) + 0.5, 0, Float(y) + 0.5)
            put(lib.mesh("bariera"), .move(c) * .rotY(along ? 0 : .pi / 2) * .scale(1, 0.9 + 0.03 * sin(time * 6), 1), F4(1, 1, 1, 0.15 + 0.15 * sin(time * 5 + Float(x))), z); lights.append(PointLight(c + F3(0, 1, 0), radius: 3.5, color: F3(1, 0.5, 0.2), intensity: 1.1))
        } }
    }
    private func pickup(_ p: Pickup, _ put: (Int, Affine, F4, F4) -> Void, _ add: inout [FXVertex], _ lights: inout [PointLight]) {
        let hop = Float(max(0, 0.45 - p.age)) * 2 * Float(p.age) * 4, y = 0.32 + 0.07 * sin(time * 3 + Float(p.id)) + hop, m = Affine.move(w3(p.pos, y)) * .rotY(time * 2.4 + Float(p.id))
        switch p.kind {
        case .coin: put(lib.mesh("moneda"), m, F4(1, 1, 1, 0.1), .zero)
        case .arrows: put(lib.mesh("sageti"), m, F4(1, 1, 1, 0.15), .zero)
        case .heart: put(lib.mesh("inima"), m, F4(1, 1, 1, 0.2), .zero)
        case .essence: put(lib.mesh("esenta"), m, F4(1, 1, 1, 0.2), .zero)
        case .relic: put(lib.mesh("relicva"), m * .move(0, 0.2, 0) * .scale(1.2), F4(1, 1, 1, 0.2), .zero); ray(&add, p.pos, F3(0.35, 1, 0.9), 3.4); lights.append(PointLight(w3(p.pos, 1), radius: 4, color: F3(0.35, 1, 0.9), intensity: 1.6))
        case .item(let i): put(lib.mesh("prada_" + i.rarity.rawValue), m * .move(0, 0.12, 0) * .scale(1.15), F4(1, 1, 1, 0.15), .zero); let c = rarityColor(i.rarity); if i.rarity != .comun { ray(&add, p.pos, c, i.rarity == .unic ? 4.2 : 2.8); lights.append(PointLight(w3(p.pos, 1), radius: 4, color: c, intensity: i.rarity == .unic ? 2 : 1.3)) } else { ringFlat(&add, w3(p.pos, 0.05), 0.35, 0.05, F4(c.x, c.y, c.z, 0.5)) }
        }
    }

    // MARK: Zone pe podea
    private func ground(_ s: GameSim, _ blend: inout [FXVertex], _ add: inout [FXVertex], _ lights: inout [PointLight]) {
        for z in s.zones {
            let c: F3 = switch z.kind { case .fire: F3(1, 0.32, 0.05); case .frost: F3(0.35, 0.8, 1); case .poison: F3(0.45, 0.9, 0.15); case .heal: F3(0.3, 1, 0.45) }
            let f = Float(min(1, min(z.life * 1.5, (z.maxLife - z.life) * 5 + 0.2))), p = w3(z.pos, 0.035), r = Float(z.radius)
            disc(&blend, p, r * 1.08, F4(c.x * 0.5, c.y * 0.5, c.z * 0.5, 0.5 * f), hard: 1); disc(&add, p, r, F4(c.x, c.y, c.z, 0.35 * f * (0.85 + 0.15 * sin(time * 9 + Float(z.id))))); ringFlat(&add, p, r, 0.07, F4(c.x, c.y, c.z, 0.7 * f))
            if z.radius > 1 { lights.append(PointLight(w3(z.pos, 0.6), radius: r * 1.8, color: c, intensity: 1.1 * f)) }
        }
        for t in s.telegraphs {
            let k = Float(min(1, t.t / t.duration)), mine = t.hitsEnemies
            let base = mine ? F3(0.4, 0.8, 1) : t.harmless ? F3(1, 0.62, 0.15) : F3(1, 0.16, 0.08)
            let a: Float = (t.harmless && !mine ? 0.55 : 0.85) * min(1, Float(t.t) * 8), c = F4(base.x, base.y, base.z, a), p = w3(t.pos, 0.045)
            func v(_ q: F3, _ u: Float, _ w: Float) -> FXVertex { FXVertex(q, c, u, w, kind: 3, z: k) }
            switch t.shape {
            case .circle(let r): fan(&blend, p, Float(r), 0, 6.2832, 36, v, edge: false)
            case .cone(let r, let an): fan(&blend, p, Float(r), Float(t.angle - an / 2), Float(an), 20, v, edge: true)
            case .rect(let l, let w):
                let u = w3(Vec2.fromAngle(t.angle)), n = w3(Vec2.fromAngle(t.angle).perpendicular) * Float(w / 2), e = u * Float(l), m0 = v(p, 0, 0), m1 = v(p + e, 1, 0)
                for g: Float in [-1, 1] { let q0 = v(p + n * g, 0, 1), q1 = v(p + e + n * g, 1, 1); blend += [m0, m1, q1, m0, q1, q0] }
            }
        }
        for b in s.beams {
            let u = w3(Vec2.fromAngle(b.angle)), a = w3(b.pos, 0.7) + u * 0.6, e = w3(b.pos, 0.7) + u * Float(b.length), n = w3(Vec2.fromAngle(b.angle).perpendicular) * Float(b.width) * (0.6 + 0.08 * sin(time * 40))
            for (q, c) in [(n, F4(0.75, 0.25, 1, 0.75)), (n * 0.4, F4(1, 0.85, 1, 1))] { band(&add, a, e, q, c) }
            for k in 1...3 { lights.append(PointLight(mix(a, e, Float(k) / 3.5), radius: 3.5, color: F3(0.8, 0.35, 1), intensity: 1.5)) }
        }
        if s.hero.whirlT > 0 { for k in 0..<3 { arc(&add, w3(s.hero.pos, 0.3 + 0.35 * Float(k)), 1.5 + 0.45 * Float(k), 0.35, time * (9 - Float(k)) + Float(k) * 2, 2.4, F4(0.65, 0.45, 0.85, 0.45)) } }
        if let v = s.stats.all[.aura], v > 0, s.hero.alive { ringFlat(&add, w3(s.hero.pos, 0.05), 2.2, 0.12, F4(1, 0.4, 0.08, 0.35 + 0.1 * sin(time * 6))); disc(&add, w3(s.hero.pos, 0.04), 2.2, F4(1, 0.3, 0.05, 0.16)) }
        if s.hero.shield > 0 { for k in 0..<3 { ringFlat(&add, w3(s.hero.pos, 0.2 + 0.45 * Float(k)), 0.62 - 0.05 * abs(Float(k) - 1), 0.07, F4(0.9, 0.82, 0.65, 0.6)) } }
    }

    // MARK: Efecte
    private func effects(_ s: GameSim, _ add: inout [FXVertex], _ blend: inout [FXVertex], _ eye: F3) {
        for l in slashes {
            let k = l.t / l.dur, h = Animator.ease(k), fade = 1 - smooth(0.5, 0.95, k), p = w3(l.pos), rev: Float = l.combo == 1 ? 1 : -1
            if k < 0.1 { continue }
            if l.style == "spear" {
                let u = F3(cos(l.angle), 0, sin(l.angle)), n = F3(-u.z, 0, u.x) * 0.22, tip = p + u * (l.range * min(1, h * 1.15)) + F3(0, 0.62, 0), b = p + u * 0.3 + F3(0, 0.62, 0)
                tri(&add, b + n, b - n, tip, F4(l.c.x, l.c.y, l.c.z, 0.8 * fade)); tri(&add, b + n * 0.4, b - n * 0.4, tip + u * 0.3, F4(1, 1, 1, 0.8 * fade)); continue
            }
            let big: Float = l.combo == 2 ? 1.15 : 1, arcA = l.arc * big, n = 18
            let start = l.angle - rev * arcA / 2, sweep = rev * arcA * h, tail = max(0, h - 0.75)
            for q in 0..<n {
                let f0 = tail + (1 - tail) * Float(q) / Float(n), f1 = tail + (1 - tail) * Float(q + 1) / Float(n)
                func at(_ f: Float, _ rr: Float) -> F3 { let a = start + sweep * f; return p + F3(cos(a) * rr, 0.55 + (l.combo == 2 ? 0.35 * (1 - f) : 0.12 * rev * (f - 0.5)), sin(a) * rr) }
                let ro = l.range * big, ri = l.range * 0.45, a0 = f0 * f0 * fade, a1 = f1 * f1 * fade
                let c0 = F4(l.c.x, l.c.y, l.c.z, a0 * 0.85), c1 = F4(l.c.x, l.c.y, l.c.z, a1 * 0.85), z0 = F4(l.c.x, l.c.y, l.c.z, 0)
                add += [FXVertex(at(f0, ri), z0), FXVertex(at(f1, ri), z0), FXVertex(at(f1, ro), c1), FXVertex(at(f0, ri), z0), FXVertex(at(f1, ro), c1), FXVertex(at(f0, ro), c0)]
                let w0 = F4(1, 1, 1, a0), w1 = F4(1, 1, 1, a1), rm = ro * 0.9
                add += [FXVertex(at(f0, rm), w0), FXVertex(at(f1, rm), w1), FXVertex(at(f1, ro), w1), FXVertex(at(f0, rm), w0), FXVertex(at(f1, ro), w1), FXVertex(at(f0, ro), w0)]
            }
        }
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
            let k = p.t / 0.85, pop = 1 + 0.7 * max(0, 1 - p.t * 9), px: Float = 0.062 * p.size * pop * 0.8, a = 1 - smooth(0.6, 1, k)
            let c = PixelFont.pixels(p.text), base = p.p + dir * 4 + up * (1.1 * (1 - (1 - k) * (1 - k))) + right * (p.vx * k) - right * (c.width * px / 2)
            for (pad, col, off) in [(px * 0.55, F4(0.04, 0.02, 0.06, a * 0.9), Float(-0.02)), (0, F4(p.c.x, p.c.y, p.c.z, a), 0)] { for (x, y) in c.cells { let q = base + right * (x * px) + up * (y * px) + dir * off; quad(&o, q - (right + up) * pad, q + right * (px + pad) - up * pad, q + (right + up) * (px + pad), q + up * (px + pad) - right * pad, col) } }
        }
    }

    // MARK: Primitive
    private func tri(_ o: inout [FXVertex], _ a: F3, _ b: F3, _ c: F3, _ k: F4) { o += [FXVertex(a, k), FXVertex(b, k), FXVertex(c, k)] }
    private func quad(_ o: inout [FXVertex], _ a: F3, _ b: F3, _ c: F3, _ d: F3, _ k: F4) { o += [FXVertex(a, k), FXVertex(b, k), FXVertex(c, k), FXVertex(a, k), FXVertex(c, k), FXVertex(d, k)] }
    private func band(_ o: inout [FXVertex], _ a: F3, _ b: F3, _ n: F3, _ k: F4) { let v = [FXVertex(a - n, k, 0, -1, kind: 2), FXVertex(b - n, k, 1, -1, kind: 2), FXVertex(b + n, k, 1, 1, kind: 2), FXVertex(a + n, k, 0, 1, kind: 2)]; o += [v[0], v[1], v[2], v[0], v[2], v[3]] }
    private func disc(_ o: inout [FXVertex], _ p: F3, _ r: Float, _ k: F4, hard: Float = 0, billboard: (F3, F3)? = nil) { let x = (billboard?.0 ?? F3(1, 0, 0)) * r, z = (billboard?.1 ?? F3(0, 0, 1)) * r; let v = [FXVertex(p - x - z, k, -1, -1, kind: 1, z: hard), FXVertex(p + x - z, k, 1, -1, kind: 1, z: hard), FXVertex(p + x + z, k, 1, 1, kind: 1, z: hard), FXVertex(p - x + z, k, -1, 1, kind: 1, z: hard)]; o += [v[0], v[1], v[2], v[0], v[2], v[3]] }
    private func ringFlat(_ o: inout [FXVertex], _ p: F3, _ r: Float, _ w: Float, _ k: F4) { arc(&o, p, r, w, 0, 6.2832, k) }
    private func arc(_ o: inout [FXVertex], _ p: F3, _ r: Float, _ w: Float, _ a0: Float, _ sweep: Float, _ k: F4) {
        let n = max(6, Int(abs(sweep) / 6.2832 * 32))
        for i in 0..<n {
            let a = a0 + sweep * Float(i) / Float(n), b = a0 + sweep * Float(i + 1) / Float(n), u = F3(cos(a), 0, sin(a)), v = F3(cos(b), 0, sin(b)), ri = max(0, r - w)
            let q = [FXVertex(p + u * ri, k, 0, -1, kind: 2), FXVertex(p + v * ri, k, 0, -1, kind: 2), FXVertex(p + v * (r + w), k, 0, 1, kind: 2), FXVertex(p + u * (r + w), k, 0, 1, kind: 2)]
            o += [q[0], q[1], q[2], q[0], q[2], q[3]]
        }
    }
    private func fan(_ o: inout [FXVertex], _ p: F3, _ r: Float, _ a0: Float, _ sweep: Float, _ n: Int, _ v: (F3, Float, Float) -> FXVertex, edge: Bool) {
        for i in 0..<n { let f0 = Float(i) / Float(n), f1 = Float(i + 1) / Float(n), a = a0 + sweep * f0, b = a0 + sweep * f1; o += [v(p, 0, edge ? abs(f0 + f1 - 1) : 0), v(p + F3(cos(a), 0, sin(a)) * r, 1, edge ? abs(f0 * 2 - 1) : 0), v(p + F3(cos(b), 0, sin(b)) * r, 1, edge ? abs(f1 * 2 - 1) : 0)] }
    }
    private func ray(_ o: inout [FXVertex], _ p: Vec2, _ c: F3, _ h: Float) {
        let b = w3(p, 0.05), t = b + F3(0, h, 0), n = normalize(F3(1, 0, -1)), k: Float = 0.75 + 0.15 * sin(time * 4)
        for (w, a, q) in [(Float(0.26), Float(0.55), c), (0.08, 0.9, mix(c, F3(1, 1, 1), 0.6))] { let c0 = F4(q.x, q.y, q.z, a * k), c1 = F4(q.x, q.y, q.z, 0); let v = [FXVertex(b - n * w, c0, 0, -1, kind: 2), FXVertex(t - n * w, c1, 1, -1, kind: 2), FXVertex(t + n * w, c1, 1, 1, kind: 2), FXVertex(b + n * w, c0, 0, 1, kind: 2)]; o += [v[0], v[1], v[2], v[0], v[2], v[3]] }
        disc(&o, b, 0.7, F4(c.x, c.y, c.z, 0.5 * k))
    }
    private func streak(_ o: inout [FXVertex], _ p: Projectile, _ c: F3, _ w: Float) { let u = p.vel.normalized, a = w3(p.pos, 0.7), b = w3(p.pos - u * 0.9, 0.7), n = w3(u.perpendicular) * w * 1.4 + F3(0, w * 0.6, 0); let c0 = F4(c.x, c.y, c.z, 0.7), c1 = F4(c.x, c.y, c.z, 0); let v = [FXVertex(b - n, c1, 0, -1, kind: 2), FXVertex(a - n, c0, 1, -1, kind: 2), FXVertex(a + n, c0, 1, 1, kind: 2), FXVertex(b + n, c1, 0, 1, kind: 2)]; o += [v[0], v[1], v[2], v[0], v[2], v[3]] }
}
extension F3 { func lerp3(_ b: F3, _ t: Float) -> F3 { mix(self, b, t) } }
