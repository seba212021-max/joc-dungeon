import Foundation
import VatraCore

/// Progres fictiv pentru capturi, ținut separat de salvarea reală.
enum DemoSave {
    static func make(_ scene: String = "") -> SaveGame {
        var s = SaveGame(); s.tutorialDone = true; s.xp = Formula.totalXP(toReach: 14) + 700; s.coins = 860; s.missionsDone = 6; s.bestPower = 13
        var l = LootRoller(power: 9, rarity: [.comun: 0.4, .rar: 0.4, .unic: 0.2], seed: 77)
        for k in 0..<17 { s.inventory.append(l.item(slot: Slot.allCases[k % 3])) }
        for sl in Slot.allCases { if let b = s.inventory.filter({ $0.definition().slot == sl }).max(by: { ($0.rarity, $0.slots.count) < ($1.rarity, $1.slots.count) }) { s.equip(b.id, at: 1) } }
        for r in ["toiag", "samanta", "clopot", "felinar", "gheara"] { s.apply(Reward.relic(r)) }
        for i in s.inventory where s.isEquipped(i) { for (k, x) in i.slots.enumerated() { if let r = x.options.first { s.investRune(item: i.id, slot: k, rune: r); s.investRune(item: i.id, slot: k, rune: r) } } }
        for z in ["galerii", "cisterne", "ocna"] { s.completed["\(z)-scanteie-2"] = 1; s.everCleared.insert(z) }
        if scene == "arbore" || scene.hasPrefix("renastere") || scene == "viata" { // o carieră lungă, gata de încă o renaștere
            s.rebirths = 2; s.ashEarned = 46; s.xp = Formula.totalXP(toReach: 33) + 900; s.coins = 14_250; s.bestPower = 24
            for z in GameData.shared.zones { for k in ["scanteie", "flacara"] { s.completed["\(z.id)-\(k)-4"] = 1 }; s.everCleared.insert(z.id) }
            for id in ["taisul", "taisul", "taisul", "ritm", "ritm", "ochi_rece", "coarda", "crestatura", "coaja", "coaja", "coaja", "piatra", "gura_calda", "alambic", "buzunar", "ochi_aur", "ochi_aur"] { s.investAsh(id) }
        }
        s.refreshMerchant(seed: 5)
        return s
    }
}
