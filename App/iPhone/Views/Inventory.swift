import SwiftUI
import VatraCore
import VatraVoxel

/// Rând „înainte → după”. Săgeata spune direcția și fără culoare.
struct StatRow: View {
    var line: StatLine
    var body: some View {
        let up = line.new > line.old + 0.04, down = line.new < line.old - 0.04, c: Color = up ? .leaf : down ? .blood : .white
        HStack(spacing: 5) {
            Text(line.name).font(.chunky(12, .semibold)).foregroundStyle(.white.opacity(0.75)).lineLimit(1).minimumScaleFactor(0.75)
            Spacer(minLength: 2)
            if up || down { Text(String(format: line.format, line.old)).font(.chunky(13)).foregroundStyle(.white.opacity(0.6)); Symbol(up ? "sus" : "jos", 15) }
            Text(String(format: line.format, line.new)).font(.chunky(16, .black)).foregroundStyle(c).contentTransition(.numericText())
        }.monospacedDigit().frame(minHeight: 21).accessibilityElement(children: .combine)
    }
}
struct ItemTitle: View {
    var item: Item
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(item.name()).font(.carved(18)).foregroundStyle(item.rarity.color).lineLimit(2).minimumScaleFactor(0.75).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 5) {
                ForEach(0..<item.rarity.pips, id: \.self) { _ in Rectangle().fill(item.rarity.color).frame(width: 6, height: 6).rotationEffect(.degrees(45)) }
                Text("\(item.rarity.name), putere \(item.power)").font(.chunky(12, .semibold)).foregroundStyle(.white.opacity(0.7)).lineLimit(1).minimumScaleFactor(0.8)
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}
/// Cifrele, descrierea și efectele unui obiect, comparate cu ce e echipat.
struct ItemInfo: View {
    @EnvironmentObject var game: Game
    var item: Item, stats = true
    var body: some View {
        let d = item.definition(), s = game.save.loadout
        VStack(alignment: .leading, spacing: 6) {
            if stats { VStack(spacing: 1) { ForEach(StatLine.compare(item, from: s, to: s.replacing(item))) { StatRow(line: $0) } }.framed(.inset, h: 9, v: 5) }
            Text(d.desc).font(.chunky(12, .medium)).foregroundStyle(.white.opacity(0.8)).fixedSize(horizontal: false, vertical: true)
            ForEach((d.fx ?? [:]).sorted { $0.key.rawValue < $1.key.rawValue }, id: \.key) { line($0.key.describe($0.value), .sky) }
            if item.rarity >= .unic { Text(item.flavor()).font(.chunky(12, .semibold)).foregroundStyle(item.rarity.color).fixedSize(horizontal: false, vertical: true) }
            if item.rarity == .mitic, let f = d.mythicFX { ForEach(f.sorted { $0.key.rawValue < $1.key.rawValue }, id: \.key) { line($0.key.describe($0.value), Rarity.mitic.color) } }
            if item.rarity >= .unic { ForEach(d.uniqueFX.sorted { $0.key.rawValue < $1.key.rawValue }, id: \.key) { line($0.key.describe($0.value), Rarity.unic.color) } }
            ForEach(GameData.shared.sets.filter { $0.items.contains(item.def) }) { gearSet($0, s.replacing(item)) }
            if let f = item.full { line("Adormit: își recâștigă puterea \(f) pe măsură ce găsești obiecte mai bune.", .gold) }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    /// Setul din care face parte obiectul: piesele, apoi cele două bonusuri, aprinse când sunt active.
    private func gearSet(_ g: SetDef, _ l: Loadout) -> some View {
        let worn = Set([l.melee.def, l.ranged.def, l.armor.def]), n = g.items.filter(worn.contains).count
        func fx(_ m: FXMap) -> String { m.sorted { $0.key.rawValue < $1.key.rawValue }.map { $0.key.describe($0.value) }.joined(separator: ", ") }
        return VStack(alignment: .leading, spacing: 3) {
            Text("\(g.name): \(n) din 3").font(.chunky(12)).foregroundStyle(Color.leaf)
            ForEach(g.items, id: \.self) { id in let on = worn.contains(id); HStack(spacing: 4) { Symbol(on ? "bifa" : "lacat", 13).opacity(on ? 1 : 0.5); Text(GameData.shared.item(id)?.name ?? id).font(.chunky(11, .medium)).foregroundStyle(.white.opacity(on ? 0.95 : 0.55)) } }
            Text("2 piese: \(fx(g.two))").font(.chunky(11, .semibold)).foregroundStyle(n > 1 ? Color.leaf : .white.opacity(0.55)).fixedSize(horizontal: false, vertical: true)
            Text("3 piese: \(fx(g.three))").font(.chunky(11, .semibold)).foregroundStyle(n > 2 ? Color.leaf : .white.opacity(0.55)).fixedSize(horizontal: false, vertical: true)
        }.frame(maxWidth: .infinity, alignment: .leading).framed(.inset, h: 9, v: 6)
    }
    private func line(_ t: String, _ c: Color) -> some View { HStack(alignment: .firstTextBaseline, spacing: 6) { Rectangle().fill(c).frame(width: 6, height: 6).rotationEffect(.degrees(45)); Text(t).font(.chunky(12)).foregroundStyle(c).fixedSize(horizontal: false, vertical: true) } }
}

struct InventoryView: View {
    enum Tab: String, CaseIterable { case all = "Toate", melee = "Arme", ranged = "Arcuri", armor = "Armuri", relics = "Relicve" }
    @EnvironmentObject var game: Game
    var smith: Bool
    @State private var tab = Tab.all
    @State private var pick: String?
    @State private var relic: String?
    @State private var confirm: String?
    @State private var runes = false
    var body: some View {
        let list = items, sel = self.sel
        VStack(spacing: 8) {
            PanelHeader(title: smith ? "Fierar" : "Inventar")
            HStack(alignment: .top, spacing: 10) {
                stage.frame(width: Game.stageWidth(smith ? .smith : .hero))
                VStack(spacing: 6) {
                    HStack(spacing: 2) { ForEach(Tab.allCases.filter { !smith || $0 != .relics }, id: \.self) { t in tabButton(t) } }
                    // înălțimea se rotunjește la rânduri întregi: nicio celulă tăiată la jumătate
                    GeometryReader { g in
                        let cols = max(1, Int((g.size.width + 2) / 62)), n = tab == .relics ? GameData.shared.relics.count : list.count, rows = max(1, Int((g.size.height - 20) / 64)), more = (n + cols - 1) / cols > rows
                        VStack(spacing: 2) {
                            ScrollView {
                                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: cols), spacing: 6) {
                                    if tab == .relics { ForEach(GameData.shared.relics) { relicCell($0.id) } }
                                    else { ForEach(list) { i in Button { choose(i) } label: { ItemCell(item: i, selected: sel?.id == i.id, equipped: game.save.isEquipped(i)) }.buttonStyle(CellButton()) } }
                                }.padding(.top, 4).padding(.bottom, 2)
                            }.scrollIndicators(.hidden).frame(height: CGFloat(rows) * 64 + 2)
                            if more { HStack(spacing: 4) { Symbol("jos", 13); Text("Încă \(n - rows * cols)").font(.chunky(11)) }.opacity(0.75).frame(height: 14).accessibilityHidden(true) }
                        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    }
                }.frame(maxWidth: .infinity).padding(.top, 7).padding(.horizontal, 6).padding(.bottom, 5).background(ArtFrame(.card))
                Group { if tab == .relics { relicDetail } else if let sel { detail(sel) } else { Text("Nimic aici încă.").font(.chunky(14)).frame(maxHeight: .infinity) } }
                    .frame(width: Style.wide ? 240 : 212).slab(10)
            }
        }.padding(.vertical, 10).foregroundStyle(.white)
            .onAppear { if game.demo == "rune" { runes = true }; game.present(smith ? sel : nil) }.onChange(of: smith ? sel?.id : nil) { game.present(smith ? sel : nil) }.onChange(of: game.save.loadout) { game.present(smith ? sel : nil) }
    }
    private var sel: Item? { let l = items; return l.first { $0.id == pick } ?? l.first }
    /// Taburi cu simbol, ca să încapă toate la 44 pt; numele se citește cu VoiceOver.
    private func tabButton(_ t: Tab) -> some View {
        let s = switch t { case .all: "tolba"; case .melee: "sabie"; case .ranged: "arc"; case .armor: "armura"; case .relics: "stea" }
        return Button { tab = t; confirm = nil } label: { Symbol(s, tab == t ? 28 : 24).opacity(tab == t ? 1 : 0.7).frame(maxWidth: .infinity, minHeight: 44).background(ArtFrame(tab == t ? .tabOn : .tab)).contentShape(Rectangle()) }
            .buttonStyle(CellButton()).accessibilityLabel(t.rawValue).accessibilityAddTraits(tab == t ? [.isSelected] : [])
    }
    private func choose(_ i: Item) { pick = i.id; confirm = nil; if i.isNew { game.edit { $0.markSeen(i.id) } } }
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
    private func relicCell(_ id: String) -> some View {
        let own = game.save.relics.contains(id)
        return Button { relic = id } label: { RelicCell(id: id, size: 58, selected: relicSel == id, badge: game.save.relicSlots.firstIndex(of: id).map { "\($0 + 1)" }).saturation(own ? 1 : 0).opacity(own ? 1 : 0.4).overlay(alignment: .bottomTrailing) { if !own { Symbol("lacat", 20).padding(3) } } }.buttonStyle(CellButton())
    }
    // MARK: Scena din stânga
    @ViewBuilder private var stage: some View {
        let s = game.save, l = s.loadout
        if smith { HeroStage().overlay(alignment: .topLeading) { Text("Putere maximă acum: \(s.upgradeCap)").font(.chunky(12)).lineLimit(1).minimumScaleFactor(0.8).framed(.plate, h: 11, v: 6) } } else {
            let k: CGFloat = Style.wide ? 50 : 44, gear = [l.melee, l.ranged, l.armor]
            HeroStage()
                .overlay(alignment: .topLeading) {
                    HStack(spacing: 5) { Disc(radius: 21).overlay(Text("\(s.level)").font(.carved(15))); VStack(alignment: .leading, spacing: 0) { Text("Putere").font(.chunky(11, .semibold)).foregroundStyle(.white.opacity(0.85)); Text("\(Int(l.power.rounded()))").font(.chunky(17, .black)).foregroundStyle(Color.ember) } }
                        .shadow(color: .black, radius: 2).accessibilityElement(children: .ignore).accessibilityLabel("Nivel \(s.level), putere \(Int(l.power.rounded()))")
                }
                .overlay(alignment: .bottomLeading) { VStack(spacing: 5) { ForEach(gear) { i in Button { tab = .all; choose(i) } label: { ItemCell(item: i, size: k) }.buttonStyle(CellButton()) } } }
                .overlay(alignment: .bottomTrailing) { VStack(spacing: 5) { ForEach(0..<3) { n in Button { tab = .relics; relic = s.relicSlots[n] ?? relic } label: { RelicCell(id: s.relicSlots[n], size: k) }.buttonStyle(CellButton()).accessibilityLabel("Relicva \(n + 1)") } } }
        }
    }
    // MARK: Detalii
    @ViewBuilder private func detail(_ i: Item) -> some View {
        let s = game.save, eq = s.isEquipped(i)
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                ItemTitle(item: i)
                if !smith && !i.slots.isEmpty {
                    Button { runes.toggle() } label: { HStack(spacing: 2) { Symbol("putere", 18); Text("Rune").font(.chunky(12)) }.padding(.horizontal, 8).frame(minHeight: 44).background(ArtFrame(runes ? .tabOn : .tab)).contentShape(Rectangle()) }.buttonStyle(CellButton())
                        .overlay(alignment: .topTrailing) { if !runes && s.runePointsFree > 0 { Rectangle().fill(Color.gold).frame(width: 8, height: 8).overlay(Rectangle().stroke(Color.ink, lineWidth: 1.5)).rotationEffect(.degrees(45)) } }
                }
            }
            if runes && !smith && !i.slots.isEmpty { RuneEditor(item: i).id(i.id).frame(maxHeight: .infinity, alignment: .top) }
            else if smith { smithBody(i) }
            else { ScrollView { VStack(alignment: .leading, spacing: 9) { ItemInfo(item: i); WornRunes(item: i) }.padding(.top, 2).padding(.bottom, 12) }.softEdges(12) }
            if smith {
                let full = i.power >= s.upgradeCap, poor = !full && s.coins < s.upgradeCost(of: i)
                Button { game.forge(i.id) } label: { HStack(spacing: 6) { if !full && !poor { Symbol("ciocan", 22) }; Text(full ? "Putere maximă acum" : poor ? "Nu ai destule monede" : "Întărește") } }.buttonStyle(BlockButton(wide: true)).disabled(!s.canUpgrade(i))
                if !eq { recycle(i) }
            } else {
                HStack(spacing: 7) {
                    if eq { HStack(spacing: 5) { Symbol("bifa", 20); Text("Echipat") }.font(.chunky(14)).foregroundStyle(Color.leaf).frame(maxWidth: .infinity, minHeight: 44) } else {
                        if confirm != i.id { Button("Echipează") { game.edit { $0.equip(i.id) }; game.sound.play(.item) }.buttonStyle(BlockButton(wide: true)) }
                        if game.sim.mode == .camp { recycle(i) }
                    }
                }
            }
        }
    }
    @ViewBuilder private func smithBody(_ i: Item) -> some View {
        let s = game.save, l = s.loadout, full = i.power >= s.upgradeCap
        let up: Item = { var u = i; if !full { u.power += 1 }; return u }()
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                VStack(spacing: 1) {
                    StatRow(line: StatLine(name: "Putere", old: Double(i.power), new: Double(up.power)))
                    ForEach(StatLine.compare(i, from: l.replacing(i), to: l.replacing(up)).filter { full || abs($0.new - $0.old) > 0.001 }) { StatRow(line: $0) }
                }.framed(.inset, h: 9, v: 5)
                if !full { HStack { Text("Costă").font(.chunky(13)); Spacer(); CoinLabel(s.upgradeCost(of: i), size: 15) } }
                WornRunes(item: i)
                if i.investedPoints() > 0 { Text("Runele rămân neschimbate").font(.chunky(12)).foregroundStyle(Color.ember) }
                else if full { Text("Găsește un obiect mai puternic ca să ridici limita.").font(.chunky(12, .medium)).foregroundStyle(.white.opacity(0.75)).fixedSize(horizontal: false, vertical: true) }
            }.padding(.top, 2).padding(.bottom, 10)
        }.softEdges(10)
    }
    @ViewBuilder private func recycle(_ i: Item) -> some View {
        if i.definition().isSecret { Text("Secret: rămâne la tine").font(.chunky(12)).foregroundStyle(Color.sky).multilineTextAlignment(.center).frame(maxWidth: .infinity, minHeight: 44) } else { recycleButton(i) }
    }
    private func recycleButton(_ i: Item) -> some View {
        let v = SaveGame.recycleValue(i), sure = confirm == i.id
        return Button { if sure { game.edit { $0.recycle(i.id) }; game.sound.play(.recycle); pick = nil; confirm = nil } else { confirm = i.id } } label: { HStack(spacing: 4) { Text(sure ? "Sigur?" : "Reciclează"); CoinLabel(v, size: 13) } }
            .buttonStyle(BlockButton(color: sure ? .blood : .edge, dark: false, wide: true)).accessibilityLabel("Reciclează pentru \(Ro.count(v, "monedă", "monede"))")
    }
    @ViewBuilder private var relicDetail: some View {
        let id = relicSel, s = game.save, own = s.relics.contains(id)
        if let r = GameData.shared.relic(id) {
            VStack(alignment: .leading, spacing: 8) {
                RelicInfo(relic: r)
                Spacer(minLength: 0)
                if own {
                    Text("Pune în locul").font(.chunky(13))
                    HStack(spacing: 6) { ForEach(0..<3) { k in let on = s.relicSlots[k] == id; Button { game.edit { $0.setRelic(on ? nil : id, slot: k) }; game.sound.play(.rune) } label: { HStack(spacing: 3) { if on { Symbol("bifa", 18) }; Text("\(k + 1)") } }.buttonStyle(BlockButton(color: .edge, dark: on, wide: true)).accessibilityLabel("Locul \(k + 1)") } }
                } else { Text("Încă negăsită. Caută la boși, în secrete și la negustor.").font(.chunky(13, .semibold)).foregroundStyle(Color.gold).fixedSize(horizontal: false, vertical: true) }
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}
struct RelicInfo: View {
    var relic: RelicDef
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 9) { Image(uiImage: IconCache.relic(relic.id)).resizable().scaledToFit().frame(width: 58, height: 58); Text(relic.name).font(.carved(18)).foregroundStyle(Color(red: 0.84, green: 0.68, blue: 1)).fixedSize(horizontal: false, vertical: true) }
            Text(relic.desc).font(.chunky(13, .semibold)).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 5) { Symbol("timp", 18); Text("Revine în \(Ro.count(Int(relic.cooldown), "secundă", "secunde"))") }.font(.chunky(12)).foregroundStyle(.white.opacity(0.8))
            HStack(spacing: 5) { Symbol("esenta", 18); Text(relic.essence > 0 ? "Consumă \(Int(relic.essence)) esență" : "Nu consumă esență") }.font(.chunky(12)).foregroundStyle(relic.essence > 0 ? Color.sky : .white.opacity(0.8))
        }
    }
}

/// Runele aprinse pe obiect și locurile încă goale, pe scurt.
struct WornRunes: View {
    var item: Item
    var body: some View {
        if !item.slots.isEmpty {
            VStack(alignment: .leading, spacing: 5) {
                Text("Rune").font(.chunky(12)).foregroundStyle(Color.ember)
                ForEach(0..<item.slots.count, id: \.self) { k in
                    let s = item.slots[k]
                    HStack(spacing: 7) {
                        if s.tier > 0, let id = s.chosen, let r = GameData.shared.rune(id) {
                            Image(uiImage: IconCache.rune(id)).resizable().interpolation(.none).frame(width: 26, height: 26)
                            Text(r.name).font(.chunky(13)).lineLimit(1).minimumScaleFactor(0.75); Spacer(minLength: 2)
                            HStack(spacing: 3) { ForEach(0..<r.values.count, id: \.self) { t in Rectangle().fill(t < s.tier ? Color.ember : .black.opacity(0.5)).frame(width: 7, height: 7).overlay(Rectangle().stroke(Color.gold.opacity(0.7), lineWidth: 1)).rotationEffect(.degrees(45)) } }
                        } else {
                            Rectangle().strokeBorder(.white.opacity(0.35), style: .init(lineWidth: 1.5, dash: [4, 3])).frame(width: 26, height: 26)
                            Text("Loc liber").font(.chunky(12, .medium)).foregroundStyle(.white.opacity(0.65))
                        }
                    }.accessibilityElement(children: .combine)
                }
            }
        }
    }
}

/// Ce rune se pot alege pe un obiect încă necumpărat.
struct RunePreview: View {
    var item: Item
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(item.slots.isEmpty ? "Fără locuri de rune" : "Rune posibile").font(.chunky(13)).foregroundStyle(item.slots.isEmpty ? .white.opacity(0.6) : Color.ember)
            ForEach(0..<item.slots.count, id: \.self) { k in
                HStack(spacing: 8) { ForEach(item.slots[k].options, id: \.self) { o in if let r = GameData.shared.rune(o) { HStack(spacing: 3) { Image(uiImage: IconCache.rune(o)).resizable().interpolation(.none).frame(width: 22, height: 22); Text(r.name).font(.chunky(11)).lineLimit(1).minimumScaleFactor(0.65) } } } }
            }
        }
    }
}

/// Runele obiectului, toate pe un ecran: tăblițele în stânga, runa aleasă explicată în dreapta.
struct RuneEditor: View {
    @EnvironmentObject var game: Game
    var item: Item
    @State private var focus: Focus?
    private struct Focus: Equatable { var slot: Int, rune: String }
    private var now: Focus? { focus ?? item.slots.enumerated().compactMap { k, s in s.chosen.map { Focus(slot: k, rune: $0) } }.first ?? item.slots.first?.options.first.map { Focus(slot: 0, rune: $0) } }
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(spacing: 3) {
                ForEach(0..<item.slots.count, id: \.self) { k in
                    HStack(spacing: 0) { ForEach(item.slots[k].options, id: \.self) { tile(k, $0) } }.padding(1).background(ArtFrame(.inset))
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                if let f = now, item.slots.indices.contains(f.slot), let r = GameData.shared.rune(f.rune) { explain(r, f.slot) }
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    private func tile(_ k: Int, _ o: String) -> some View {
        let s = item.slots[k], on = s.chosen == o && s.tier > 0, locked = s.tier > 0 && !on, sel = now == Focus(slot: k, rune: o)
        return Button { focus = Focus(slot: k, rune: o) } label: {
            Image(uiImage: IconCache.rune(o)).resizable().interpolation(.none).frame(width: 34, height: 34).saturation(on || s.tier == 0 ? 1 : 0).opacity(locked ? 0.35 : on ? 1 : 0.78)
                .overlay { if sel { ArtFrame(.selected).frame(width: 42, height: 42) } }
                .overlay(alignment: .bottom) { if on { HStack(spacing: 1) { ForEach(0..<s.tier, id: \.self) { _ in Rectangle().fill(Color.ember).frame(width: 6, height: 6).overlay(Rectangle().stroke(Color.ink, lineWidth: 1)).rotationEffect(.degrees(45)) } }.offset(y: 3) } }
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }.buttonStyle(CellButton()).accessibilityLabel(GameData.shared.rune(o)?.name ?? o).accessibilityValue(on ? "nivel \(s.tier)" : "")
    }
    @ViewBuilder private func explain(_ r: RuneDef, _ k: Int) -> some View {
        let s = item.slots[k], on = s.chosen == r.id && s.tier > 0, locked = s.tier > 0 && !on, tier = on ? s.tier : 0, cost = r.cost * (tier + 1), cap = item.tierCap(r), full = tier >= cap, free = game.save.runePointsFree
        HStack(spacing: 4) { Text(r.name).font(.chunky(14)).foregroundStyle(r.isRare ? Rarity.mitic.color : Color.ember).lineLimit(1).minimumScaleFactor(0.7); if r.isRare { Text("rară").font(.chunky(10)).foregroundStyle(Rarity.mitic.color.opacity(0.85)) } }
        ScrollView {
            VStack(alignment: .leading, spacing: 3) {
                Text(r.text(tier: max(1, tier))).font(.chunky(11, .medium)).foregroundStyle(.white.opacity(0.9)).fixedSize(horizontal: false, vertical: true)
                if on && !full { Text("Apoi: \(r.text(tier: tier + 1))").font(.chunky(10, .medium)).foregroundStyle(Color.leaf).fixedSize(horizontal: false, vertical: true) }
                if let p = r.priceText { HStack(alignment: .top, spacing: 3) { Symbol("jos", 13); Text("Preț: \(p)") }.font(.chunky(11)).foregroundStyle(Color.blood).fixedSize(horizontal: false, vertical: true) }
                ForEach(GameData.shared.combos.filter { $0.runes.contains(r.id) && game.save.combos.contains($0.id) }) { c in
                    Text("Cu \(c.runes.filter { $0 != r.id }.compactMap { GameData.shared.rune($0)?.name }.joined()): \(c.name). \(c.desc)").font(.chunky(10, .semibold)).foregroundStyle(Color.gold).fixedSize(horizontal: false, vertical: true)
                }
                if full && cap < r.values.count { Text(cap < 4 ? "Treapta 4 cere un obiect Unic." : "Treapta 5 cere un obiect Mitic.").font(.chunky(10, .medium)).foregroundStyle(.white.opacity(0.7)).fixedSize(horizontal: false, vertical: true) }
            }.padding(.bottom, 8)
        }.softEdges(8)
        Text(free == 1 ? "1 punct liber" : "\(free) puncte libere").font(.chunky(11)).foregroundStyle(.white.opacity(0.75)).lineLimit(1).minimumScaleFactor(0.7)
        if locked || (full && on) {
            Button("Eliberează") { game.edit { $0.resetRunes(item: item.id) }; game.sound.play(.recycle) }.buttonStyle(BlockButton(color: .edge, dark: false, wide: true)).accessibilityLabel("Ia înapoi punctele din obiect")
        } else {
            Button { game.edit { $0.investRune(item: item.id, slot: k, rune: r.id) }; game.sound.play(game.save.runePointsFree < free ? .rune : .denied) } label: { HStack(spacing: 4) { Text(tier > 0 ? "Crește" : "Aprinde"); Symbol("putere", 17); Text("\(cost)") } }.buttonStyle(BlockButton(wide: true)).disabled(free < cost)
            if item.investedPoints() > 0 && free < cost { Button("Ia punctele înapoi") { game.edit { $0.resetRunes(item: item.id) }; game.sound.play(.recycle) }.font(.chunky(11)).foregroundStyle(Color.sky).lineLimit(1).minimumScaleFactor(0.7).frame(minHeight: 30) }
        }
    }
}
