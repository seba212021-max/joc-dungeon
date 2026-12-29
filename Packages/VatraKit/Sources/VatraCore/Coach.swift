import Foundation

/// Lecțiile târzii, arătate la prima ocazie reală.
public enum WatchTip: String, Codable, CaseIterable, Sendable {
    case danger, perfect, crown, pinch, doors
    public var text: String {
        switch self {
        case .danger: "Semnul roșu lovește. Ieși din el"
        case .perfect: "Rostogolire perfectă: relicva se încarcă"
        case .crown: "Rotește coroana: altă relicvă"
        case .pinch: "Lipește degetele de două ori: relicva"
        case .doors: "Alege drumul: atinge o ușă"
        }
    }
}

/// Ce a învățat jucătorul pe ceas. Ține doar de ceas, deci nu intră în salvare.
public struct WatchCoach: Codable, Equatable, Sendable {
    public private(set) var fights = 0
    public private(set) var seen: Set<WatchTip> = []
    /// Tutorialul: terminat sau sărit; altfel, lecția la care a rămas.
    public private(set) var learned = false, step = LessonStep.move
    public private(set) var lastPlayed: Double?
    private var used = false
    /// Dușmanii cunoscuți: în fiecare luptă apare cel mult unul nou.
    public private(set) var known: Set<String> = []
    /// Înfrângeri la rând și ultima provocare a zilei câștigată.
    public private(set) var losses = 0, daily = 0
    public init() {}
    private enum CodingKeys: String, CodingKey { case fights, seen, learned, step, lastPlayed, used, known, losses, daily }
    /// Câmpurile noi lipsesc la cine a jucat deja; nu trebuie să o ia de la capăt cu tutorialul.
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self); func get<T: Decodable>(_ k: CodingKeys, _ v: T) -> T { (try? c.decodeIfPresent(T.self, forKey: k)) ?? v }
        fights = get(.fights, 0); seen = Set(get(.seen, [String]()).compactMap(WatchTip.init)); learned = get(.learned, false); step = get(.step, .move); lastPlayed = try? c.decodeIfPresent(Double.self, forKey: .lastPlayed)
        used = get(.used, false); known = get(.known, []); losses = get(.losses, 0); daily = get(.daily, 0)
    }

    public mutating func reached(_ s: LessonStep) { if s == .done { learned = true; step = .move } else { step = s } }
    /// Terminat sau sărit: de acum pornește meniul.
    public mutating func finishLesson() { learned = true; step = .move }
    public mutating func startFight(now: Double = Date().timeIntervalSince1970) { fights += 1; used = false; lastPlayed = now }
    /// Care dintre primele lupte urmează (0, 1, 2); apoi `nil`.
    public func firstFight(_ o: OutingDef = GameData.shared.outings) -> Int? { let n = max(0, fights - 1); return n < o.firstFights ? n : nil }
    /// Ce dușmani pot veni în lupta de acum. Zonele terminate pe telefon sunt deja cunoscute.
    public mutating func meet(_ m: MissionConfig, cleared: Set<String>, _ d: GameData = .shared) -> [String: Double] {
        let o = d.outings, zone = m.enemies(d)
        if let n = firstFight(o) { // primele lupte: doar dușmani simpli, câte unul în plus
            let z = d.zones[0].enemies, ids = o.simple.filter { z[$0] != nil }.prefix(n + 1); known.formUnion(ids)
            return Dictionary(uniqueKeysWithValues: ids.map { ($0, z[$0]!) })
        }
        for z in d.zones where cleared.contains(z.id) { known.formUnion(z.enemies.keys) }
        if let new = zone.filter({ !known.contains($0.key) }).max(by: { ($0.value, $1.key) < ($1.value, $0.key) })?.key { known.insert(new) }
        var pool = zone.filter { known.contains($0.key) }
        // o zonă nouă începe cu un singur dușman nou, lângă doi vechi
        if pool.count < 3 { for id in o.simple where known.contains(id) && pool[id] == nil && pool.count < 3 { pool[id] = 1.5 } }
        return pool
    }
    public mutating func ended(won: Bool) { losses = won ? 0 : losses + 1 }
    /// După două înfrângeri la rând se poate alege o variantă mai ușoară.
    public func offersEase(_ o: OutingDef = GameData.shared.outings) -> Bool { losses >= o.easeAfter }
    public mutating func dailyWon(_ day: Int) { daily = day }
    /// Cel mult un sfat pe luptă și niciunul în primele lupte.
    public mutating func offer(_ t: WatchTip, _ d: LessonDef = GameData.shared.lesson) -> Bool {
        guard !used, fights > d.tipAfterFights, !seen.contains(t) else { return false }
        used = true; seen.insert(t); return true
    }
    /// Au trecut două săptămâni de la ultima luptă?
    public func rusty(now: Double = Date().timeIntervalSince1970, _ d: LessonDef = GameData.shared.lesson) -> Bool { learned && lastPlayed.map { now - $0 > d.reminderDays * 86_400 } ?? false }
    public mutating func reminded(now: Double = Date().timeIntervalSince1970) { lastPlayed = now }
}
