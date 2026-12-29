import Foundation

/// Jucător cu limite de om: un singur deget, cele 3 gesturi, 350 ms până observă ceva, direcții imprecise. Nu dă niciodată două comenzi deodată.
/// Mișcă un deget adevărat (puncte și timpi) prin `TouchReader`, deci probează și recunoașterea gesturilor.
public struct ThumbBot {
    public static let reaction = 0.35
    public var bot: Bot, controls = WatchControls(), reader = TouchReader()
    public private(set) var flicks = 0, taps = 0
    private enum Finger { case up, drag, flick(Vec2, Double), tap(Double) }
    private var finger = Finger.up, spot = Vec2.zero, clock = 0.0, rest = 0.0, heading = 0.0, turnT = 0.0
    private var rng: SeededRNG, step = LessonStep.move, since = 0.0, slot = 0, relicT = 0.0, clumsy = false
    /// Greșeala de direcție, în radiani, și viteza degetului, în puncte pe secundă.
    let wobble = 0.35, speed = 700.0
    public init(seed: UInt64 = 1, skill: Double = 0.75) { bot = Bot(seed: seed, skill: skill, reaction: Self.reaction); rng = SeededRNG(seed: seed &* 31 &+ 7) }

    public mutating func input(_ s: GameSim, _ dt: Double) -> Input {
        clock += dt; rest = max(0, rest - dt); turnT -= dt; relicT -= dt
        let w = s.lesson == nil ? fight(s, dt) : learn(s, dt)
        var cmd: TouchReader.Command?
        switch finger {
        case .flick(let d, let left):
            spot += d * (speed * dt); cmd = reader.moved(spot, clock)
            if left <= dt { cmd = lift(s) ?? cmd } else { finger = .flick(d, left - dt) }
        case .tap(let left): if left <= dt { cmd = lift(s) } else { finger = .tap(left - dt) }
        case .up, .drag:
            if w.roll, rest <= 0 {
                let d = Vec2.fromAngle(w.move.length > 0.1 ? w.move.angle + rng.range(-wobble, wobble) : rng.range(0, 6.283))
                touch(); finger = .flick(d, 0.09); rest = 0.3; flicks += 1
            } else if w.relic != nil, rest <= 0 {
                if case .drag = finger { cmd = lift(s) } else { slot = w.relic!; touch(); finger = .tap(0.07); rest = 0.3; taps += 1 }
            } else if w.move.length > 0.1 {
                // direcția se corectează de câteva ori pe secundă, nu la fiecare cadru
                if turnT <= 0 { turnT = 0.2; heading = w.move.angle + rng.range(-wobble, wobble) }
                touch(); finger = .drag
                let goal = Vec2.fromAngle(heading) * 60, d = goal - spot
                spot += d.normalized * min(d.length, 420 * dt); cmd = reader.moved(spot, clock)
            } else if case .drag = finger { cmd = lift(s) }
        }
        switch cmd { case .roll(let d): controls.askRoll(d, s); case .relic: controls.slot = slot; controls.askRelic(s); case nil: break }
        controls.stick = reader.stick
        return controls.input(s, dt)
    }
    private mutating func touch() { if !reader.down { spot = .zero; reader.began(spot, clock) } }
    private mutating func lift(_ s: GameSim) -> TouchReader.Command? { finger = .up; let c = reader.ended(spot, clock); if let g = reader.last { s.touched(g) }; return c }

    private mutating func fight(_ s: GameSim, _ dt: Double) -> Input {
        var i = bot.input(s, dt)
        if i.attack, !bot.fleeing, !i.roll { i.move = .zero } // în raza armei ridică degetul
        // relicva: nu mai des decât ar apăsa un om, și doar când are rost
        if i.relic != nil { if relicT > 0 { i.relic = nil } else { relicT = 0.8 } }
        return i
    }
    /// În tutorial face ce scrie pe ecran, după ce îi ia o clipă să citească. Ca orice începător, nimerește uneori alt gest din prima.
    private mutating func learn(_ s: GameSim, _ dt: Double) -> Input {
        let l = s.lesson!; var i = Input()
        if l.step != step { step = l.step; since = 0; clumsy = rng.range(0, 1) < 0.5 }; since += dt
        guard l.rest <= 0, since > 3 else { return i }
        if clumsy, l.step != .fight, l.step != .strike { clumsy = false; since = 1; if l.step == .relic { i.roll = true } else { i.relic = 0 }; return i }
        switch l.step {
        case .move: if let g = l.goal { i.move = g - s.hero.pos }
        case .strike: if let e = s.enemies.first(where: \.alive), !l.used || e.pos.distance(s.hero.pos) > 2.6 { i.move = e.pos - s.hero.pos }
        case .roll: if let t = s.telegraphs.first(where: \.big), t.t > 0.7, s.hero.rollCD <= 0 { i.roll = true; i.move = Vec2(1, 0.3) }
        case .relic: if !l.used { i.relic = 0 }
        case .fight: return fight(s, dt)
        case .done: break
        }
        return i
    }
}
