import Foundation

/// Ritmul ceasului: 60 de cadre pe secundă, câte arată ecranul. Dacă ceasul nu ține pasul, întâi scad efectele, abia la urmă cadrele.
/// Avertizările nu se schimbă la nicio treaptă.
public struct WatchPace: Sendable, Equatable {
    public struct Step: Sendable, Equatable { public let fps: Int, tier: Int, name: String }
    public static let steps = [Step(fps: 60, tier: 0, name: "Maximă"), Step(fps: 60, tier: 1, name: "Înaltă"), Step(fps: 60, tier: 2, name: "Medie"), Step(fps: 30, tier: 1, name: "30 de cadre")]
    /// Economia de baterie pornește direct de la 30 de cadre, cu toate efectele.
    public static let saver = Step(fps: 30, tier: 0, name: "Economie")
    public private(set) var grade: Int, saving: Bool
    public var step: Step { saving ? Self.saver : Self.steps[grade] }
    // măsurătorile sesiunii
    public private(set) var frames = 0, total = 0.0, worst = 0.0, slow = 0
    private var n = 0, late = 0, wait = 0
    public init(grade: Int = 0, saving: Bool = false) { self.grade = max(0, min(Self.steps.count - 1, grade)); self.saving = saving; wait = 45 }

    public var fps: Double { total > 0 ? Double(frames) / total : 0 }
    /// Un cadru desenat după `dt` secunde. Întoarce `true` când treapta s-a schimbat.
    public mutating func frame(_ dt: Double) -> Bool {
        guard dt > 0, dt < 1 else { return false } // pauză, nu sacadare
        if wait > 0 { wait -= 1; return false } // primele cadre încarcă shadere și imagini
        let goal = 1 / Double(step.fps); frames += 1; total += dt; worst = max(worst, dt); if dt > goal * 1.5 { slow += 1 }
        n += 1; if dt > goal * 1.35 { late += 1 }
        guard n >= step.fps * 2 else { return false }
        let bad = late * 4 > n; n = 0; late = 0
        guard bad, !saving, grade < Self.steps.count - 1 else { return false }
        grade += 1; wait = 20; return true
    }
}
