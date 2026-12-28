import SwiftUI
import VatraCore
import VatraVoxel

/// Codexul: tot ce s-a găsit vreodată, plus siluete pentru ce lipsește. Nu spune niciodată cum se obține ceva.
struct CodexView: View {
    enum Tab: String, CaseIterable { case melee = "Arme", ranged = "Arcuri", armor = "Armuri", relics = "Relicve", combos = "Combinații", secrets = "Secrete" }
    struct Entry: Identifiable { let id: String, name: String, text: String, found: Bool, icon: UIImage, pips: [Bool], color: Color }
    @EnvironmentObject var game: Game
    @State var tab = Tab.melee
    @State private var pick: String?
    var body: some View {
        let list = entries(tab), sel = list.first { $0.id == pick } ?? list.first { $0.found } ?? list.first, have = list.filter(\.found).count
        VStack(spacing: 8) {
            PanelHeader(title: "Codex", coins: false)
            HStack(alignment: .top, spacing: 10) {
                VStack(spacing: 6) {
                    HStack(spacing: 2) { ForEach(Tab.allCases, id: \.self) { t in tabButton(t) } }
                    HStack { Text(tab.rawValue).font(.carved(17)).foregroundStyle(Color.gold); Spacer(); Text("\(have) din \(list.count)").font(.chunky(14)).monospacedDigit().foregroundStyle(have == list.count ? Color.leaf : .white) }.padding(.horizontal, 6)
                    GeometryReader { g in
                        let cols = max(1, Int((g.size.width + 2) / 62)), rows = max(1, Int((g.size.height - 20) / 64)), more = (list.count + cols - 1) / cols > rows
                        VStack(spacing: 2) {
                            ScrollView { LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: cols), spacing: 6) { ForEach(list) { e in cell(e, sel?.id == e.id) } }.padding(.top, 4).padding(.bottom, 2) }.scrollIndicators(.hidden).frame(height: CGFloat(rows) * 64 + 2)
                            if more { HStack(spacing: 4) { Symbol("jos", 13); Text("Încă \(list.count - rows * cols)").font(.chunky(11)) }.opacity(0.75).frame(height: 14).accessibilityHidden(true) }
                        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    }
                }.frame(maxWidth: .infinity).padding(.top, 7).padding(.horizontal, 6).padding(.bottom, 5).background(ArtFrame(.card))
                Group { if let sel { detail(sel) } }.frame(width: Style.wide ? 260 : 212).slab(12)
            }
        }.padding(.vertical, 10).foregroundStyle(.white).onAppear { if game.demo == "codex-secrete" { tab = .secrets } }
    }
    private func tabButton(_ t: Tab) -> some View {
        let s = switch t { case .melee: "sabie"; case .ranged: "arc"; case .armor: "armura"; case .relics: "stea"; case .combos: "putere"; case .secrets: "craniu" }
        return Button { tab = t; pick = nil } label: { Symbol(s, tab == t ? 28 : 24).opacity(tab == t ? 1 : 0.7).frame(maxWidth: .infinity, minHeight: 44).background(ArtFrame(tab == t ? .tabOn : .tab)).contentShape(Rectangle()) }
            .buttonStyle(CellButton()).accessibilityLabel(t.rawValue).accessibilityAddTraits(tab == t ? [.isSelected] : [])
    }
    /// Lipsa se vede ca siluetă, nu ca obiect șters: forma rămâne o promisiune.
    private func cell(_ e: Entry, _ on: Bool) -> some View {
        Button { pick = e.id } label: {
            ZStack {
                ArtFrame(e.found ? (e.pips.last == true ? .mythic : e.pips.count > 1 && e.pips[1] ? .unique : .common) : .inset)
                Image(uiImage: e.icon).resizable().scaledToFit().padding(8).colorMultiply(e.found ? .white : .black).opacity(e.found ? 1 : 0.75)
            }.frame(width: 58, height: 58)
                .overlay(alignment: .bottom) { if e.found, !e.pips.isEmpty { HStack(spacing: 3) { ForEach(Array(e.pips.enumerated()), id: \.offset) { _, p in Rectangle().fill(p ? Color.gold : .black.opacity(0.6)).frame(width: 5, height: 5).rotationEffect(.degrees(45)) } }.padding(.bottom, 5) } }
                .overlay { if on { ArtFrame(.selected) } }
        }.buttonStyle(CellButton()).accessibilityLabel(e.found ? e.name : "Necunoscut").accessibilityAddTraits(on ? [.isSelected] : [])
    }
    private func detail(_ e: Entry) -> some View {
        VStack(spacing: 8) {
            Image(uiImage: e.icon).resizable().scaledToFit().colorMultiply(e.found ? .white : .black).opacity(e.found ? 1 : 0.75).frame(maxWidth: .infinity, maxHeight: 130).padding(8).background(ArtFrame(.inset))
            Text(e.found ? e.name : "Necunoscut").font(.carved(18)).foregroundStyle(e.found ? e.color : .white.opacity(0.75)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.75)
            ScrollView { Text(e.found ? e.text : missing).font(.chunky(12, .medium)).foregroundStyle(.white.opacity(0.85)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity).padding(.bottom, 10) }.softEdges(10)
        }.frame(maxHeight: .infinity, alignment: .top)
    }
    private var missing: String { tab == .secrets ? "Undeva în adâncuri, cineva a scris despre el în piatră." : tab == .combos ? "Două rune care încă nu s-au întâlnit." : "Încă nu l-ai găsit." }
    private func entries(_ t: Tab) -> [Entry] {
        let d = GameData.shared, s = game.save
        func gear(_ i: ItemDef, _ found: Bool) -> Entry {
            let u = s.codex.contains(i.id + "!unic"), m = s.codex.contains(i.id + "!mitic"), r: Rarity = m ? .mitic : u ? .unic : .comun
            let more = (u || m ? "\n\n\(i.uniqueName). \(i.uniqueDesc)" : "") + (m ? "\n\n\(i.mythicName ?? ""). \(i.mythicDesc ?? "")" : "")
            return Entry(id: i.id, name: i.name, text: i.desc + more, found: found, icon: IconCache.item(Item(id: "", def: i.id, rarity: r, power: 1)), pips: i.mythicFX == nil ? [found, u] : [found, u, m], color: r == .comun ? .white : r.color)
        }
        switch t {
        case .melee, .ranged, .armor: let slot: Slot = t == .melee ? .melee : t == .ranged ? .ranged : .armor; return d.items.filter { $0.slot == slot && !$0.isSecret }.map { gear($0, s.codex.contains($0.id)) }
        case .relics: return d.relics.map { r in Entry(id: r.id, name: r.name, text: r.desc, found: s.relics.contains(r.id), icon: IconCache.relic(r.id), pips: [], color: .sky) }
        case .combos: return d.combos.map { c in Entry(id: c.id, name: c.name, text: c.desc + "\n\n" + c.runes.compactMap { id in d.runes.first { $0.id == id }?.name }.joined(separator: " + "), found: s.combos.contains(c.id), icon: IconCache.rune(c.runes[0]), pips: [], color: .ember) }
        case .secrets: return d.secrets.items.compactMap { x in d.item(x.id).map { gear($0, s.secrets.contains(x.id)) } }
        }
    }
}

/// O stelă citită de aproape. În tabără, când e destulă lumină în ea, devine poartă.
struct StelaView: View {
    @EnvironmentObject var game: Game
    var body: some View {
        let camp = game.sim.mode == .camp, open = camp && game.save.hiddenZoneOpen, x = game.reading, need = GameData.shared.secrets.need, n = min(need, game.save.secrets.count)
        VStack(spacing: 14) {
            Text(open ? GameData.shared.secrets.open : x.text).font(.carved(19)).foregroundStyle(Color(red: 0.72, green: 1, blue: 0.94)).shadow(color: Color(red: 0.2, green: 0.9, blue: 0.8).opacity(0.7), radius: 8)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            if !x.signs.isEmpty { HStack(spacing: 14) { ForEach(Array(x.signs.enumerated()), id: \.offset) { _, k in Image(uiImage: IconCache.sign(k)).resizable().scaledToFit().frame(width: 46, height: 46).accessibilityLabel("Semnul \(k + 1)") } }.framed(.inset, h: 18, v: 10) }
            if camp { HStack(spacing: 9) { ForEach(0..<need, id: \.self) { k in Rectangle().fill(k < n ? Color(red: 0.6, green: 1, blue: 0.92) : .black.opacity(0.6)).frame(width: 13, height: 13).overlay(Rectangle().stroke(.white.opacity(0.4), lineWidth: 1)).rotationEffect(.degrees(45)).shadow(color: k < n ? .cyan : .clear, radius: 5) } }.accessibilityElement(children: .ignore).accessibilityLabel("\(n) din \(need)") }
            RuneDivider()
            HStack(spacing: 10) {
                if open { Button("Pășește dincolo") { game.enterHidden() }.buttonStyle(BlockButton(wide: true)) }
                Button("Închide") { game.close() }.buttonStyle(BlockButton(color: .edge, dark: false, wide: true))
            }
        }.frame(width: 380).framed(.panel, h: 30, v: 24).foregroundStyle(.white)
    }
}
