import SwiftUI
import VatraCore
import VatraVoxel

struct TitleView: View {
    @EnvironmentObject var game: Game
    var body: some View {
        ZStack {
            // titlul stă în stânga, pe întuneric; eroul și vatra rămân libere în dreapta
            LinearGradient(colors: [.black.opacity(0.86), .black.opacity(0.62), .black.opacity(0.05)], startPoint: .leading, endPoint: .trailing).ignoresSafeArea()
            VStack(spacing: 10) {
                Spacer()
                VoxelLogo().modifier(EmberGlow())
                CarvedTitle("Jarul din Adânc", 24); RuneDivider()
                Spacer()
                Button { game.play() } label: { Text(game.save.tutorialDone ? "Continuă" : "Începe").font(.chunky(22, .black)).frame(minWidth: 180) }.buttonStyle(BlockButton())
                if game.readOnly { Text("Progresul tău e făcut cu o versiune mai nouă a jocului. Instaleaz-o din nou: aici poți juca, dar nu se salvează nimic.").font(.chunky(13)).foregroundStyle(Color.gold).multilineTextAlignment(.center).frame(maxWidth: 460) }
                HStack(spacing: 12) {
                    if game.save.tutorialDone { HStack(spacing: 5) { Symbol("stea", 18); Text("Nivel \(game.save.level)") }.framed(.capsule, h: 14, v: 9); CoinLabel(game.save.coins, size: 14).framed(.capsule, h: 14, v: 9) }
                    Button { game.panel = .settings } label: { HStack(spacing: 5) { Symbol("rotita", 22); Text("Setări") } }.buttonStyle(BlockButton(color: .edge, dark: false))
                }.font(.chunky(14)).foregroundStyle(.white.opacity(0.85))
                Spacer()
            }.frame(width: Style.wide ? 400 : 350).frame(maxWidth: .infinity, alignment: .leading).padding(.leading, Style.wide ? 6 : 0)
        }
    }
}
/// Strălucirea care respiră în spatele logoului.
private struct EmberGlow: ViewModifier {
    func body(content: Content) -> some View { content.background { EllipticalGradient(colors: [Color.ember.opacity(0.55), Color.ember.opacity(0.2), .clear], center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5).frame(width: 520, height: 240).phaseAnimator([0.55, 1.0]) { v, o in v.opacity(o) } animation: { _ in .easeInOut(duration: 1.6) } } }
}
/// Ecranul dintre lumi: numele zonei, bossul care așteaptă și un sfat.
struct LoadingView: View {
    @EnvironmentObject var game: Game
    @State private var fill = 0.0
    var body: some View {
        let l = game.loading, z = l.zone.map { GameData.shared.zone($0) }
        ZStack {
            if let z { LinearGradient(colors: [Self.tint(Theme.of(z.id).fog), Color.ink, .black], startPoint: .top, endPoint: .bottom).ignoresSafeArea() } else { LinearGradient(colors: [Color(red: 0.2, green: 0.1, blue: 0.08), Color.ink, .black], startPoint: .top, endPoint: .bottom).ignoresSafeArea() }
            HStack(spacing: 26) {
                if let z { Image(uiImage: IconCache.boss(z.boss)).resizable().scaledToFit().frame(width: 170, height: 170).padding(14).background(ArtFrame(.inset)) } else { Image(uiImage: IconCache.hero(game.save.loadout)).resizable().scaledToFit().frame(width: 150, height: 170).padding(14).background(ArtFrame(.inset)) }
                VStack(alignment: .leading, spacing: 9) {
                    CarvedTitle(l.title, 32).lineLimit(2).minimumScaleFactor(0.7)
                    Text(l.subtitle).font(.chunky(16, .semibold)).foregroundStyle(.white.opacity(0.9))
                    Meter(value: fill, accent: .ember, height: 16).frame(width: 260)
                    HStack(alignment: .top, spacing: 8) { Symbol("stea", 20); Text(l.tip).font(.chunky(14, .medium)).foregroundStyle(.white.opacity(0.85)).fixedSize(horizontal: false, vertical: true) }.padding(.top, 6)
                }.frame(maxWidth: 330, alignment: .leading)
            }.framed(.panel, h: 30, v: 26).padding(.horizontal, 12)
        }.foregroundStyle(.white).onAppear { withAnimation(.easeInOut(duration: game.loading.zone == nil ? 0.5 : 1.3)) { fill = 1 } }
    }
    static func tint(_ c: F3) -> Color { Color(red: Double(c.x.squareRoot()), green: Double(c.y.squareRoot()), blue: Double(c.z.squareRoot())) }
}
struct PauseView: View {
    @EnvironmentObject var game: Game
    @State private var confirm = false
    var body: some View {
        VStack(spacing: 9) {
            CarvedTitle("Pauză", 28); RuneDivider()
            Button("Continuă") { game.close() }.buttonStyle(BlockButton(wide: true))
            Button { game.panel = .codex } label: { HStack(spacing: 5) { Symbol("stea", 22); Text("Codex") } }.buttonStyle(BlockButton(color: .edge, dark: false, wide: true))
            HStack(spacing: 9) {
                Button { game.panel = .inventory } label: { HStack(spacing: 5) { Symbol("tolba", 22); Text("Inventar") } }.buttonStyle(BlockButton(color: .edge, dark: false, wide: true))
                Button { game.panel = .settings } label: { HStack(spacing: 5) { Symbol("rotita", 22); Text("Setări") } }.buttonStyle(BlockButton(color: .edge, dark: false, wide: true))
            }
            if game.sim.mode == .tutorial { Button("Sari peste tutorial") { game.skipTutorial() }.buttonStyle(BlockButton(color: .edge, dark: false, wide: true)) }
            else { Button(confirm ? "Sigur? Prada rămâne la tine" : "Înapoi în tabără") { if confirm { game.abandon() } else { confirm = true } }.buttonStyle(BlockButton(color: confirm ? .blood : .edge, dark: false, wide: true)) }
        }.frame(width: 300).framed(.panel, h: 28, v: 22).foregroundStyle(.white)
    }
}
struct ResultView: View {
    @EnvironmentObject var game: Game
    /// Câte obiecte s-au așezat deja pe masă.
    @State private var shown = 0
    var body: some View {
        ZStack {
            LinearGradient(colors: [.black.opacity(0.45), .black.opacity(0.8)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            if let r = game.result {
                let good = r.victory || r.left || r.tutorial || r.record, loot = r.items.count + r.relics.count
                VStack(spacing: 9) {
                    CarvedTitle(r.title, 32, cold: !good)
                    RuneDivider()
                    Text(r.subtitle).font(.chunky(15, .semibold)).foregroundStyle(.white.opacity(0.85))
                    HStack(spacing: 8) {
                        stat("putere", "XP", "+\(r.xp)"); stat("moneda", "Monede", "+\(r.coins)"); stat("craniu", "Dușmani", "\(r.kills)"); stat("timp", "Timp", String(format: "%d:%02d", Int(r.time) / 60, Int(r.time) % 60))
                        if r.levels > 0 { stat("stea", "Niveluri", "+\(r.levels)") }
                    }
                    if loot > 0 {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 7) {
                                ForEach(Array(r.relics.enumerated()), id: \.offset) { k, id in RelicCell(id: id, size: 58).modifier(Land(on: shown > k)) }
                                ForEach(Array(r.items.enumerated()), id: \.offset) { k, i in ItemCell(item: i, size: 58, fresh: false).modifier(Land(on: shown > k + r.relics.count)) }
                            }.padding(5)
                        }.frame(maxWidth: 500).fixedSize(horizontal: loot < 8, vertical: true).background(ArtFrame(.inset))
                    }
                    HStack(spacing: 12) {
                        Button("În tabără") { game.enterCamp() }.buttonStyle(BlockButton(wide: true))
                        if !r.tutorial { Button(r.victory ? "Încă o dată" : "Încearcă din nou") { game.again(r.mission) }.buttonStyle(BlockButton(color: .edge, dark: false, wide: true)) }
                    }.frame(maxWidth: 380).padding(.top, 2)
                }.foregroundStyle(.white).framed(.panel, h: 30, v: 20).padding(.horizontal, 10)
                    .task {
                        if game.frozen { shown = loot; return }
                        for k in 0..<loot { try? await Task.sleep(nanoseconds: k == 0 ? 350_000_000 : 130_000_000); withAnimation(.spring(duration: 0.32, bounce: 0.4)) { shown = k + 1 }; game.haptics.tap() }
                    }
            }
        }
    }
    private func stat(_ s: String, _ n: String, _ v: String) -> some View { HStack(spacing: 6) { Symbol(s, 24); VStack(alignment: .leading, spacing: 0) { Text(v).font(.chunky(17, .black)).monospacedDigit(); Text(n).font(.chunky(11, .semibold)).foregroundStyle(.white.opacity(0.75)) } }.fixedSize().framed(.inset, h: 10, v: 6).accessibilityElement(children: .combine) }
    private struct Land: ViewModifier { var on: Bool; func body(content: Content) -> some View { content.scaleEffect(on ? 1 : 1.7).opacity(on ? 1 : 0) } }
}
struct SettingsView: View {
    @EnvironmentObject var game: Game
    @State private var restore = 0
    var body: some View {
        VStack(spacing: 8) {
            PanelHeader(title: "Setări", coins: false)
            // antetul rămâne mereu pe ecran; ce nu încape sub el se derulează
            GeometryReader { g in ScrollView(showsIndicators: false) { columns.frame(minHeight: g.size.height) }.scrollBounceBehavior(.basedOnSize) }
        }.frame(maxWidth: 720).padding(.vertical, 10).foregroundStyle(.white)
    }
    private var columns: some View {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 6) {
                    title("Imagine", "vibratie")
                    HStack(spacing: 4) { ForEach(0..<Quality.all.count, id: \.self) { k in TabButton(text: Quality.all[k].name, on: game.settings.quality == k) { game.settings.quality = k } } }
                    HStack(spacing: 4) { ForEach(GameSettings.rates, id: \.self) { n in TabButton(text: "\(n) FPS", on: game.settings.fps == n) { game.settings.fps = n } } }
                    Text(game.settings.fps > 60 ? "Mișcarea cea mai fină. Pe Ultra, efectele se simplifică puțin." : "Imaginea cea mai bogată. Pe Ultra, telefonul lucrează la maximum.").font(.chunky(11, .medium)).foregroundStyle(.white.opacity(0.7)).lineLimit(1).minimumScaleFactor(0.8)
                    Toggle(isOn: $game.settings.reduceEffects) { label("Efecte reduse", "Mai puține particule și tresăriri") }.toggleStyle(RuneToggle()).padTarget { game.settings.reduceEffects.toggle() }
                    HStack(spacing: 14) {
                        Toggle(isOn: $game.settings.numbers) { label("Cifre daune") }.toggleStyle(RuneToggle()).padTarget { game.settings.numbers.toggle() }
                        Toggle(isOn: $game.settings.showFPS) { label("Arată FPS") }.toggleStyle(RuneToggle()).padTarget { game.settings.showFPS.toggle() }
                    }
                    slider("Tremurul camerei", $game.settings.shake)
                    Spacer(minLength: 0)
                }.frame(maxWidth: .infinity, maxHeight: .infinity).slab()
                VStack(alignment: .leading, spacing: 6) {
                    title("Sunet și atingere", "sunet")
                    slider("Sunete", $game.settings.sound)
                    slider("Muzică", $game.settings.music)
                    Toggle(isOn: $game.settings.haptics) { label("Vibrații") }.toggleStyle(RuneToggle()).padTarget { game.settings.haptics.toggle() }
                    Spacer(minLength: 0)
                    if game.hasSnapshot { Button(restore == 0 ? "Copia dinaintea renașterii" : restore == 1 ? "Te întorci la viața veche?" : "Sigur? Viața de acum se pierde") { if restore < 2 { restore += 1 } else { game.restoreSnapshot() } }.buttonStyle(BlockButton(color: restore > 0 ? .blood : .edge, dark: false, wide: true)) }
                    if game.screen == .title || game.sim.mode == .camp { Button("Testează versiunea de ceas") { game.openWatchLab() }.buttonStyle(BlockButton(color: .edge, dark: false, wide: true)) }
                    if game.screen == .title || game.sim.mode == .camp { Button("Joacă din nou tutorialul") { game.startTutorial() }.buttonStyle(BlockButton(color: .edge, dark: false, wide: true)) }
                    Text("Vatra, versiunea \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"). Totul e generat din cod.").font(.chunky(11, .medium)).foregroundStyle(.white.opacity(0.65)).lineLimit(1).minimumScaleFactor(0.8)
                }.frame(maxWidth: .infinity, maxHeight: .infinity).slab()
            }
    }
    private func title(_ t: String, _ s: String) -> some View { HStack(spacing: 6) { Symbol(s, 22); Text(t).font(.carved(17)).foregroundStyle(Color.gold) }.accessibilityAddTraits(.isHeader) }
    private func label(_ t: String, _ s: String? = nil) -> some View { VStack(alignment: .leading, spacing: 0) { Text(t).font(.chunky(14)); if let s { Text(s).font(.chunky(11, .medium)).foregroundStyle(.white.opacity(0.7)) } }.lineLimit(1).minimumScaleFactor(0.8) }
    private func slider(_ t: String, _ b: Binding<Double>) -> some View { HStack(spacing: 8) { label(t).frame(width: 112, alignment: .leading); RuneSlider(value: b).accessibilityLabel(t).padTarget(adjust: { b.wrappedValue = max(0, min(1, b.wrappedValue + $0 * 0.1)) }); Text("\(Int((b.wrappedValue * 100).rounded()))").font(.chunky(13)).monospacedDigit().frame(width: 30, alignment: .trailing) } }
}

/// Harta adâncurilor: o secțiune prin pământ, cu cele cinci zone legate printr-un drum.
struct MapView: View {
    @EnvironmentObject var game: Game
    @State private var zone = "galerii"
    @State private var difficulty = "scanteie"
    @State private var threat = 1
    @State private var kind = MissionKind.drum
    @State private var risks: Set<String> = []
    @State private var start = 1
    private let d = GameData.shared
    var body: some View {
        VStack(spacing: 8) {
            PanelHeader(title: "Harta adâncurilor")
            HStack(alignment: .top, spacing: 10) {
                GeometryReader { g in
                    ScrollViewReader { r in
                        ScrollView(showsIndicators: false) { depths(CGSize(width: g.size.width, height: max(g.size.height * 2, 620))) }.softEdges(12)
                            .task(id: zone) { try? await Task.sleep(nanoseconds: 60_000_000); withAnimation(.easeInOut(duration: 0.3)) { r.scrollTo("reper-" + zone, anchor: .center) } }
                    }
                }.padding(5).background(ArtFrame(.inset)).frame(maxWidth: .infinity)
                details.frame(width: Style.wide ? 330 : 276).slab(12)
            }
        }.padding(.vertical, 10).foregroundStyle(.white).onAppear(perform: pick)
    }
    private func pick() {
        // pornește de la cea mai adâncă zonă deblocată
        for x in d.difficulties where d.zones.contains(where: { game.save.isUnlocked(zone: $0.id, difficulty: x.id) }) { difficulty = x.id }
        let open = d.zones.filter { game.save.isUnlocked(zone: $0.id, difficulty: difficulty) }
        zone = open.last?.id ?? "galerii"
        threat = (1...6).last { mission($0).power() <= game.save.loadout.power + 1 } ?? 1
        start = game.save.depthStarts.last { MissionConfig.depth($0, seed: 1).power() <= game.save.loadout.power + 1 } ?? 1
        if game.frozen, let k = game.demoMap { kind = k; if k != .drum { risks = ["oviata", "graba"] } }
    }
    private func mission(_ t: Int) -> MissionConfig {
        if kind == .adancul { return MissionConfig.depth(start, seed: 1, rebirth: game.save.rebirths) }
        return MissionConfig(zone: zone, difficulty: difficulty, threat: t, seed: 1, rebirth: game.save.rebirths, kind: kind, risks: d.risks.map(\.id).filter(risks.contains))
    }
    @ViewBuilder private func depths(_ s: CGSize) -> some View {
        let w = max(40, Int(s.width)), h = max(40, Int(s.height))
        ZStack {
            Image(uiImage: IconCache.depths(w, h)).interpolation(.none)
            // repere pentru derulare, câte unul la fiecare zonă
            VStack(spacing: 0) { ForEach(d.zones) { z in Color.clear.frame(maxHeight: .infinity).id("reper-" + z.id) } }
            ForEach(Array(d.zones.enumerated()), id: \.element.id) { k, z in node(k, z, s) }
        }.frame(width: s.width, height: s.height).clipped()
    }
    private func node(_ k: Int, _ z: ZoneDef, _ s: CGSize) -> some View {
        let n = DepthMap.nodes[k], open = game.save.isUnlocked(zone: z.id, difficulty: difficulty), on = z.id == zone, left = k % 2 == 0
        let done = (1...6).filter { game.save.completed["\(z.id)-\(difficulty)-\($0)"] != nil }, x = CGFloat(n.x) * s.width, y = CGFloat(n.y) * s.height, room = (left ? x : s.width - x) - 34
        let state = !open ? "închisă" : done.isEmpty ? "neterminată" : "terminată la amenințarea \(done.max() ?? 1)", mid = (room + 6) / 2, px = left ? x - mid : x + mid
        return Button { if open { zone = z.id } else { game.sound.play(.denied) } } label: {
            HStack(spacing: 6) {
                if left { sign(z, open, done, on, .trailing).frame(width: room, alignment: .trailing) }
                Disc(radius: 25, accent: done.isEmpty ? .ember : .leaf, state: open ? (on ? .pressed : .ready) : .empty)
                    .overlay { Image(uiImage: IconCache.portrait(z.boss)).resizable().scaledToFit().frame(width: 34, height: 34).clipShape(Circle()).colorMultiply(open ? .white : .black).opacity(open ? 1 : 0.7) }
                    .overlay { if !open { Symbol("lacat", 24) } }
                    .overlay(alignment: .bottomTrailing) { if !done.isEmpty { Symbol("bifa", 20) } }
                    .overlay { if on { Circle().stroke(Color(red: 1, green: 0.93, blue: 0.74), lineWidth: 2.5).padding(-3).phaseAnimator([1.0, 1.1]) { v, q in v.scaleEffect(q) } animation: { _ in .easeInOut(duration: 0.8) } } }
                if !left { sign(z, open, done, on, .leading).frame(width: room, alignment: .leading) }
            }.contentShape(Rectangle())
        }.buttonStyle(CellButton()).position(x: px, y: y)
            .accessibilityElement(children: .ignore).accessibilityLabel("\(z.name), \(state)").accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }
    private func sign(_ z: ZoneDef, _ open: Bool, _ done: [Int], _ on: Bool, _ side: HorizontalAlignment) -> some View {
        VStack(alignment: side, spacing: 3) {
            Text(z.name).font(.chunky(12)).multilineTextAlignment(side == .trailing ? .trailing : .leading).lineLimit(2).minimumScaleFactor(0.7).foregroundStyle(on ? Color.gold : .white)
            if open { HStack(spacing: 3) { ForEach(1...6, id: \.self) { t in Rectangle().fill(t <= (done.max() ?? 0) ? Color.ember : .black.opacity(0.5)).frame(width: 6, height: 6).overlay(Rectangle().stroke(t <= (done.max() ?? 0) ? Color.gold : .white.opacity(0.45), lineWidth: 1)).rotationEffect(.degrees(45)) } } }
            else { Text("Închisă").font(.chunky(11, .medium)).foregroundStyle(.white.opacity(0.7)) }
        }.shadow(color: .black, radius: 1).shadow(color: .black, radius: 3).shadow(color: .black, radius: 3).opacity(open ? 1 : 0.8)
    }
    private var details: some View {
        let z = d.zone(zone), m = mission(threat), p = m.power(), mine = game.save.loadout.power, w = LootRoller.weights(m, luck: 0), open = game.save.isUnlocked(zone: zone, difficulty: difficulty), deep = kind == .adancul
        return VStack(alignment: .leading, spacing: 7) {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    kinds
                    Text(d.mission(kind).desc).font(.chunky(12, .semibold)).foregroundStyle(.white.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
                    if deep { depthStart } else {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(z.name).font(.carved(18)).foregroundStyle(Color.gold).lineLimit(1).minimumScaleFactor(0.7)
                            Text(z.desc).font(.chunky(12, .semibold)).foregroundStyle(.white.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
                            (Text(z.mechanic.name + ": ").foregroundColor(.gold) + Text(z.mechanic.desc)).font(.chunky(12, .semibold)).fixedSize(horizontal: false, vertical: true)
                            Text("Boss: \(d.boss(z.boss)?.name ?? "")").font(.chunky(12)).foregroundStyle(.white.opacity(0.8))
                        }
                        FlowRow(spacing: 4) {
                            ForEach(d.difficulties) { x in
                                let can = d.zones.contains { game.save.isUnlocked(zone: $0.id, difficulty: x.id) }
                                TabButton(text: x.name, on: difficulty == x.id, locked: !can) { difficulty = x.id; if !game.save.isUnlocked(zone: zone, difficulty: x.id) { zone = d.zones.last { game.save.isUnlocked(zone: $0.id, difficulty: x.id) }?.id ?? zone } }.disabled(!can)
                            }
                        }
                        if let t = d.difficulty(difficulty).desc { Text(t).font(.chunky(12, .semibold)).foregroundStyle(Color.ember).fixedSize(horizontal: false, vertical: true) }
                        Text("Amenințare: \(threat)").font(.chunky(13))
                        HStack(spacing: 3) {
                            ForEach(1...6, id: \.self) { k in
                                Button { threat = k } label: { Symbol("craniu", k <= threat ? 26 : 20).saturation(k <= threat ? 1 : 0).opacity(k <= threat ? 1 : 0.4).frame(maxWidth: .infinity, minHeight: 44).background(ArtFrame(k <= threat ? .danger : .tab)).overlay { if k == threat { ArtFrame(.selected) } }.contentShape(Rectangle()) }.buttonStyle(CellButton()).accessibilityLabel("Amenințare \(k)").accessibilityAddTraits(k == threat ? .isSelected : [])
                            }
                        }
                        if game.save.risksUnlocked { riskList }
                    }
                }.padding(.bottom, 10)
            }.softEdges(10)
            // ce câștigi și cât de greu e rămân mereu la vedere, deasupra butonului
            HStack(spacing: 6) {
                value("Cere putere", "\(Int(p.rounded())) / \(Int(mine.rounded()))", p > mine + 3 ? .blood : p > mine + 1 ? .gold : .leaf)
                value("Rar", "\(Int((w[.rar] ?? 0) * 100))%", Rarity.rar.color)
                value("Unic", "\(Int((w[.unic] ?? 0) * 100))%", Rarity.unic.color)
                if let y = w[.mitic], y > 0 { value("Mitic", String(format: y < 0.01 ? "%.1f%%" : "%.0f%%", y * 100).replacingOccurrences(of: ".", with: ","), Rarity.mitic.color) }
            }.framed(.inset, h: 9, v: 6)
            Button { var q = m; let s = UInt64.random(in: 1 ... .max); if deep { q = MissionConfig.depth(start, seed: s, rebirth: game.save.rebirths) } else { q.seed = s }; game.startMission(q) } label: { Text(deep ? "Coboară la etajul \(start)" : "Coboară").font(.chunky(18, .black)).lineLimit(1).minimumScaleFactor(0.7) }.buttonStyle(BlockButton(wide: true)).disabled(!open && !deep)
        }
    }
    private static let signs: [MissionKind: String] = [.drum: "viata", .supravietuire: "scut", .escorta: "inima", .vanatoare: "craniu", .labirint: "harta", .bosi: "sabie", .adancul: "jos"]
    private var kinds: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 3) {
                ForEach(d.missions) { x in
                    let can = game.save.isUnlocked(x.id), on = kind == x.id
                    Button { kind = x.id } label: {
                        Symbol(can ? Self.signs[x.id] ?? "harta" : "lacat", can ? 26 : 20).opacity(can ? 1 : 0.6).frame(maxWidth: .infinity, minHeight: 44).background(ArtFrame(on ? .tabOn : .tab)).overlay { if on { ArtFrame(.selected) } }.contentShape(Rectangle())
                    }.buttonStyle(CellButton()).disabled(!can).accessibilityLabel(x.name + (can ? "" : ", se deschide după \(Ro.count(x.after, "zonă terminată", "zone terminate"))")).accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            Text(d.mission(kind).name).font(.carved(19)).foregroundStyle(Color.gold).lineLimit(1).minimumScaleFactor(0.7)
            if let next = d.missions.first(where: { !game.save.isUnlocked($0.id) }) { Text("Următorul tip de misiune: după \(Ro.count(next.after, "zonă terminată", "zone terminate")).").font(.chunky(11, .semibold)).foregroundStyle(.white.opacity(0.7)) }
        }
    }
    private var depthStart: some View {
        let all = game.save.depthStarts
        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) { value("Record", game.save.depthRecord == 0 ? "niciunul" : "etajul \(game.save.depthRecord)", .gold); value("Primul boss", "etajul \((start - 1) / 10 * 10 + 10)", .ember) }.framed(.inset, h: 9, v: 6)
            Text("Pornește de la etajul \(start)").font(.chunky(13))
            HStack(spacing: 6) {
                Button { start = all.last { $0 < start } ?? start } label: { Symbol("stanga", 24).frame(maxWidth: .infinity, minHeight: 44).background(ArtFrame(.tab)).contentShape(Rectangle()) }.buttonStyle(CellButton()).disabled(start == all.first).opacity(start == all.first ? 0.4 : 1).accessibilityLabel("Mai sus")
                Button { start = all.first { $0 > start } ?? start } label: { Symbol("dreapta", 24).frame(maxWidth: .infinity, minHeight: 44).background(ArtFrame(.tab)).contentShape(Rectangle()) }.buttonStyle(CellButton()).disabled(start == all.last).opacity(start == all.last ? 0.4 : 1).accessibilityLabel("Mai jos")
            }
            Text("Viața, esența și săgețile trec cu tine de la un etaj la altul. După fiecare boss poți porni de acolo.").font(.chunky(12, .semibold)).foregroundStyle(.white.opacity(0.75)).fixedSize(horizontal: false, vertical: true)
        }
    }
    private var riskList: some View {
        VStack(alignment: .leading, spacing: 5) {
            let b = mission(threat).bonus()
            HStack { Text("Riscuri: \(risks.count) din \(d.rules.modes.riskMax)").font(.chunky(13)); Spacer(); if !risks.isEmpty { Text("noroc +\(Int(b.luck * 100))%  XP +\(Int((b.xp - 1) * 100))%").font(.chunky(12)).foregroundStyle(Color.leaf) } }.lineLimit(1).minimumScaleFactor(0.7)
            ForEach(d.risks) { r in
                let on = risks.contains(r.id)
                Button { if on { risks.remove(r.id) } else if risks.count < d.rules.modes.riskMax { risks.insert(r.id) } else { game.sound.play(.denied) } } label: {
                    HStack(spacing: 7) {
                        Symbol(on ? "bifa" : "plus", 20).opacity(on ? 1 : 0.55)
                        VStack(alignment: .leading, spacing: 1) { Text(r.name).font(.chunky(13)).foregroundStyle(on ? Color.gold : .white); Text(r.desc).font(.chunky(11, .semibold)).foregroundStyle(.white.opacity(0.75)).fixedSize(horizontal: false, vertical: true) }.multilineTextAlignment(.leading)
                        Spacer(minLength: 2)
                    }.padding(.horizontal, 8).padding(.vertical, 5).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).background(ArtFrame(on ? .danger : .tab)).opacity(on || risks.count < d.rules.modes.riskMax ? 1 : 0.55).contentShape(Rectangle())
                }.buttonStyle(CellButton()).accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
    private func value(_ n: String, _ v: String, _ c: Color) -> some View { VStack(alignment: .leading, spacing: 0) { Text(v).font(.chunky(16, .black)).foregroundStyle(c); Text(n).font(.chunky(11, .semibold)).foregroundStyle(.white.opacity(0.75)) }.lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine) }
}
/// Butoane pe câte rânduri e nevoie, trei pe rând.
struct FlowRow<Content: View>: View {
    var spacing: CGFloat = 4; @ViewBuilder var content: Content
    var body: some View { LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: spacing), count: 3), spacing: spacing) { content } }
}

struct MerchantView: View {
    @EnvironmentObject var game: Game
    @State private var pick: String?
    private static let relic = "relicva"
    private var sel: Item? { let s = game.save; if pick == Self.relic, s.merchant.relic != nil { return nil }; return s.merchant.items.first { $0.id == pick } ?? s.merchant.items.first }
    var body: some View {
        let s = game.save, item = sel, side: CGFloat = Style.wide ? 53 : 46, row: CGFloat = 16, gap: CGFloat = 4 // trei pe rând: toată marfa și prețurile încap
        VStack(spacing: 8) {
            PanelHeader(title: "Negustor")
            HStack(alignment: .top, spacing: 10) {
                HeroStage().frame(width: Game.stageWidth(.merchant))
                VStack(spacing: 6) {
                    ScrollView {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 3), spacing: gap) {
                            ForEach(s.merchant.items) { i in
                                let sold = s.merchant.sold.contains(i.id)
                                Button { pick = i.id } label: { VStack(spacing: 1) { ItemCell(item: i, size: side, selected: item?.id == i.id, fresh: false); if sold { Text("Vândut").font(.chunky(12)).foregroundStyle(.white.opacity(0.75)).frame(height: row) } else { CoinLabel(s.price(of: i), size: 12).frame(height: row) } } }.buttonStyle(CellButton()).opacity(sold ? 0.5 : 1)
                            }
                            if let r = s.merchant.relic { Button { pick = Self.relic } label: { VStack(spacing: 1) { RelicCell(id: r, size: side, selected: item == nil); CoinLabel(s.relicCost, size: 12).frame(height: row) } }.buttonStyle(CellButton()).accessibilityLabel(GameData.shared.relic(r)?.name ?? "Relicvă") }
                        }.padding(.horizontal, 2).padding(.top, 4).padding(.bottom, 4)
                    }.softEdges(4)
                    Button { let ok = game.save.coins >= SaveGame.rerollPrice; game.edit { $0.rerollMerchant(seed: UInt64.random(in: 1 ... .max)) }; game.sound.play(ok ? .buy : .denied); pick = nil } label: { HStack(spacing: 6) { Text("Marfă nouă"); CoinLabel(SaveGame.rerollPrice, size: 13) } }.buttonStyle(BlockButton(color: .edge, dark: false, wide: true)).disabled(s.coins < SaveGame.rerollPrice)
                }.frame(maxWidth: .infinity).slab(9)
                Group {
                    if let i = item { offer(i) } else if let r = s.merchant.relic, let def = GameData.shared.relic(r) {
                        VStack(alignment: .leading, spacing: 8) {
                            RelicInfo(relic: def); Spacer(minLength: 0)
                            Button { game.edit { $0.buyRelic() }; game.sound.play(.relicFound); pick = nil } label: { price(s.relicCost, s.coins) }.buttonStyle(BlockButton(wide: true)).disabled(s.coins < s.relicCost)
                        }
                    }
                }.frame(width: Style.wide ? 240 : 210).frame(maxHeight: .infinity).slab(10)
            }
        }.padding(.vertical, 10).foregroundStyle(.white)
            .onAppear { game.present(sel) }.onChange(of: sel?.id) { game.present(sel) }
    }
    private func offer(_ i: Item) -> some View {
        let s = game.save, sold = s.merchant.sold.contains(i.id), cost = s.price(of: i)
        return VStack(alignment: .leading, spacing: 7) {
            ItemTitle(item: i)
            ScrollView { VStack(alignment: .leading, spacing: 8) { Text("Față de ce porți").font(.chunky(11, .semibold)).foregroundStyle(.white.opacity(0.7)); ItemInfo(item: i); RunePreview(item: i) }.padding(.bottom, 12) }.softEdges(12)
            Button { game.edit { $0.buy(i.id) }; game.sound.play(.buy) } label: { if sold { Text("Vândut") } else { price(cost, s.coins) } }.buttonStyle(BlockButton(wide: true)).disabled(sold || s.coins < cost)
        }
    }
    private func price(_ n: Int, _ have: Int) -> some View { HStack(spacing: 6) { Text(have < n ? "Prea scump" : "Cumpără"); CoinLabel(n, size: 14) } }
}
