import Foundation

/// Ce alege jucătorul pe ceas.
public enum WatchLook: String, Codable, CaseIterable, Sendable {
    /// 60 de cadre pe secundă, cu cât încape în ele.
    case performance
    /// 30 de cadre: fiecare are timp dublu, deci primește umbre vii, reflexii, ceață cu volum și lumină pe marginile personajelor.
    case quality
    /// 30 de cadre și efecte puține, pentru baterie.
    case saver
    public var name: String { switch self { case .performance: "Performanță"; case .quality: "Calitate"; case .saver: "Economie" } }
    public var next: WatchLook { let a = Self.allCases; return a[(a.firstIndex(of: self)! + 1) % a.count] }
}
/// Ritmul ceasului. Dacă ceasul nu ține pasul, întâi scad efectele, abia la urmă cadrele.
/// Avertizările nu se schimbă la nicio treaptă.
public struct WatchPace: Sendable, Equatable {
    /// `tier`: -1 = tot ce poate ceasul (doar la 30 de cadre), 0 = maximul pentru 60, 1 și 2 = mai puține efecte.
    public struct Step: Sendable, Equatable { public let fps: Int, tier: Int, name: String }
    public static func steps(_ l: WatchLook) -> [Step] {
        switch l {
        case .performance: [Step(fps: 60, tier: 0, name: "Maximă"), Step(fps: 60, tier: 1, name: "Înaltă"), Step(fps: 60, tier: 2, name: "Medie"), Step(fps: 30, tier: 1, name: "30 de cadre")]
        case .quality: [Step(fps: 30, tier: -1, name: "Tot ce poate"), Step(fps: 30, tier: 0, name: "Maximă"), Step(fps: 30, tier: 1, name: "Înaltă")]
        case .saver: [Step(fps: 30, tier: 1, name: "Economie")]
        }
    }
    public let look: WatchLook
    public private(set) var grade: Int
    public var step: Step { Self.steps(look)[grade] }
    // măsurătorile sesiunii
    public private(set) var frames = 0, total = 0.0, worst = 0.0, slow = 0
    /// Cadrele din ultima jumătate de secundă, pentru „Arată FPS”.
    public private(set) var now = 0
    private var n = 0, late = 0, wait = 0, calm = 0, patience = 15, part = 0.0, parts = 0
    /// Capturile țin treapta lor, oricât de încet ar fi simulatorul.
    public var hold = false
    public init(_ l: WatchLook = .performance, grade: Int = 0) { look = l; self.grade = max(0, min(Self.steps(l).count - 1, grade)); wait = 45 }
    /// O luptă nouă: aceeași treaptă și aceeași prudență, măsurători de la zero. Alt mod pornește de la treapta lui de sus.
    public func next(_ l: WatchLook) -> WatchPace { guard l == look else { return WatchPace(l) }; var p = WatchPace(l, grade: grade); p.patience = patience; p.hold = hold; return p }

    public var fps: Double { total > 0 ? Double(frames) / total : 0 }
    /// Un cadru desenat după `dt` secunde. Întoarce `true` când treapta s-a schimbat.
    public mutating func frame(_ dt: Double) -> Bool {
        guard dt > 0, dt < 1 else { return false } // pauză, nu sacadare
        part += dt; parts += 1; if part >= 0.5 { now = Int((Double(parts) / part).rounded()); part = 0; parts = 0 }
        if wait > 0 { wait -= 1; return false } // primele cadre încarcă shadere și imagini
        let goal = 1 / Double(step.fps); frames += 1; total += dt; worst = max(worst, dt); if dt > goal * 1.5 { slow += 1 }
        n += 1; if dt > goal * 1.35 { late += 1 }
        guard !hold, n >= step.fps * 2 else { return false }
        let bad = late * 4 > n, good = late * 20 < n; n = 0; late = 0; calm = good ? calm + 1 : 0
        // după o vreme lină încearcă iar treapta de sus; dacă nu ține, așteaptă de două ori mai mult
        if grade > 0, calm >= patience { grade -= 1; calm = 0; wait = 20; return true }
        guard bad, grade < Self.steps(look).count - 1 else { return false }
        grade += 1; wait = 20; patience = min(240, patience * 2); return true
    }
}
