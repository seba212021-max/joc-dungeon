import Foundation

/// Pragurile gesturilor de pe ceas, din `gestures.json`. Distanțele sunt în puncte de ecran, timpii în secunde.
public struct TouchDef: Codable, Sendable {
    public let deadZone, radius, quickTime, flickDistance, tapTime, tapDrift: Double
    public let window, jerkDistance, calmDistance, liftDistance, jerkRest: Double
    public let rollBuffer, relicBuffer: Double
    /// Mică, normală, mare.
    public let sensitivity: [Double]
    /// De câte ori mai îngăduitor când tutorialul ajută.
    public let help: Double
}

/// Citește un singur deget: tragere, glisare, atingere. Lucrează doar cu puncte și timpi, deci se testează fără ecran.
public struct TouchReader: Sendable {
    /// Direcția glisării e în planul ecranului (y în jos), cu lungimea 1.
    public enum Command: Equatable, Sendable { case roll(Vec2), relic }
    public enum Gesture: Equatable, Sendable { case tap, flick, drag, press }
    public let def: TouchDef
    public var sensitivity: Double, helping = false
    public private(set) var down = false
    /// Joystickul: direcție pe ecran, lungime 0...1.
    public private(set) var stick = Vec2.zero
    public private(set) var point = Vec2.zero
    /// Ce gest a fost ultimul deget ridicat; `nil` dacă sistemul l-a întrerupt.
    public private(set) var last: Gesture?
    private var origin = Vec2.zero, start = Vec2.zero, startT = 0.0, reach = 0.0
    private var trail: [(p: Vec2, t: Double)] = [], armed = false, jerkT = -99.0

    public init(_ d: TouchDef = GameData.shared.touch, sensitivity: Double = 1) { def = d; self.sensitivity = max(0.2, sensitivity) }
    private var ease: Double { helping ? def.help : 1 }

    public mutating func began(_ p: Vec2, _ t: Double) {
        down = true; stick = .zero; point = p; origin = p; start = p; startT = t; reach = 0
        trail = [(p, t)]; armed = false; last = nil; jerkT = -99
    }
    public mutating func moved(_ p: Vec2, _ t: Double) -> Command? {
        guard down else { began(p, t); return nil }
        track(p, t)
        // joystick relativ: centrul vine după deget, ca întoarcerea să fie scurtă
        let r = def.radius / sensitivity, dead = def.deadZone / sensitivity
        var d = p - origin
        if d.length > r { origin = p - d.normalized * r; d = p - origin }
        stick = d.length > dead ? d * (1 / max(1, r)) : .zero
        // smucitură: mult mai rapidă decât o întoarcere, și numai după o clipă de mers liniștit
        guard t - startT > def.quickTime * ease else { return nil }
        let v = recent(t), l = v.length * sensitivity
        if l < def.calmDistance { armed = true }
        if armed, l >= def.jerkDistance { armed = false; jerkT = t; return .roll(v.normalized) }
        return nil
    }
    public mutating func ended(_ p: Vec2, _ t: Double) -> Command? {
        guard down else { return nil }
        track(p, t); defer { down = false; stick = .zero; trail = [] }
        let time = t - startT, d = p - start
        if time <= def.quickTime * ease {
            // o atingere rapidă e mereu o comandă
            if d.length * sensitivity >= def.flickDistance / ease { last = .flick; return .roll(d.normalized) }
            last = .tap; return .relic
        }
        if reach <= def.tapDrift * ease, time <= def.tapTime * ease { last = .tap; return .relic }
        let v = recent(t)
        if t - jerkT < def.jerkRest { last = .flick; return nil } // smucitura a dat deja comanda
        if v.length * sensitivity >= def.liftDistance / ease { last = .flick; return .roll(v.normalized) }
        last = reach > def.deadZone / sensitivity ? .drag : .press
        return nil
    }
    /// Sistemul a luat gestul (notificare, ecran stins, margine): eroul se oprește, nicio comandă.
    public mutating func cancelled() { down = false; stick = .zero; trail = []; last = nil }

    private mutating func track(_ p: Vec2, _ t: Double) {
        // un deget nemișcat nu trimite nimic: ultimul loc e valabil până chiar înaintea acestei mișcări
        if let l = trail.last, t - l.t > 0.034 { trail.append((l.p, t - 0.017)) }
        trail.append((p, t)); trail.removeAll { t - $0.t > def.window + 0.001 }
        point = p; reach = max(reach, (p - start).length)
    }
    /// Cât s-a mutat degetul în ultima fereastră.
    private func recent(_ t: Double) -> Vec2 { trail.first.map { point - $0.p } ?? .zero }
}

/// Mai multe degete: primul conduce, oricare altul e doar o scurtătură pentru relicvă.
public struct TouchPad {
    public enum Phase: Sendable { case active, ended, cancelled }
    public var reader: TouchReader, secondFinger = true
    /// Câte degete au fost văzute deodată, pentru pagina de gesturi.
    public private(set) var most = 0
    private var main: AnyHashable?, extra: [AnyHashable: (p: Vec2, t: Double, far: Double)] = [:]
    public init(_ r: TouchReader) { reader = r }
    public mutating func handle(_ id: AnyHashable, _ phase: Phase, _ p: Vec2, _ t: Double) -> TouchReader.Command? {
        if main == nil, phase == .active, extra[id] == nil { main = id; reader.began(p, t); most = max(most, 1); return nil }
        if id == main {
            switch phase {
            case .active: return reader.moved(p, t)
            case .ended: main = nil; return reader.ended(p, t)
            case .cancelled: main = nil; reader.cancelled(); return nil
            }
        }
        guard main != nil || extra[id] != nil else { return nil }
        switch phase {
        case .active:
            if let e = extra[id] { extra[id]!.far = max(e.far, e.p.distance(p)) } else { extra[id] = (p, t, 0); most = max(most, 2) }
            return nil
        case .cancelled: extra[id] = nil; return nil
        case .ended:
            guard let e = extra.removeValue(forKey: id) else { return nil }
            return secondFinger && t - e.t <= reader.def.tapTime && e.far <= reader.def.tapDrift ? .relic : nil
        }
    }
    public mutating func cancel() { main = nil; extra = [:]; reader.cancelled() }
}

/// Leagă degetul de simulare: joystick, comenzi păstrate o clipă, pilot automat.
public struct WatchControls {
    public let def: TouchDef
    /// Direcția de mers, în planul lumii.
    public var stick = Vec2.zero
    /// Relicva aleasă (locul ei în echipament).
    public var slot: Int?
    /// Eroul se mișcă singur; degetul, dacă trage, are prioritate.
    public var pilot: Bot?
    private var roll: (dir: Vec2, left: Double)?, relic = 0.0
    public init(_ d: TouchDef = GameData.shared.touch) { def = d }
    public var waiting: Bool { roll != nil || relic > 0 }

    /// `false` = nu se poate și nici nu va putea în scurt timp; se aude pe loc, nu după așteptare.
    @discardableResult
    public mutating func askRoll(_ dir: Vec2, _ s: GameSim) -> Bool {
        guard s.hero.alive, s.outcome == .running, s.hero.rollCD <= def.rollBuffer else { s.events.append(.notReady); return false }
        roll = (dir.length > 0.01 ? dir.normalized : .zero, def.rollBuffer + 0.05); return true
    }
    @discardableResult
    public mutating func askRelic(_ s: GameSim) -> Bool {
        guard s.hero.alive, s.outcome == .running, s.allowsRelic, let k = slot, s.canUseRelic(k) || (s.hasEssence(k) && s.hero.relicCD[k] <= def.relicBuffer) else { s.events.append(.notReady); return false }
        relic = def.relicBuffer + 0.05; return true
    }
    public mutating func stop() { stick = .zero; roll = nil; relic = 0 }

    /// Comenzile pentru un pas de simulare.
    public mutating func input(_ s: GameSim, _ dt: Double) -> Input {
        var i = Input()
        i.move = stick
        if stick.length < 0.05, var b = pilot {
            let want = b.input(s, dt); pilot = b
            i.move = want.attack && !b.fleeing ? .zero : want.move
        }
        if let r = roll {
            if s.hero.rollCD <= 0, !s.hero.rolling, s.hero.dashT <= 0, s.hero.alive {
                roll = nil; i.roll = true
                if r.dir.length > 0.5 { i.move = r.dir }
            } else { roll!.left -= dt; if roll!.left <= 0 { roll = nil; s.events.append(.notReady) } }
        } else if relic > 0 {
            if let k = slot, s.canUseRelic(k), !s.hero.rolling { relic = 0; i.relic = k } else { relic -= dt; if relic <= 0 { relic = 0; s.events.append(.notReady) } }
        }
        return i
    }
}
