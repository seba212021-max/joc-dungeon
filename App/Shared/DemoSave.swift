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
        if ["misiuni", "adanc", "harta"].contains(scene) { // la jumătatea drumului: șapte zone, câteva etaje din Adânc
            s.xp = Formula.totalXP(toReach: 21) + 400; s.bestPower = 17; s.depthRecord = 23
            for (k, z) in GameData.shared.zones.prefix(7).enumerated() { s.completed["\(z.id)-scanteie-\(max(1, 6 - k))"] = 1; s.everCleared.insert(z.id) }
        }
        if scene == "mitic" || scene == "rune" { // două piese din același set, una Mitică, și o combinație descoperită
            let g = GameData.shared.sets.first { $0.items.contains("sabia") } ?? GameData.shared.sets[0]
            for (k, id) in g.items.prefix(2).enumerated() { let x = GameData.shared.item(id)!, mythic = x.mythicFX != nil
                let r = GameData.shared.runes.filter { $0.slots.contains(x.slot) }, pick = ["arsura", "ger", "jertfa"].filter { n in r.contains { $0.id == n } } + r.prefix(3).map(\.id)
                s.apply(Reward.item(Item(id: "demo\(k)", def: id, rarity: mythic ? .mitic : .unic, power: 14, slots: pick.prefix(3).map { RuneSlot(options: [$0]) })))
                for (n, o) in pick.prefix(3).enumerated() { s.investRune(item: "demo\(k)", slot: n, rune: o) }; s.equip("demo\(k)")
            }
            s.combos = Set(GameData.shared.combos.prefix(6).map(\.id))
        }
        if scene.hasPrefix("codex") { // o colecție începută: destule forme pline, destule siluete
            let d = GameData.shared
            for (k, i) in d.items.enumerated() where !i.isSecret && k % 5 != 3 { s.codex.insert(i.id); if k % 3 == 0 { s.codex.insert(i.id + "!unic") }; if k % 7 == 0, i.mythicFX != nil { s.codex.insert(i.id + "!mitic") } }
            for (k, r) in d.relics.enumerated() where k % 3 != 1 { s.apply(Reward.relic(r.id)) }
            s.combos = Set(d.combos.prefix(6).map(\.id)); for x in d.secrets.items.prefix(4) { s.secrets.insert(x.id); s.codex.insert(x.id); s.codex.insert(x.id + "!unic") }
        }
        s.refreshMerchant(seed: 5)
        return s
    }
}
