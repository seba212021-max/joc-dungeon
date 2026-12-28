import SwiftUI
import VatraCore

/// Cifrele unui obiect, comparate cu ce e echipat.
struct ItemInfo: View {
    @EnvironmentObject var game: Game
    var item: Item
    var body: some View {
        let d = item.definition(), s = game.save.loadout, now = HeroStats(s), next = HeroStats(with(s))
        VStack(alignment: .leading, spacing: 7) {
            VStack(alignment: .leading, spacing: 1) {
                Text(item.name()).font(.chunky(19, .black)).foregroundStyle(item.rarity.color)
                Text("\(item.rarity.name), putere \(item.power)").font(.chunky(13, .semibold)).foregroundStyle(.white.opacity(0.7))
            }
            HStack(spacing: 16) {
                switch d.slot {
                case .melee: stat("Daune", next.meleeDamage, now.meleeDamage); stat("Lovituri/s", next.meleeRate, now.meleeRate, "%.1f"); stat("Rază", d.range ?? 0, s.melee.definition().range ?? 0, "%.1f")
                case .ranged: stat("Daune", next.rangedDamage, now.rangedDamage); stat("Trageri/s", next.rangedRate, now.rangedRate, "%.1f"); if (d.count ?? 1) > 1 { stat("Săgeți", Double(d.count ?? 1), Double(d.count ?? 1)) }
                case .armor: stat("Viață", next.maxHP, now.maxHP); stat("Protecție", next.reduction * 100, now.reduction * 100, "%.0f%%")
                }
            }
            Text(d.desc).font(.chunky(13, .medium)).foregroundStyle(.white.opacity(0.75)).fixedSize(horizontal: false, vertical: true)
            ForEach((d.fx ?? [:]).sorted { $0.key.rawValue < $1.key.rawValue }, id: \.key) { line($0.key.describe($0.value), .sky) }
            if item.rarity == .unic { ForEach(d.uniqueFX.sorted { $0.key.rawValue < $1.key.rawValue }, id: \.key) { line($0.key.describe($0.value), Rarity.unic.color) } }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    private func with(_ l: Loadout) -> Loadout { var l = l; switch item.definition().slot { case .melee: l.melee = item; case .ranged: l.ranged = item; case .armor: l.armor = item }; return l }
    private func line(_ t: String, _ c: Color) -> some View { HStack(alignment: .firstTextBaseline, spacing: 6) { Rectangle().fill(c).frame(width: 6, height: 6).rotationEffect(.degrees(45)); Text(t).font(.chunky(13)).foregroundStyle(c).fixedSize(horizontal: false, vertical: true) } }
    private func stat(_ n: String, _ v: Double, _ old: Double, _ f: String = "%.0f") -> some View {
        let up = v > old + 0.04, down = v < old - 0.04
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 3) { Text(String(format: f, v)).font(.chunky(18, .black)); if up || down { Image(systemName: up ? "arrow.up" : "arrow.down").font(.system(size: 11, weight: .black)) } }.foregroundStyle(up ? Color.leaf : down ? .blood : .white)
            Text(n).font(.chunky(11, .semibold)).foregroundStyle(.white.opacity(0.6))
        }
    }
}

struct InventoryView: View {
    enum Tab: String, CaseIterable { case all = "Toate", melee = "Arme", ranged = "Arcuri", armor = "Armuri", relics = "Relicve" }
    @EnvironmentObject var game: Game
    var smith: Bool
    @State private var tab = Tab.all
    @State private var pick: String?
    @State private var relic: String?
    @State private var confirm: String?
    /// Pe telefoane înguste coloana cu eroul dispare, ca obiectele să rămână mari.
    private var narrow: Bool { UIScreen.main.bounds.width < 740 }
    var body: some View {
        let s = game.save, list = items, sel = list.first { $0.id == pick } ?? list.first
        VStack(spacing: 8) {
            PanelHeader(title: smith ? "Fierar" : "Inventar")
            HStack(alignment: .top, spacing: 10) {
                if !smith && !narrow { hero.frame(width: 172) }
                VStack(spacing: 8) {
                    HStack(spacing: 5) {
                        ForEach(Tab.allCases.filter { !smith || $0 != .relics }, id: \.self) { t in
                            Button { tab = t; confirm = nil } label: { Text(t.rawValue).font(.chunky(13)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(tab == t ? Color.ink : .white).frame(maxWidth: .infinity, minHeight: 36).background(RoundedRectangle(cornerRadius: 6).fill(tab == t ? Color.ember : Color.ink)) }.buttonStyle(.plain)
                        }
                    }
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 58), spacing: 7)], spacing: 7) {
                            if tab == .relics { ForEach(GameData.shared.relics) { r in let own = s.relics.contains(r.id); Button { relic = r.id } label: { RelicCell(id: r.id, size: 58, selected: relicSel == r.id, badge: s.relicSlots.firstIndex(of: r.id).map { "\($0 + 1)" }).saturation(own ? 1 : 0).opacity(own ? 1 : 0.35) }.buttonStyle(.plain) } }
                            else { ForEach(list) { i in Button { pick = i.id; confirm = nil; if i.isNew { game.edit { $0.markSeen(i.id) } } } label: { ItemCell(item: i, selected: sel?.id == i.id, equipped: s.isEquipped(i)) }.buttonStyle(.plain) } }
                        }.padding(3)
                    }
                }.frame(maxWidth: .infinity).slab(9)
                Group { if tab == .relics { relicDetail } else if let sel { detail(sel) } else { Text("Nimic aici încă.").font(.chunky(14)) } }.frame(width: narrow ? 270 : 292).slab(10)
            }
        }.padding(.vertical, 10).foregroundStyle(.white)
    }
    private var items: [Item] {
        let s = game.save
        return s.inventory.filter { tab == .all || $0.definition().slot.rawValue == "\(tab)" }.sorted { a, b in
            let ea = s.isEquipped(a), eb = s.isEquipped(b)
            if ea != eb { return ea }
            if a.power != b.power { return a.power > b.power }
            return a.rarity != b.rarity ? a.rarity > b.rarity : a.id < b.id
        }
    }
    private var relicSel: String { relic ?? game.save.relicSlots.compactMap { $0 }.first ?? "corn" }
    private var hero: some View {
        let s = game.save, l = s.loadout
        return VStack(spacing: 7) {
            Image(uiImage: IconCache.hero(l)).resizable().scaledToFit().frame(maxHeight: .infinity)
                .overlay(alignment: .topLeading) { VStack(alignment: .leading, spacing: 1) { Text("Nivel \(s.level)").font(.chunky(15)).foregroundStyle(Color.ember); Text("Putere \(Int(l.power.rounded()))").font(.chunky(12, .semibold)) } }
            HStack(spacing: 5) { ForEach([l.melee, l.ranged, l.armor]) { i in Button { tab = .all; pick = i.id } label: { ItemCell(item: i, size: 47) }.buttonStyle(.plain) } }
            HStack(spacing: 5) { ForEach(0..<3) { k in Button { tab = .relics; relic = s.relicSlots[k] ?? relic } label: { RelicCell(id: s.relicSlots[k], size: 47) }.buttonStyle(.plain) } }
            HStack(spacing: 4) { Image(systemName: "diamond.fill").font(.caption2).foregroundStyle(Color.ember); Text("Puncte de rune: \(s.runePointsFree)").font(.chunky(12)) }
        }.slab(9)
    }
    // MARK: Detalii
    @ViewBuilder private func detail(_ i: Item) -> some View {
        let s = game.save, eq = s.isEquipped(i)
        VStack(alignment: .leading, spacing: 8) {
            ScrollView {
                VStack(alignment: .leading, spacing: 9) {
                    ItemInfo(item: i)
                    if smith && !i.slots.isEmpty { Text("Puncte de rune în obiect: \(i.investedPoints())").font(.chunky(13)).foregroundStyle(Color.ember) }
                    if !smith { RuneEditor(item: i) }
                }
            }
            if smith {
                Button { game.edit { $0.upgrade(i.id) }; game.sound.play(.upgrade) } label: { HStack { Text(i.power >= s.upgradeCap ? "Putere maximă acum" : "Întărește la \(i.power + 1)"); if i.power < s.upgradeCap { Text("\(SaveGame.upgradeCost(i))") } } }.buttonStyle(BlockButton(wide: true)).disabled(!s.canUpgrade(i))
            } else {
                // un singur rând de butoane, ca să rămână loc pentru rune
                HStack(spacing: 8) {
                    if eq { Label("Echipat", systemImage: "checkmark").font(.chunky(14)).foregroundStyle(Color.leaf).frame(maxWidth: .infinity, minHeight: 30) } else {
                        if confirm != i.id { Button("Echipează") { game.edit { $0.equip(i.id) }; game.sound.play(.item) }.buttonStyle(BlockButton(wide: true)) }
                        if game.sim.mode == .camp { recycle(i) }
                    }
                }
            }
            if smith { if eq { Text("Echipat, nu se poate recicla").font(.chunky(13)).foregroundStyle(.white.opacity(0.6)).frame(maxWidth: .infinity, minHeight: 30) } else { recycle(i) } }
        }.padding(.bottom, 4)
    }
    private func recycle(_ i: Item) -> some View {
        let v = SaveGame.recycleValue(i), sure = confirm == i.id
        return Button { if sure { game.edit { $0.recycle(i.id) }; game.sound.play(.recycle); pick = nil; confirm = nil } else { confirm = i.id } } label: { HStack(spacing: 6) { Text(sure ? "Sigur reciclezi?" : "Reciclează"); CoinLabel(v, size: 13) } }
            .buttonStyle(BlockButton(color: sure ? .blood : .edge, dark: false, wide: true)).accessibilityLabel("Reciclează pentru \(Ro.count(v, "monedă", "monede"))")
    }
    @ViewBuilder private var relicDetail: some View {
        let id = relicSel, s = game.save, own = s.relics.contains(id)
        if let r = GameData.shared.relic(id) {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 10) { Image(uiImage: IconCache.relic(id)).resizable().scaledToFit().frame(width: 64, height: 64); Text(r.name).font(.chunky(19, .black)).foregroundStyle(Color(red: 0.8, green: 0.62, blue: 1)) }
                Text(r.desc).font(.chunky(14, .semibold)).fixedSize(horizontal: false, vertical: true)
                Text("Revine în \(Ro.count(Int(r.cooldown), "secundă", "secunde"))").font(.chunky(13)).foregroundStyle(.white.opacity(0.7))
                Text(r.essence > 0 ? "Consumă \(Int(r.essence)) esență" : "Nu consumă esență").font(.chunky(13)).foregroundStyle(r.essence > 0 ? Color.sky : .white.opacity(0.7))
                Spacer()
                if own {
                    Text("Pune în locul").font(.chunky(13))
                    HStack(spacing: 8) { ForEach(0..<3) { k in let on = s.relicSlots[k] == id; Button { game.edit { $0.setRelic(on ? nil : id, slot: k) }; game.sound.play(.rune) } label: { Text("\(k + 1)") }.buttonStyle(BlockButton(color: on ? .leaf : .edge, dark: on, wide: true)) } }.padding(.bottom, 4)
                } else { Text("Încă negăsită. Caută la boși, în secrete și la negustor.").font(.chunky(13, .semibold)).foregroundStyle(Color.gold) }
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

/// Ce rune se pot alege pe un obiect încă necumpărat.
struct RunePreview: View {
    var item: Item
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(item.slots.isEmpty ? "Fără locuri de rune" : "Rune posibile").font(.chunky(14)).foregroundStyle(item.slots.isEmpty ? .white.opacity(0.5) : Color.ember)
            ForEach(0..<item.slots.count, id: \.self) { k in
                HStack(spacing: 10) { ForEach(item.slots[k].options, id: \.self) { o in if let r = GameData.shared.rune(o) { HStack(spacing: 4) { Image(uiImage: IconCache.rune(o)).resizable().interpolation(.none).frame(width: 22, height: 22); Text(r.name).font(.chunky(12)).lineLimit(1).minimumScaleFactor(0.7) } } } }
            }
        }
    }
}

/// Cele până la trei locuri de rune ale unui obiect.
struct RuneEditor: View {
    @EnvironmentObject var game: Game
    var item: Item
    var body: some View {
        if item.slots.isEmpty { Text("Fără locuri de rune").font(.chunky(12, .medium)).foregroundStyle(.white.opacity(0.5)) } else {
            VStack(alignment: .leading, spacing: 8) {
                HStack { Text("Rune").font(.chunky(15)).foregroundStyle(Color.ember); Spacer(); Text("Puncte libere: \(game.save.runePointsFree)").font(.chunky(12)).foregroundStyle(.white.opacity(0.7)) }
                ForEach(0..<item.slots.count, id: \.self) { slot($0) }
                if item.investedPoints() > 0 { Button("Ia punctele înapoi") { game.edit { $0.resetRunes(item: item.id) }; game.sound.play(.recycle) }.font(.chunky(13)).foregroundStyle(Color.sky).frame(minHeight: 36) }
            }
        }
    }
    @ViewBuilder private func slot(_ k: Int) -> some View {
        let s = item.slots[k]
        VStack(alignment: .leading, spacing: 5) {
            ForEach(s.options, id: \.self) { o in
                if let r = GameData.shared.rune(o) {
                    let on = s.chosen == o && s.tier > 0, locked = s.tier > 0 && !on, tier = on ? s.tier : 0, cost = r.cost * (tier + 1), full = tier >= r.values.count
                    Button { let free = game.save.runePointsFree; game.edit { $0.investRune(item: item.id, slot: k, rune: o) }; game.sound.play(game.save.runePointsFree < free ? .rune : .denied) } label: {
                        HStack(spacing: 8) {
                            Image(uiImage: IconCache.rune(o)).resizable().interpolation(.none).frame(width: 34, height: 34)
                            VStack(alignment: .leading, spacing: 1) {
                                HStack(spacing: 4) { Text(r.name).font(.chunky(13)); ForEach(0..<r.values.count, id: \.self) { Rectangle().fill($0 < tier ? Color.ember : .white.opacity(0.25)).frame(width: 6, height: 6).rotationEffect(.degrees(45)) } }
                                Text(r.text(tier: max(1, tier))).font(.chunky(11, .medium)).foregroundStyle(.white.opacity(0.75)).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                            if !full && !locked { Text("\(cost)").font(.chunky(13, .black)).foregroundStyle(game.save.runePointsFree >= cost ? Color.ink : .white.opacity(0.6)).frame(width: 25, height: 25).background(Circle().fill(game.save.runePointsFree >= cost ? Color.ember : .white.opacity(0.15))) }
                        }.padding(5).background(RoundedRectangle(cornerRadius: 7).fill(on ? Color.ember.opacity(0.2) : Color.ink))
                    }.buttonStyle(.plain).disabled(locked || full).opacity(locked ? 0.4 : 1)
                }
            }
        }.padding(5).overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.edge, lineWidth: 1.5))
    }
}
