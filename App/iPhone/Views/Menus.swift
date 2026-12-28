import SwiftUI
import VatraCore
import VatraVoxel

struct TitleView: View {
    @EnvironmentObject var game: Game
    var body: some View {
        ZStack {
            LinearGradient(colors: [.black.opacity(0.75), .black.opacity(0.15), .black.opacity(0.65)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            VStack(spacing: 10) {
                Spacer()
                VoxelLogo()
                Text("Jarul din Adânc").font(.chunky(20, .bold)).foregroundStyle(.white.opacity(0.9))
                Spacer()
                Button { game.play() } label: { Text(game.save.tutorialDone ? "Continuă" : "Începe").font(.chunky(22, .black)).frame(minWidth: 180) }.buttonStyle(BlockButton())
                if game.readOnly { Text("Progresul tău e făcut cu o versiune mai nouă a jocului. Instaleaz-o din nou: aici poți juca, dar nu se salvează nimic.").font(.chunky(13)).foregroundStyle(Color.gold).multilineTextAlignment(.center).frame(maxWidth: 460) }
                HStack(spacing: 22) {
                    if game.save.tutorialDone { Text("Nivel \(game.save.level)"); CoinLabel(game.save.coins, size: 14) }
                    Button { game.panel = .settings } label: { Label("Setări", systemImage: "gearshape.fill") }.frame(minHeight: 44)
                }.font(.chunky(14)).foregroundStyle(.white.opacity(0.85)).padding(.bottom, 8)
            }
        }
    }
}
struct LoadingView: View {
    @EnvironmentObject var game: Game
    var body: some View {
        ZStack {
            Color.ink.ignoresSafeArea()
            VStack(spacing: 8) {
                Text(game.loading.title).font(.chunky(34, .black)).foregroundStyle(Color.ember)
                Text(game.loading.subtitle).font(.chunky(16, .semibold)).foregroundStyle(.white.opacity(0.8))
                Text(game.loading.tip).font(.chunky(14, .medium)).foregroundStyle(.white.opacity(0.6)).padding(.top, 26).multilineTextAlignment(.center)
            }.padding()
        }
    }
}
struct PauseView: View {
    @EnvironmentObject var game: Game
    @State private var confirm = false
    var body: some View {
        VStack(spacing: 14) {
            Text("Pauză").font(.chunky(28, .black)).foregroundStyle(Color.ember)
            Button("Continuă") { game.close() }.buttonStyle(BlockButton(wide: true))
            Button("Inventar") { game.panel = .inventory }.buttonStyle(BlockButton(color: .edge, dark: false, wide: true))
            Button("Setări") { game.panel = .settings }.buttonStyle(BlockButton(color: .edge, dark: false, wide: true))
            if game.sim.mode == .tutorial { Button("Sari peste tutorial") { game.skipTutorial() }.buttonStyle(BlockButton(color: .edge, dark: false, wide: true)) }
            else { Button(confirm ? "Sigur? Prada rămâne la tine" : "Înapoi în tabără") { if confirm { game.abandon() } else { confirm = true } }.buttonStyle(BlockButton(color: confirm ? .blood : .edge, dark: false, wide: true)) }
        }.frame(width: 300).slab(20)
    }
}
struct ResultView: View {
    @EnvironmentObject var game: Game
    var body: some View {
        ZStack {
            Color.ink.opacity(0.86).ignoresSafeArea()
            if let r = game.result {
                VStack(spacing: 12) {
                    Text(r.tutorial ? "Ești gata de drum" : r.victory ? "Vatra arde din nou" : r.left ? "Înapoi la suprafață" : "Jarul s-a stins").font(.chunky(32, .black)).foregroundStyle(r.victory || r.left ? Color.ember : .blood)
                    Text(r.tutorial ? "Tabăra te așteaptă: hartă, fierar, negustor." : r.victory ? GameData.shared.zone(r.mission.zone).name : "Tot ce ai adunat rămâne la tine.").font(.chunky(15, .semibold)).foregroundStyle(.white.opacity(0.75))
                    HStack(spacing: 26) {
                        stat("XP", "+\(r.xp)"); stat("Monede", "+\(r.coins)"); stat("Dușmani", "\(r.kills)"); stat("Timp", String(format: "%d:%02d", Int(r.time) / 60, Int(r.time) % 60))
                        if r.levels > 0 { stat("Niveluri", "+\(r.levels)") }
                    }.slab()
                    if !r.items.isEmpty || !r.relics.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) { ForEach(r.relics, id: \.self) { RelicCell(id: $0, size: 60) }; ForEach(r.items) { ItemCell(item: $0, size: 60) } }.padding(4)
                        }.frame(maxWidth: 560).fixedSize(horizontal: r.items.count + r.relics.count < 8, vertical: true)
                    }
                    HStack(spacing: 14) {
                        Button("În tabără") { game.enterCamp() }.buttonStyle(BlockButton())
                        if !r.tutorial { Button(r.victory ? "Încă o dată" : "Încearcă din nou") { var m = r.mission; m.seed = UInt64.random(in: 1 ... .max); game.startMission(m) }.buttonStyle(BlockButton(color: .edge, dark: false)) }
                    }.padding(.top, 6)
                }.foregroundStyle(.white).padding()
            }
        }
    }
    private func stat(_ n: String, _ v: String) -> some View { VStack(spacing: 2) { Text(v).font(.chunky(20, .black)).monospacedDigit(); Text(n).font(.chunky(12, .semibold)).foregroundStyle(.white.opacity(0.6)) } }
}
struct SettingsView: View {
    @EnvironmentObject var game: Game
    var body: some View {
        VStack(spacing: 10) {
            PanelHeader(title: "Setări", coins: false)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        label("Calitate grafică"); Spacer()
                        Picker("Calitate", selection: $game.settings.quality) { ForEach(0..<Quality.all.count, id: \.self) { Text(Quality.all[$0].name).tag($0) } }.pickerStyle(.segmented).frame(width: 290).padTarget(adjust: { game.settings.quality = max(0, min(Quality.all.count - 1, game.settings.quality + Int($0))) })
                    }
                    Toggle(isOn: $game.settings.reduceEffects) { label("Efecte reduse", "Mai puține particule, fără opriri scurte la lovituri") }.padTarget { game.settings.reduceEffects.toggle() }
                    slider("Tremurul camerei", $game.settings.shake)
                    slider("Volum sunete", $game.settings.sound)
                    slider("Volum muzică", $game.settings.music)
                    Toggle(isOn: $game.settings.haptics) { label("Vibrații") }.padTarget { game.settings.haptics.toggle() }
                    Toggle(isOn: $game.settings.numbers) { label("Cifre de daune") }.padTarget { game.settings.numbers.toggle() }
                    if game.screen == .title || game.sim.mode == .camp { Button("Joacă din nou tutorialul") { game.startTutorial() }.buttonStyle(BlockButton(color: .edge, dark: false)) }
                    Text("Vatra, versiunea \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"). Grafica, sunetele și muzica sunt generate din cod.").font(.chunky(12, .medium)).foregroundStyle(.white.opacity(0.5))
                }.padding(6).tint(.ember)
            }.slab()
        }.frame(maxWidth: 620).padding(.vertical, 12).foregroundStyle(.white)
    }
    private func label(_ t: String, _ s: String? = nil) -> some View { VStack(alignment: .leading, spacing: 1) { Text(t).font(.chunky(16)); if let s { Text(s).font(.chunky(12, .medium)).foregroundStyle(.white.opacity(0.6)) } } }
    private func slider(_ t: String, _ b: Binding<Double>) -> some View { HStack { label(t); Spacer(); Slider(value: b, in: 0...1).frame(width: 290).padTarget(adjust: { b.wrappedValue = max(0, min(1, b.wrappedValue + $0 * 0.1)) }).accessibilityLabel(t) } }
}

struct MapView: View {
    @EnvironmentObject var game: Game
    @State private var zone = "galerii"
    @State private var difficulty = "scanteie"
    @State private var threat = 1
    private let d = GameData.shared
    var body: some View {
        VStack(spacing: 10) {
            PanelHeader(title: "Hartă")
            HStack(alignment: .top, spacing: 12) {
                ScrollView { VStack(spacing: 8) { ForEach(d.zones) { zoneCard($0) } } }.frame(maxWidth: 330)
                details.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).slab(14)
            }
        }.padding(.vertical, 12).foregroundStyle(.white).onAppear(perform: pick)
    }
    private func pick() {
        // pornește de la cea mai adâncă zonă deblocată
        for x in d.difficulties where d.zones.contains(where: { game.save.isUnlocked(zone: $0.id, difficulty: x.id) }) { difficulty = x.id }
        let open = d.zones.filter { game.save.isUnlocked(zone: $0.id, difficulty: difficulty) }
        zone = open.last?.id ?? "galerii"
        threat = (1...6).last { mission($0).power() <= game.save.loadout.power + 1 } ?? 1
    }
    private func mission(_ t: Int) -> MissionConfig { MissionConfig(zone: zone, difficulty: difficulty, threat: t, seed: 1) }
    private func zoneCard(_ z: ZoneDef) -> some View {
        let open = game.save.isUnlocked(zone: z.id, difficulty: difficulty), on = z.id == zone, t = Theme.of(z.id)
        let done = (1...6).filter { game.save.completed["\(z.id)-\(difficulty)-\($0)"] != nil }.max()
        return Button { zone = z.id; game.haptics.tap() } label: {
            HStack(spacing: 10) {
                Image(uiImage: IconCache.boss(z.boss)).resizable().scaledToFit().frame(width: 50, height: 50).colorMultiply(open ? .white : .black).opacity(open ? 1 : 0.6)
                VStack(alignment: .leading, spacing: 2) {
                    Text(z.name).font(.chunky(16)).lineLimit(1).minimumScaleFactor(0.8)
                    Text(open ? (done.map { "Terminată la amenințarea \($0)" } ?? "Neterminată") : "Termină zona dinainte").font(.chunky(12, .medium)).foregroundStyle(.white.opacity(0.75))
                }
                Spacer(minLength: 0)
                if !open { Image(systemName: "lock.fill") }
            }.padding(8).frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: 9).fill(LinearGradient(colors: [tint(t.wall).opacity(open ? 0.9 : 0.3), tint(t.fog)], startPoint: .leading, endPoint: .trailing)))
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(on ? .white : Color.edge, lineWidth: on ? 3 : 1.5))
        }.buttonStyle(.plain).disabled(!open)
    }
    private func tint(_ c: F3) -> Color { Color(red: Double(c.x.squareRoot()), green: Double(c.y.squareRoot()), blue: Double(c.z.squareRoot())) }
    @ViewBuilder private var details: some View {
        let z = d.zone(zone), m = mission(threat), p = m.power(), mine = game.save.loadout.power, w = LootRoller.weights(m, luck: 0)
        ScrollView {
            VStack(alignment: .leading, spacing: 11) {
                Text(z.desc).font(.chunky(15, .semibold))
                HStack(spacing: 8) {
                    ForEach(d.difficulties) { x in
                        let open = d.zones.contains { game.save.isUnlocked(zone: $0.id, difficulty: x.id) }
                        Button { difficulty = x.id; if !game.save.isUnlocked(zone: zone, difficulty: x.id) { zone = d.zones.last { game.save.isUnlocked(zone: $0.id, difficulty: x.id) }?.id ?? zone } } label: { HStack(spacing: 4) { if !open { Image(systemName: "lock.fill").font(.caption) }; Text(x.name) } }
                            .buttonStyle(BlockButton(color: difficulty == x.id ? .ember : .edge, dark: difficulty == x.id, wide: true)).disabled(!open)
                    }
                }
                HStack(spacing: 6) {
                    Text("Amenințare").font(.chunky(14)).fixedSize()
                    ForEach(1...6, id: \.self) { k in
                        Button { threat = k } label: { Text("\(k)").font(.chunky(16)).frame(maxWidth: .infinity, minHeight: 40).background(RoundedRectangle(cornerRadius: 6).fill(k <= threat ? Color.blood.opacity(0.45 + Double(k) * 0.09) : Color.ink)).overlay(RoundedRectangle(cornerRadius: 6).stroke(k == threat ? .white : Color.edge, lineWidth: 2)) }.buttonStyle(.plain).accessibilityLabel("Amenințare \(k)")
                    }
                }
                HStack(spacing: 18) {
                    value("Putere cerută", String(Int(p.rounded())), p > mine + 3 ? .blood : p > mine + 1 ? .gold : .leaf)
                    value("Puterea ta", String(Int(mine.rounded())), .white)
                    value("Pradă rară", "\(Int((w[.rar] ?? 0) * 100))%", Rarity.rar.color)
                    value("Pradă unică", "\(Int((w[.unic] ?? 0) * 100))%", Rarity.unic.color)
                }
                Button { var q = m; q.seed = UInt64.random(in: 1 ... .max); game.startMission(q) } label: { Text("Coboară").font(.chunky(19, .black)) }.buttonStyle(BlockButton(wide: true)).disabled(!game.save.isUnlocked(zone: zone, difficulty: difficulty)).padding(.bottom, 6)
            }
        }
    }
    private func value(_ n: String, _ v: String, _ c: Color) -> some View { VStack(alignment: .leading, spacing: 1) { Text(v).font(.chunky(20, .black)).foregroundStyle(c); Text(n).font(.chunky(11, .semibold)).foregroundStyle(.white.opacity(0.65)).lineLimit(1).minimumScaleFactor(0.8) } }
}

struct MerchantView: View {
    @EnvironmentObject var game: Game
    @State private var pick: String?
    var body: some View {
        let s = game.save, sel = s.merchant.items.first { $0.id == pick } ?? s.merchant.items.first
        VStack(spacing: 10) {
            PanelHeader(title: "Negustor")
            HStack(alignment: .top, spacing: 12) {
                VStack(spacing: 10) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                        ForEach(s.merchant.items) { i in
                            let sold = s.merchant.sold.contains(i.id)
                            Button { pick = i.id } label: { VStack(spacing: 4) { ItemCell(item: i, size: 66, selected: sel?.id == i.id, fresh: false); if sold { Text("Vândut").font(.chunky(13)).foregroundStyle(.white.opacity(0.6)) } else { CoinLabel(SaveGame.price(i), size: 13) } } }.buttonStyle(.plain).opacity(sold ? 0.45 : 1)
                        }
                    }
                    HStack(spacing: 10) {
                        if let r = s.merchant.relic, let def = GameData.shared.relic(r) {
                            Button { game.edit { $0.buyRelic() }; game.sound.play(.relicFound) } label: { HStack(spacing: 8) { Image(uiImage: IconCache.relic(r)).resizable().scaledToFit().frame(width: 32, height: 32); VStack(alignment: .leading, spacing: 1) { Text(def.name).font(.chunky(13)).lineLimit(1).minimumScaleFactor(0.75); CoinLabel(SaveGame.relicPrice, size: 12) } } }.buttonStyle(BlockButton(color: .edge, dark: false, wide: true)).disabled(s.coins < SaveGame.relicPrice)
                        }
                        Button { let ok = game.save.coins >= SaveGame.rerollPrice; game.edit { $0.rerollMerchant(seed: UInt64.random(in: 1 ... .max)) }; game.sound.play(ok ? .buy : .denied); pick = nil } label: { VStack(spacing: 1) { Text("Marfă nouă").font(.chunky(13)); CoinLabel(SaveGame.rerollPrice, size: 12) } }.buttonStyle(BlockButton(color: .edge, dark: false)).fixedSize().disabled(s.coins < SaveGame.rerollPrice)
                    }
                }.frame(maxWidth: 400).slab()
                if let i = sel {
                    VStack(alignment: .leading, spacing: 8) {
                        ScrollView { VStack(alignment: .leading, spacing: 9) { ItemInfo(item: i); RunePreview(item: i) } }
                        let sold = s.merchant.sold.contains(i.id), price = SaveGame.price(i)
                        Button { game.edit { $0.buy(i.id) }; game.sound.play(.buy) } label: { HStack { Text(sold ? "Vândut" : s.coins < price ? "Nu ai destule monede" : "Cumpără"); if !sold { Text("\(price)") } } }.buttonStyle(BlockButton(wide: true)).disabled(sold || s.coins < price).padding(.bottom, 4)
                    }.frame(maxWidth: .infinity, alignment: .leading).slab()
                }
            }
        }.padding(.vertical, 12).foregroundStyle(.white)
    }
}
