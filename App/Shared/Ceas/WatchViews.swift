import SwiftUI
import VatraCore
import VatraVoxel

struct WatchRoot: View {
    @EnvironmentObject var game: WatchGame
    var body: some View {
        switch game.screen {
        case .menu:
            switch game.page {
            case nil: MenuView()
            case .gear: GearView().overlay(alignment: .topLeading) { BackButton(to: nil) }
            case .options: OptionsView().overlay(alignment: .topLeading) { BackButton(to: nil) }
            case .health: HealthView().overlay(alignment: .topLeading) { BackButton(to: .options) }
            case .gestures: GesturesView().overlay(alignment: .topLeading) { BackButton(to: .options) }
            }
        case .remind: RemindView()
        case .loading: VStack(spacing: 8) { VoxelLogo(unit: 5); Text(game.loadingText).font(.chunky(14)).foregroundStyle(.white.opacity(0.85)) }.frame(maxWidth: .infinity, maxHeight: .infinity).background(WatchBackdrop())
        case .arena: ArenaView()
        case .result: ArenaResultView()
        }
    }
}

/// Înapoi, în colțul din stânga sus, lângă ora sistemului.
struct BackButton: View {
    @EnvironmentObject var game: WatchGame
    let to: WatchGame.Page?
    var body: some View { Button { game.page = to } label: { Symbol("stanga", 20).frame(width: 50, height: 44).contentShape(Rectangle()) }.buttonStyle(CellButton()).padding(.leading, 12).padding(.top, 2).ignoresSafeArea().accessibilityLabel("Înapoi") }
}
/// Fundalul comun: piatră închisă, cu lumina jarului de sus.
struct WatchBackdrop: View { var body: some View { LinearGradient(colors: [Color(red: 0.24, green: 0.12, blue: 0.09), Color.ink, .black], startPoint: .top, endPoint: .bottom).ignoresSafeArea() } }

/// Prima pagină încape întreagă pe orice ceas; restul e mai jos, pe a doua.
struct MenuView: View {
    @EnvironmentObject var game: WatchGame
    var body: some View {
        GeometryReader { g in
            ScrollView {
                VStack(spacing: 0) {
                    // pagina ține până la marginea ecranului, ca rândul următor să nu apară tăiat
                    main(g.size.height).frame(height: g.size.height + g.safeAreaInsets.bottom, alignment: .top).overlay(alignment: .bottom) { Symbol("jos", 13).opacity(0.55).padding(.bottom, 7).accessibilityHidden(true) }
                    more.padding(.top, 6).padding(.bottom, 14)
                }.foregroundStyle(.white).padding(.horizontal, 5)
            }.scrollIndicators(.hidden).onAppear { game.insets = g.safeAreaInsets }
        }.background(WatchBackdrop())
    }
    private func main(_ h: CGFloat) -> some View {
        let s = game.view, gap: CGFloat = h < 175 ? 3 : 5, row: CGFloat = max(34, min(46, (h - 48 - gap * 3) / 3))
        return VStack(spacing: gap) {
            Button { game.page = .gear } label: {
                HStack(spacing: 6) {
                    Image(uiImage: IconCache.small(s.loadout)).resizable().scaledToFit().padding(3).frame(width: 46, height: 46).background(ArtFrame(.unique))
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Nivel \(s.level)").font(.carved(15)).foregroundStyle(Color.gold)
                        HStack(spacing: 7) { HStack(spacing: 2) { Symbol("sabie", 15); Text("\(Int(s.loadout.power.rounded()))").font(.chunky(13)) }; CoinLabel(s.coins, size: 13) }
                    }.lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                }.frame(height: 48)
            }.buttonStyle(CellButton()).accessibilityLabel("Echipament. Nivel \(s.level), putere \(Int(s.loadout.power.rounded())), monede \(s.coins)")
            Button { game.startArena() } label: { HStack(spacing: 6) { Symbol("sabie", 24); Text(game.deep ? "Etajul \(game.startFloor)" : "Luptă").font(.chunky(19, .black)).lineLimit(1).minimumScaleFactor(0.7) } .frame(maxWidth: .infinity, minHeight: row) }.buttonStyle(WatchButton(kind: .primary, down: .primaryDown))
            stepper("stanga", "dreapta", row, "zona", { game.nextZone(-1) }, { game.nextZone() }, enabled: game.openZones.count > 1 && !game.deep) {
                Text(game.deep ? "Adâncul fără Sfârșit" : GameData.shared.zone(game.zone).name).font(.chunky(13)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.65)
            }
            stepper("jos", "sus", row, "amenințarea", { game.threat = max(1, game.threat - 1) }, { game.threat = min(6, game.threat + 1) }, enabled: !game.deep) {
                if game.deep { Text(game.view.depthRecord == 0 ? "Fără record încă" : "Record: etajul \(game.view.depthRecord)").font(.chunky(13)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7) } else { VStack(spacing: 2) {
                    HStack(spacing: 2) { ForEach(1...6, id: \.self) { k in Symbol("craniu", 13).saturation(k <= game.threat ? 1 : 0).opacity(k <= game.threat ? 1 : 0.3) } }
                    Text("Amenințare \(game.threat)").font(.chunky(10, .semibold)).foregroundStyle(.white.opacity(0.85)).lineLimit(1).minimumScaleFactor(0.8)
                } }
            }
        }
    }
    private var more: some View {
        let s = game.view
        return VStack(spacing: 6) {
            if s.rebirths > 0 || s.ashEarned > 0 { line("cenusa", s.rebirths > 0 ? "Viața \(s.rebirths + 1)" : "Cenușă", s.ashFree > 0 ? "\(s.ashFree) de pus" : "\(s.ashEarned)") }
            if game.deepOpen { Button { game.nextMode() } label: { line("harta", "Mod", game.deep ? "Adâncul" : "Arene") }.buttonStyle(CellButton()).accessibilityHint("Schimbă între arene și Adânc") }
            if game.openDifficulties.count > 1, !game.deep { Button { game.nextDifficulty() } label: { line("esenta", "Dificultate", GameData.shared.difficulty(game.difficulty).name) }.buttonStyle(CellButton()).accessibilityHint("Schimbă dificultatea") }
            Button { game.buyChest() } label: { HStack(spacing: 6) { Symbol("moneda", 20); Text("Cufăr").font(.chunky(14)); Spacer(minLength: 0); CoinLabel(game.chestPrice, size: 13) }.padding(.horizontal, 11).frame(maxWidth: .infinity, minHeight: 44).background(ArtFrame(.stone)) }.buttonStyle(CellButton()).opacity(s.coins < game.chestPrice ? 0.5 : 1)
            if let i = game.lastChest { HStack(spacing: 6) { ItemCell(item: i, size: 40); Text(i.name()).font(.chunky(12)).foregroundStyle(i.rarity.color).lineLimit(2); Spacer(minLength: 0) } }
            if !s.secrets.isEmpty { line("stea", "Secrete", "\(s.secrets.count) din \(GameData.shared.secrets.items.count)") }
            Button { game.page = .options } label: { line("rotita", "Opțiuni", "") }.buttonStyle(CellButton())
            HStack(spacing: 5) { Symbol(game.unsent == 0 ? "bifa" : "ceas", 14); Text(game.unsent == 0 ? "Sincronizat cu telefonul" : "Așteaptă telefonul: \(game.unsent)").font(.chunky(11, .medium)).foregroundStyle(.white.opacity(0.75)) }.lineLimit(2).multilineTextAlignment(.center)
        }
    }
    private func stepper<L: View>(_ a: String, _ b: String, _ h: CGFloat, _ what: String, _ back: @escaping () -> Void, _ next: @escaping () -> Void, enabled: Bool, @ViewBuilder _ label: () -> L) -> some View {
        HStack(spacing: 0) {
            if enabled { arrow(a, h, "Înapoi, \(what)", back) }
            label().frame(maxWidth: .infinity)
            if enabled { arrow(b, h, "Înainte, \(what)", next) }
        }.padding(.horizontal, 2).frame(height: h).background(ArtFrame(.plate))
    }
    private func arrow(_ s: String, _ h: CGFloat, _ l: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { Symbol(s, 19).frame(width: 40, height: h).contentShape(Rectangle()) }.buttonStyle(CellButton()).accessibilityLabel(l) }
    private func line(_ i: String, _ t: String, _ v: String) -> some View { HStack(spacing: 6) { Symbol(i, 20); Text(t).font(.chunky(14)); Spacer(minLength: 0); Text(v).font(.chunky(13)).foregroundStyle(Color.gold) }.lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 11).frame(maxWidth: .infinity, minHeight: 44).background(ArtFrame(.stone)) }
}
struct WatchButton: ButtonStyle {
    var kind = UIArt.Frame.stone, down = UIArt.Frame.stoneDown
    func makeBody(configuration c: Configuration) -> some View { c.label.foregroundStyle(Color(red: 1, green: 0.97, blue: 0.9)).shadow(color: .black.opacity(0.8), radius: 0, x: 0, y: 1).background(ArtFrame(c.isPressed ? down : kind)).contentShape(Rectangle()).scaleEffect(c.isPressed ? 0.97 : 1) }
}

/// Echipamentul pe un singur ecran: locul sus, obiectul mare la mijloc, răsfoire cu săgețile sau coroana.
struct GearView: View {
    @EnvironmentObject var game: WatchGame
    @State private var slot = Slot.melee
    @State private var turn = 0.0
    private var list: [Item] { game.view.inventory.filter { $0.definition().slot == slot }.sorted { ($0.power, $0.rarity) > ($1.power, $1.rarity) } }
    var body: some View {
        let s = game.view, l = list, n = max(1, l.count), k = ((Int(turn.rounded()) % n) + n) % n, on = s.equippedItem(slot)
        GeometryReader { g in
            let cell = min(44, (g.size.width - 60) / 3), big = max(44, min(92, g.size.height - cell - 106))
            VStack(spacing: 4) {
                HStack(spacing: 4) { ForEach(Slot.allCases, id: \.self) { x in Button { slot = x; show(x) } label: { ItemCell(item: s.equippedItem(x), size: cell, selected: x == slot) }.buttonStyle(CellButton()) } }
                if l.indices.contains(k) {
                    let i = l[k], worn = i.id == on.id
                    HStack(spacing: 2) {
                        Button { turn -= 1 } label: { Symbol("stanga", 20).frame(width: 34, height: big).contentShape(Rectangle()) }.buttonStyle(CellButton()).accessibilityLabel("Obiectul dinainte")
                        ItemCell(item: i, size: big, equipped: worn, fresh: false)
                        Button { turn += 1 } label: { Symbol("dreapta", 20).frame(width: 34, height: big).contentShape(Rectangle()) }.buttonStyle(CellButton()).accessibilityLabel("Obiectul următor")
                    }
                    Text(i.name()).font(.chunky(15)).foregroundStyle(i.rarity.color).lineLimit(1).minimumScaleFactor(0.6)
                    if let x = StatLine.compare(i, from: s.loadout, to: s.loadout.replacing(i)).first {
                        let up = x.new > x.old + 0.04, down = x.new < x.old - 0.04
                        HStack(spacing: 4) { Text("\(x.name) \(Int(x.new.rounded()))").font(.chunky(13)); if up || down { Symbol(up ? "sus" : "jos", 14); Text("\(Int(abs(x.new - x.old).rounded()))").font(.chunky(13)).foregroundStyle(up ? Color.leaf : .blood) } }.monospacedDigit().frame(height: 16)
                    }
                    if worn { HStack(spacing: 4) { Symbol("bifa", 18); Text("Echipat").font(.chunky(14)).foregroundStyle(Color.leaf) }.frame(maxWidth: .infinity, minHeight: 38) }
                    else { Button { game.equip(i) } label: { Text("Echipează").font(.chunky(15)).frame(maxWidth: .infinity, minHeight: 38) }.buttonStyle(WatchButton(kind: .primary, down: .primaryDown)) }
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity).foregroundStyle(.white).padding(.horizontal, 5)
        }
        .background(CrownCatcher { turn += Double($0) }).background(WatchBackdrop())
        .onAppear { show(slot) }
    }
    /// Pornește de la obiectul purtat.
    private func show(_ s: Slot) { let on = game.view.equippedItem(s).id; turn = Double(game.view.inventory.filter { $0.definition().slot == s }.sorted { ($0.power, $0.rarity) > ($1.power, $1.rarity) }.firstIndex { $0.id == on } ?? 0) }
}
struct OptionsView: View {
    @EnvironmentObject var game: WatchGame
    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                action("mana", "Gesturi") { game.page = .gestures }
                action("stea", "Reia tutorialul") { game.startLesson() }
                choice("mana", "Mâna", game.options.leftHand ? "Stânga" : "Dreapta") { game.options.leftHand.toggle() }
                choice("tinta", "Sensibilitate", WatchOptions.names[min(2, max(0, game.options.sensitivity))]) { game.options.sensitivity = (game.options.sensitivity + 1) % 3 }
                toggle("esenta", "Buton mare", \.bigButton, "Relicva, pe un buton")
                toggle("timp", "Pilot automat", \.autopilot, "Eroul merge singur")
                toggle("mana", "Al doilea deget", \.secondFinger, "Pornește relicva")
                toggle("sunet", "Sunete", \.sound)
                toggle("fulger", "Economie", \.saver, "30 de cadre, nu 60")
                action("rotita", "Diagnostic") { game.page = .health }
            }.foregroundStyle(.white).padding(.horizontal, 6).padding(.bottom, 14)
        }.background(WatchBackdrop())
    }
    private func label(_ s: String, _ t: String, _ sub: String?) -> some View { HStack(spacing: 6) { Symbol(s, 20); VStack(alignment: .leading, spacing: 0) { Text(t).font(.chunky(15)); if let sub { Text(sub).font(.chunky(12, .medium)).foregroundStyle(.white.opacity(0.75)) } }.lineLimit(1).minimumScaleFactor(0.75); Spacer(minLength: 0) } }
    private func row<L: View>(_ f: @escaping () -> Void, @ViewBuilder _ l: () -> L) -> some View { let c = HStack(spacing: 4) { l() }.padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 46).background(ArtFrame(.stone)).contentShape(Rectangle()); return Button { f(); game.play(.tick) } label: { c }.buttonStyle(CellButton()) }
    private func action(_ s: String, _ t: String, _ f: @escaping () -> Void) -> some View { row(f) { label(s, t, nil); Symbol("dreapta", 15).opacity(0.7) } }
    private func choice(_ s: String, _ t: String, _ v: String, _ f: @escaping () -> Void) -> some View { row(f) { label(s, t, nil); Text(v).font(.chunky(14)).foregroundStyle(Color.gold).lineLimit(1).fixedSize() } }
    private func toggle(_ s: String, _ t: String, _ k: WritableKeyPath<WatchOptions, Bool>, _ sub: String? = nil) -> some View {
        let on = game.options[keyPath: k]
        return row({ game.options[keyPath: k].toggle() }) {
            label(s, t, sub)
            ZStack(alignment: on ? .trailing : .leading) { ArtFrame(.track).frame(width: 42, height: 24); Rectangle().fill(on ? Color.ember : .gray).frame(width: 17, height: 17).overlay(Rectangle().stroke(Color.ink, lineWidth: 2)).padding(.horizontal, 3) }
        }.accessibilityValue(on ? "Pornit" : "Oprit")
    }
}

/// Cum a mers ultima luptă pe ceasul acesta.
struct HealthView: View {
    @EnvironmentObject var game: WatchGame
    var body: some View {
        let h = game.health, p = h.pace
        ScrollView {
            VStack(spacing: 5) {
                Text("Ultima luptă").font(.carved(16)).foregroundStyle(Color.gold)
                if p.frames == 0 { Text("Joacă o luptă, apoi revino aici.").font(.chunky(14)).multilineTextAlignment(.center).padding(.vertical, 10) } else {
                    row("Cadre pe secundă", String(format: "%.0f din %d", p.fps, p.step.fps))
                    row("Cel mai lent cadru", "\(Int((p.worst * 1000).rounded())) ms")
                    row("Cadre întârziate", String(format: "%.1f%%", 100 * Double(p.slow) / Double(p.frames)))
                    row("Efecte", p.step.name)
                    row("Încărcare", String(format: "%.1f s", h.load))
                    row("Imagini", "\(h.bytes / 1_048_576) MB")
                }
                row("Memorie", Self.memory.map { "\($0) MB" } ?? "necunoscută")
                row("Baterie", h.battery.map { "\(Int(($0 * 100).rounded()))% în \(Int(h.minutes.rounded())) min" } ?? "doar pe ceas")
            }.foregroundStyle(.white).padding(.horizontal, 6).padding(.bottom, 14)
        }.background(WatchBackdrop())
    }
    private func row(_ t: String, _ v: String) -> some View { HStack(spacing: 5) { Text(t).foregroundStyle(.white.opacity(0.8)); Spacer(minLength: 0); Text(v).foregroundStyle(Color.gold).monospacedDigit() }.font(.chunky(13)).lineLimit(1).minimumScaleFactor(0.75).padding(.horizontal, 9).frame(maxWidth: .infinity, minHeight: 28).background(ArtFrame(.track)) }
    /// Memoria folosită de aplicație, în MB.
    private static var memory: Int? {
        var i = task_vm_info_data_t(), n = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let k = withUnsafeMutablePointer(to: &i) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &n) } }
        return k == KERN_SUCCESS ? Int(i.phys_footprint / 1_048_576) : nil
    }
}

struct ArenaResultView: View {
    @EnvironmentObject var game: WatchGame
    var body: some View {
        GeometryReader { g in
            if let r = game.result {
                let small = g.size.height < 190
                VStack(spacing: small ? 3 : 6) {
                    CarvedTitle(r.floor > 0 ? "Etajul \(r.floor)" : r.won ? "Victorie" : r.left ? "Ai ieșit" : "Ai căzut", small ? 20 : 23, cold: !r.won && !r.left)
                    HStack(spacing: 12) { HStack(spacing: 3) { Symbol("putere", 18); Text("+\(r.xp)").font(.chunky(14)) }; CoinLabel(r.coins, size: 14); HStack(spacing: 3) { Symbol("craniu", 18); Text("\(r.kills)").font(.chunky(14)) } }
                    if r.record { Text("Record nou").font(.chunky(14)).foregroundStyle(Color.gold) }
                    if !r.items.isEmpty || !r.relics.isEmpty { HStack(spacing: 5) { ForEach(r.relics.prefix(1), id: \.self) { RelicCell(id: $0, size: small ? 40 : 48) }; ForEach(r.items.prefix(3)) { ItemCell(item: $0, size: small ? 40 : 48, fresh: false) } } }
                    else { Text("\(Ro.count(r.kills, "dușman", "dușmani")) în \(Int(r.time) / 60):\(String(format: "%02d", Int(r.time) % 60))").font(.chunky(12, .medium)).foregroundStyle(.white.opacity(0.8)) }
                    Button { game.startArena() } label: { Text(r.floor > 0 ? "Coboară iar" : "Încă o arenă").font(.chunky(16)).frame(maxWidth: .infinity, minHeight: 40) }.buttonStyle(WatchButton(kind: .primary, down: .primaryDown))
                    Button { game.screen = .menu } label: { Text("Meniu").font(.chunky(15)).frame(maxWidth: .infinity, minHeight: 36) }.buttonStyle(WatchButton())
                }.frame(maxWidth: .infinity, maxHeight: .infinity).foregroundStyle(.white).padding(.horizontal, 6)
            }
        }.background(WatchBackdrop())
    }
}
