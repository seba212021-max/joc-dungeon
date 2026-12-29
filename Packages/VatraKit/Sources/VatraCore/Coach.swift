import Foundation

/// Lecțiile târzii, arătate la prima ocazie reală.
public enum WatchTip: String, Codable, CaseIterable, Sendable {
    case danger, perfect, crown, pinch
    public var text: String {
        switch self {
        case .danger: "Semnul roșu lovește. Ieși din el"
        case .perfect: "Rostogolire perfectă: relicva se încarcă"
        case .crown: "Rotește coroana: altă relicvă"
        case .pinch: "Atinge două degete: relicva"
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
    public init() {}

    public mutating func reached(_ s: LessonStep) { if s == .done { learned = true; step = .move } else { step = s } }
    /// Terminat sau sărit: de acum pornește meniul.
    public mutating func finishLesson() { learned = true; step = .move }
    public mutating func startFight(now: Double = Date().timeIntervalSince1970) { fights += 1; used = false; lastPlayed = now }
    /// Cel mult un sfat pe luptă și niciunul în primele lupte.
    public mutating func offer(_ t: WatchTip, _ d: LessonDef = GameData.shared.lesson) -> Bool {
        guard !used, fights > d.tipAfterFights, !seen.contains(t) else { return false }
        used = true; seen.insert(t); return true
    }
    /// Au trecut două săptămâni de la ultima luptă?
    public func rusty(now: Double = Date().timeIntervalSince1970, _ d: LessonDef = GameData.shared.lesson) -> Bool { learned && lastPlayed.map { now - $0 > d.reminderDays * 86_400 } ?? false }
    public mutating func reminded(now: Double = Date().timeIntervalSince1970) { lastPlayed = now }
}
