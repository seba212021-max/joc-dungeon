import SwiftUI
import VatraCore
import VatraVoxel

extension VatraCore.FX { // VatraVoxel are și el un tip FX
    /// Simbolul din arborele de Cenușă.
    var symbol: String {
        switch self {
        case .damage, .execute, .opener: "sabie"
        case .attackSpeed, .fury: "ciocan"
        case .crit, .critDamage, .bossDamage: "craniu"
        case .arrowDamage, .arrows: "arc"
        case .relicDamage, .runePoints: "putere"
        case .maxHP, .killHeal, .potionHeal, .regen: "inima"
        case .reduction, .thorns: "scut"
        case .moveSpeed, .rollCooldown, .dodge: "rostogol"
        case .lives, .lastStand: "viata"
        case .coins, .discount: "moneda"
        case .xp, .luck, .mythicLuck: "stea"
        case .potionCooldown, .relicCooldown: "timp"
        case .drops: "tolba"
        case .essence: "esenta"
        case .ash: "cenusa"
        default: "putere"
        }
    }
}
struct AshLabel: View {
    var n: Int, size: CGFloat = 16
    var body: some View { HStack(spacing: 4) { Symbol("cenusa", size * 1.5); Text("\(n)").font(.chunky(size)).monospacedDigit().foregroundStyle(Color(red: 1, green: 0.9, blue: 0.8)).contentTransition(.numericText()) }.accessibilityElement(children: .ignore).accessibilityLabel("Cenușă: \(n)") }
}

/// Vatra din tabără: arborele de Cenușă și Renașterea Jarului.
struct RebirthView: View {
    enum Tab { case tree, rebirth }
    @EnvironmentObject var game: Game
    @State var tab: Tab
    var body: some View {
        VStack(spacing: 7) {
            HStack(spacing: 8) {
                CarvedTitle("Vatra", 26)
                HStack(spacing: 4) { TabButton(text: "Arborele de Cenușă", on: tab == .tree) { tab = .tree }; TabButton(text: "Renașterea Jarului", on: tab == .rebirth) { tab = .rebirth } }.frame(maxWidth: 330)
                Spacer(minLength: 4)
                AshLabel(n: game.save.ashFree).padding(.horizontal, 14).frame(height: 40).background(ArtFrame(.capsule)).bump(game.save.ashFree, 1.1)
                Button { game.close() } label: { Symbol("inchide", 24).frame(width: 44, height: 44).background(ArtFrame(.stone)).contentShape(Rectangle()) }.buttonStyle(CellButton()).accessibilityLabel("Închide")
            }
            switch tab { case .tree: AshTree(); case .rebirth: RebirthSheet() }
        }.padding(.vertical, 8).foregroundStyle(.white)
    }
}

/// 36 de noduri pe trei ramuri, toate pe un singur ecran.
struct AshTree: View {
    @EnvironmentObject var game: Game
    @State private var pick = "taisul"
    private let d = GameData.shared.rebirth
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(d.branches) { b in branch(b) }
            detail.frame(width: Style.wide ? 196 : 158).slab(10)
        }
    }
    private func branch(_ b: RebirthDef.Branch) -> some View {
        let nodes = d.nodes.filter { $0.branch == b.id }, rows = (nodes.map(\.row).max() ?? 0) + 1
        return VStack(spacing: 2) {
            Text(b.name).font(.carved(15)).foregroundStyle(Color.gold).lineLimit(1).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
            GeometryReader { g in
                let w = g.size.width / 3, h = g.size.height / CGFloat(rows)
                ZStack {
                    Canvas { c, _ in
                        for n in nodes { for id in n.needs { if let m = d.node(id) {
                            let lit = game.save.ashRank(m.id) > 0, a = CGPoint(x: (CGFloat(m.col) + 0.5) * w, y: (CGFloat(m.row) + 0.5) * h), z = CGPoint(x: (CGFloat(n.col) + 0.5) * w, y: (CGFloat(n.row) + 0.5) * h)
                            var p = Path(); p.move(to: a); p.addLine(to: z)
                            c.stroke(p, with: .color(.black.opacity(0.7)), lineWidth: 6); c.stroke(p, with: .color(lit ? .ember : Color(red: 0.42, green: 0.35, blue: 0.4)), lineWidth: 2.5)
                        } } }
                    }
                    ForEach(nodes) { n in node(n).position(x: (CGFloat(n.col) + 0.5) * w, y: (CGFloat(n.row) + 0.5) * h) }
                }
            }
        }.padding(6).background(ArtFrame(.inset)).frame(maxWidth: .infinity)
    }
    private func node(_ n: AshNode) -> some View {
        let r = game.save.ashRank(n.id), open = n.needs.allSatisfy { game.save.ashRank($0) > 0 }, full = r >= n.ranks
        return Button { pick = n.id } label: {
            ZStack {
                ArtFrame(full ? .unique : r > 0 ? .primary : open ? .stone : .empty)
                Symbol(n.fx.symbol, 26).saturation(open ? 1 : 0).opacity(open ? 1 : 0.35)
            }.frame(width: 44, height: 44)
                .overlay(alignment: .bottom) { HStack(spacing: 2) { ForEach(0..<n.ranks, id: \.self) { k in Rectangle().fill(k < r ? Color.ember : .black.opacity(0.75)).frame(width: 7, height: 7).overlay(Rectangle().stroke(k < r ? Color.gold : .white.opacity(0.5), lineWidth: 1)).rotationEffect(.degrees(45)) } }.offset(y: 4) }
                .overlay { if pick == n.id { ArtFrame(.selected) } }.contentShape(Rectangle())
        }.buttonStyle(CellButton()).accessibilityLabel(n.name).accessibilityValue(open ? "treapta \(r) din \(n.ranks)" : "închis").accessibilityAddTraits(pick == n.id ? .isSelected : [])
    }
    @ViewBuilder private var detail: some View {
        if let n = d.node(pick) {
            let s = game.save, r = s.ashRank(n.id), open = n.needs.allSatisfy { s.ashRank($0) > 0 }, full = r >= n.ranks
            VStack(alignment: .leading, spacing: 6) {
                Text(n.name).font(.carved(17)).foregroundStyle(Color.gold).lineLimit(2).minimumScaleFactor(0.75).fixedSize(horizontal: false, vertical: true)
                Text("Treapta \(r) din \(n.ranks)").font(.chunky(12, .semibold)).foregroundStyle(.white.opacity(0.75))
                if r > 0 { row("Acum", n.text(rank: r), .white.opacity(0.85)) }
                if !full { row(r > 0 ? "Apoi" : "Dă", n.text(rank: r + 1), .leaf) }
                if !open { row("Cere", n.needs.compactMap { d.node($0)?.name }.joined(separator: ", "), .gold) }
                Spacer(minLength: 0)
                if s.ashSpent > 0 { Button("Ia Cenușa înapoi") { game.edit { $0.resetAsh() }; game.sound.play(.recycle) }.font(.chunky(12)).foregroundStyle(Color.sky).frame(maxWidth: .infinity, minHeight: 36).contentShape(Rectangle()) }
                Button { game.edit { $0.investAsh(n.id) }; game.sound.play(.rune); game.haptics.tap() } label: { HStack(spacing: 5) { Text(full ? "Treapta maximă" : open ? "Aprinde" : "Închis"); if !full { Symbol("cenusa", 20); Text("\(n.cost)") } } }.buttonStyle(BlockButton(wide: true)).disabled(!s.canInvestAsh(n))
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
    private func row(_ a: String, _ t: String, _ c: Color) -> some View { VStack(alignment: .leading, spacing: 0) { Text(a).font(.chunky(11, .semibold)).foregroundStyle(.white.opacity(0.6)); Text(t).font(.chunky(13, .semibold)).foregroundStyle(c).fixedSize(horizontal: false, vertical: true) } }
}

/// Ce pierzi, ce păstrezi, ce primești. Cifrele vin din aceeași funcție care face renașterea.
struct RebirthSheet: View {
    @EnvironmentObject var game: Game
    @State private var keep: [String] = []
    @State private var step = 0
    @State private var failed = false
    private let d = GameData.shared.rebirth
    var body: some View {
        let s = game.save, p = s.rebirthPreview(keep: keep), need = min(d.keep, s.choices.count)
        ZStack {
            HStack(alignment: .top, spacing: 8) {
                column("Pierzi", "jos", .blood) {
                    line("Nivelul", "\(p.level) → 1"); line("Monedele", "\(p.coins) → 0"); line("Zonele deschise", p.zonesLost == 0 ? "niciuna" : "\(p.zonesLost) → 0"); line("Obiecte", "\(p.itemsLost)"); line("Puncte de rune", "\(s.runePointsTotal) → \(Int(s.ashFX[.runePoints] ?? 0))")
                    note("Zonele se redeschid câte două, drumul îl știi deja.")
                }.frame(width: Style.wide ? 178 : 150)
                column("Păstrezi", "scut", .sky) {
                    HStack(spacing: 10) { small("stea", "\(p.relics)", "relicve"); small("harta", "\(p.codex)", "în Codex"); small("putere", "\(p.secrets)", "secrete") }
                    Text("Alege \(Ro.count(need, "obiect", "obiecte")): \(keep.count) din \(need)").font(.chunky(13)).foregroundStyle(keep.count == need ? Color.leaf : Color.gold)
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 48), spacing: 5)], spacing: 5) {
                            ForEach(sorted) { i in Button { toggle(i.id, need) } label: { ItemCell(item: i, size: 48, selected: keep.contains(i.id), equipped: keep.contains(i.id), fresh: false).opacity(keep.count == need && !keep.contains(i.id) ? 0.55 : 1) }.buttonStyle(CellButton()) }
                        }.padding(.horizontal, 2).padding(.top, 4).padding(.bottom, 12)
                    }.softEdges(10)
                    if let k = p.kept.first { note("Pornesc cu puterea \(k.power) și o recâștigă pe măsură ce găsești obiecte mai bune.") }
                }.frame(maxWidth: .infinity)
                column("Primești", "sus", .leaf) {
                    HStack(spacing: 6) { Symbol("cenusa", 34); VStack(alignment: .leading, spacing: 0) { Text("+\(p.ash) Cenușă").font(.chunky(18, .black)).foregroundStyle(Color.ember); Text("rămâne pentru totdeauna").font(.chunky(11, .medium)).foregroundStyle(.white.opacity(0.75)) } }.lineLimit(1).minimumScaleFactor(0.75)
                    if let n = p.cycleName { line("Viața \(p.next + 1)", n); Text(p.cycleDesc ?? "").font(.chunky(12, .semibold)).foregroundStyle(.white.opacity(0.9)).fixedSize(horizontal: false, vertical: true) }
                    else { note("Dușmanii sunt mai tari cu fiecare viață, iar prada mai bună.") }
                    note("Eroul și vatra se schimbă.")
                    Spacer(minLength: 0)
                    if s.canRebirth { Button("Renaște") { step = 1 }.buttonStyle(BlockButton(wide: true)).disabled(keep.count != need) }
                    else {
                        condition("Nivelul \(d.level)", s.level >= d.level, "\(min(s.level, d.level)) din \(d.level)")
                        condition(GameData.shared.zone(GameData.shared.zones.last!.id).name, s.rebirthZoneDone, "pe \(GameData.shared.difficulty(d.zoneDifficulty).name)")
                    }
                }.frame(width: Style.wide ? 226 : 178)
            }
            if step > 0 { confirm(p) }
        }.onAppear { if keep.isEmpty { keep = Array(Slot.allCases.map { s.equippedItem($0).id }.prefix(need)) }; if game.demo == "renastere-sigur" { step = 1 } }
    }
    private var sorted: [Item] { game.save.choices.sorted { ($0.rarity, $0.full ?? $0.power, $0.id) > ($1.rarity, $1.full ?? $1.power, $1.id) } }
    private func toggle(_ id: String, _ need: Int) { if let k = keep.firstIndex(of: id) { keep.remove(at: k) } else if keep.count < need { keep.append(id) } else { game.sound.play(.denied) } }
    /// Două întrebări diferite, cu butoanele în locuri diferite, ca o apăsare dublă să nu treacă de amândouă.
    private func confirm(_ p: RebirthPreview) -> some View {
        VStack(spacing: 10) {
            CarvedTitle(step == 1 ? "Stingi jarul?" : "Ultima întrebare", 26); RuneDivider()
            Text(step == 1 ? "Pierzi nivelul \(p.level), \(Ro.count(p.coins, "monedă", "monede")) și \(Ro.count(p.itemsLost, "obiect", "obiecte")). Păstrezi \(Ro.count(p.kept.count, "obiect", "obiecte")) și \(Ro.count(p.relics, "relicvă", "relicve")). Primești \(p.ash) Cenușă." : "Înainte să renaști, jocul face o copie a progresului. O găsești în Setări.")
                .font(.chunky(14, .semibold)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            if failed { Text("Copia nu s-a putut salva, așa că nu s-a schimbat nimic. Eliberează spațiu pe telefon și încearcă din nou.").font(.chunky(13)).foregroundStyle(Color.gold).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true) }
            HStack(spacing: 10) {
                if step == 1 {
                    Button("Mai rămân") { step = 0 }.buttonStyle(BlockButton(color: .edge, dark: false, wide: true)); Button("Merg mai departe") { step = 2 }.buttonStyle(BlockButton(wide: true))
                } else {
                    Button("Renasc acum") { failed = !game.rebirth(keep: keep) }.buttonStyle(BlockButton(color: .blood, wide: true)); Button("Mă întorc") { step = 0; failed = false }.buttonStyle(BlockButton(color: .edge, dark: false, wide: true))
                }
            }
        }.frame(width: 380).framed(.panel, h: 28, v: 20).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.black.opacity(0.6)).contentShape(Rectangle()).environment(\.padLayer, 2)
    }
    private func column<C: View>(_ t: String, _ s: String, _ c: Color, @ViewBuilder _ body: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) { HStack(spacing: 6) { Symbol(s, 20); Text(t).font(.carved(17)).foregroundStyle(c) }.accessibilityAddTraits(.isHeader); body() }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).slab(10)
    }
    private func line(_ a: String, _ b: String) -> some View { HStack(spacing: 4) { Text(a).font(.chunky(12, .semibold)).foregroundStyle(.white.opacity(0.75)); Spacer(minLength: 2); Text(b).font(.chunky(13)) }.lineLimit(1).minimumScaleFactor(0.7).monospacedDigit().accessibilityElement(children: .combine) }
    private func small(_ s: String, _ n: String, _ t: String) -> some View { HStack(spacing: 3) { Symbol(s, 18); Text(n).font(.chunky(14)); Text(t).font(.chunky(11, .semibold)).foregroundStyle(.white.opacity(0.75)) }.lineLimit(1).minimumScaleFactor(0.7).accessibilityElement(children: .combine) }
    private func note(_ t: String) -> some View { Text(t).font(.chunky(11, .medium)).foregroundStyle(.white.opacity(0.75)).fixedSize(horizontal: false, vertical: true) }
    private func condition(_ t: String, _ ok: Bool, _ v: String) -> some View { HStack(spacing: 6) { Symbol(ok ? "bifa" : "lacat", 20); VStack(alignment: .leading, spacing: 0) { Text(t).font(.chunky(13)).foregroundStyle(ok ? Color.leaf : .white); Text(v).font(.chunky(11, .semibold)).foregroundStyle(.white.opacity(0.75)) }; Spacer(minLength: 0) }.lineLimit(1).minimumScaleFactor(0.7).framed(.inset, h: 9, v: 5).accessibilityElement(children: .combine) }
}
