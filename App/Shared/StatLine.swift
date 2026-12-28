import Foundation
import VatraCore

extension Loadout {
    func replacing(_ i: Item) -> Loadout { var l = self; switch i.definition().slot { case .melee: l.melee = i; case .ranged: l.ranged = i; case .armor: l.armor = i }; return l }
}
/// O cifră a obiectului, înainte și după.
struct StatLine: Identifiable {
    var name: String, old: Double, new: Double, format = "%.0f"
    var id: String { name }
    static func compare(_ i: Item, from a: Loadout, to b: Loadout) -> [StatLine] {
        let x = HeroStats(a), y = HeroStats(b), slot = i.definition().slot
        switch slot {
        case .melee: return [StatLine(name: "Daune", old: x.meleeDamage, new: y.meleeDamage), StatLine(name: "Lovituri pe secundă", old: x.meleeRate, new: y.meleeRate, format: "%.1f"), StatLine(name: "Rază", old: a.melee.definition().range ?? 0, new: b.melee.definition().range ?? 0, format: "%.1f")]
        case .ranged: return [StatLine(name: "Daune", old: x.rangedDamage, new: y.rangedDamage), StatLine(name: "Trageri pe secundă", old: x.rangedRate, new: y.rangedRate, format: "%.1f"), StatLine(name: "Săgeți deodată", old: Double(a.ranged.definition().count ?? 1), new: Double(b.ranged.definition().count ?? 1))]
        case .armor: return [StatLine(name: "Viață", old: x.maxHP, new: y.maxHP), StatLine(name: "Protecție", old: x.reduction * 100, new: y.reduction * 100, format: "%.0f%%")]
        }
    }
}
