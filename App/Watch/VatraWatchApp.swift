import SpriteKit
import SwiftUI
import VatraCore
import VatraVoxel

@main struct VatraWatchApp: App {
    @StateObject private var game = WatchGame()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup { WatchRoot().environmentObject(game) }
            .onChange(of: phase) { _, p in if p == .active { game.wake() } else { game.sleep() } }
    }
}

struct WatchRoot: View {
    @EnvironmentObject var game: WatchGame
    var body: some View {
        switch game.screen {
        case .menu: MenuView()
        case .loading: VStack(spacing: 8) { VoxelLogo(unit: 5); Text(game.loadingText).font(.chunky(14)).foregroundStyle(.white.opacity(0.85)) }.frame(maxWidth: .infinity, maxHeight: .infinity).background(WatchBackdrop())
        case .arena: ArenaView()
        case .result: ArenaResultView()
        }
    }
}

/// Fundalul comun: piatră închisă, cu lumina jarului de sus.
struct WatchBackdrop: View { var body: some View { LinearGradient(colors: [Color(red: 0.24, green: 0.12, blue: 0.09), Color.ink, .black], startPoint: .top, endPoint: .bottom).ignoresSafeArea() } }

/// Prima pagină încape întreagă pe orice ceas; restul e mai jos, pe a doua.
struct MenuView: View {
    @EnvironmentObject var game: WatchGame
    var body: some View {
        NavigationStack(path: $game.path) {
            GeometryReader { g in
                ScrollView {
                    VStack(spacing: 0) {
                        // pagina ține până la marginea ecranului, ca rândul următor să nu apară tăiat
                        main(g.size.height).frame(height: g.size.height + g.safeAreaInsets.bottom, alignment: .top).overlay(alignment: .bottom) { Symbol("jos", 13).opacity(0.55).padding(.bottom, 7).accessibilityHidden(true) }
                        more.padding(.top, 6).padding(.bottom, 14)
                    }.foregroundStyle(.white).padding(.horizontal, 5)
                }.scrollIndicators(.hidden)
            }
            .background(WatchBackdrop())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: WatchGame.Route.self) { r in switch r { case .gear: GearView(); case .options: OptionsView() } }
        }
    }
    private func main(_ h: CGFloat) -> some View {
        let s = game.view, gap: CGFloat = h < 175 ? 3 : 5, row: CGFloat = max(34, min(46, (h - 48 - gap * 3) / 3))
        return VStack(spacing: gap) {
            NavigationLink(value: WatchGame.Route.gear) {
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
            NavigationLink(value: WatchGame.Route.options) { line("rotita", "Opțiuni", "") }.buttonStyle(CellButton())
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
        .background(WatchBackdrop())
        .focusable().digitalCrownRotation($turn, from: -200, through: 200, by: 1, sensitivity: .low, isContinuous: true, isHapticFeedbackEnabled: true)
        .onAppear { show(slot) }
    }
    /// Pornește de la obiectul purtat.
    private func show(_ s: Slot) { let on = game.view.equippedItem(s).id; turn = Double(game.view.inventory.filter { $0.definition().slot == s }.sorted { ($0.power, $0.rarity) > ($1.power, $1.rarity) }.firstIndex { $0.id == on } ?? 0) }
}
struct OptionsView: View {
    @EnvironmentObject var game: WatchGame
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Button { game.sound.toggle(); game.play(.click) } label: {
                    HStack(spacing: 6) {
                        Symbol("sunet", 20); Text("Sunete").font(.chunky(15)); Spacer(minLength: 0)
                        ZStack(alignment: game.sound ? .trailing : .leading) { ArtFrame(.track).frame(width: 46, height: 24); Rectangle().fill(game.sound ? Color.ember : .gray).frame(width: 17, height: 17).overlay(Rectangle().stroke(Color.ink, lineWidth: 2)).padding(.horizontal, 3) }
                    }.padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 42).background(ArtFrame(.stone)).contentShape(Rectangle())
                }.buttonStyle(CellButton()).accessibilityValue(game.sound ? "Pornite" : "Oprite")
                tip("rostogol", "Atinge ca să mergi sau trage ca pe un joystick.")
                tip("sabie", "Eroul atacă singur.")
                tip("rotita", "Coroana alege, butonul pornește.")
                tip("vibratie", "Vibrația anunță o lovitură.")
                tip("stea", "Runele se aleg pe telefon.")
            }.foregroundStyle(.white).padding(.horizontal, 6).padding(.bottom, 12)
        }.background(WatchBackdrop())
    }
    private func tip(_ s: String, _ t: String) -> some View { HStack(alignment: .top, spacing: 6) { Symbol(s, 18); Text(t).font(.chunky(12, .medium)).foregroundStyle(.white.opacity(0.9)).fixedSize(horizontal: false, vertical: true) } }
}

struct ArenaView: View {
    @EnvironmentObject var game: WatchGame
    @GestureState private var dragging = false
    @FocusState private var focus: Bool
    @Environment(\.isLuminanceReduced) private var dim
    var body: some View {
        let h = game.hud, n = game.actions.count
        GeometryReader { g in
            ZStack(alignment: .topLeading) {
                if let s = game.scene { SpriteView(scene: s, preferredFramesPerSecond: 30).ignoresSafeArea().gesture(move(s, g.size)) }
                HStack(spacing: 5) {
                    Button { game.leaving = true } label: { Symbol("inchide", 18).frame(width: 32, height: 32).background(ArtFrame(.stone)).frame(width: 40, height: 40).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel("Ieși din arenă")
                    VStack(alignment: .leading, spacing: 3) {
                        Meter(value: h.hp, accent: h.shield ? .sky : h.hp < 0.3 ? .blood : .leaf, height: 13)
                        HStack(spacing: 3) { ForEach(0..<h.waves, id: \.self) { k in Rectangle().fill(k < h.wave ? Color.ember : .black.opacity(0.55)).frame(height: 4).overlay(Rectangle().stroke(.white.opacity(0.35), lineWidth: 0.5)) } }
                    }.frame(width: g.size.width * 0.36)
                }.padding(.leading, g.size.width * 0.06).padding(.top, g.size.width * 0.045) // departe de colțul rotunjit
                if let m = h.message { CarvedTitle(m, 26).frame(maxWidth: .infinity).padding(.top, g.size.height * 0.24).allowsHitTesting(false) }
                action(h, n).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing).padding(5)
            }
        }
        .ignoresSafeArea()
        .focusable().focused($focus)
        .digitalCrownRotation($game.crown, from: 0, through: Double(n), by: 1, sensitivity: .low, isContinuous: true, isHapticFeedbackEnabled: true)
        .onAppear { focus = true }
        .onChange(of: dim) { _, d in game.dimmed = d }
        .onChange(of: dragging) { _, d in if !d { game.scene?.stick = .zero } } // și când sistemul întrerupe gestul
        .confirmationDialog("Ieși din arenă?", isPresented: $game.leaving) { Button("Ieși, păstrez prada", role: .destructive) { game.abandon() }; Button("Rămân", role: .cancel) {} }
        .onChange(of: game.leaving) { _, l in if !l { focus = true } }
    }
    @ViewBuilder private func action(_ h: ArenaHUD, _ n: Int) -> some View {
        let a = min(h.action, n - 1), waiting = h.cooldown > 0.01, state: UIArt.DiscState = h.ready ? .ready : waiting ? .cooldown : .empty
        let b = Button { game.scene?.fire = .some(game.actions[a]) } label: {
            ZStack {
                Disc(radius: 34, accent: h.action == 0 ? .leaf : .arcane, state: state)
                Image(uiImage: game.actionIcon).resizable().scaledToFit().frame(width: 42, height: 42).saturation(h.ready ? 1 : 0.3).opacity(h.ready ? 1 : 0.55)
                if waiting { Circle().trim(from: 0, to: 1 - h.cooldown).stroke(Color.gold, style: .init(lineWidth: 3.5)).rotationEffect(.degrees(-90)).frame(width: 60, height: 60) }
            }.frame(width: 70, height: 70).bump(h.ready, 1.12)
                // rombul aprins arată acțiunea aleasă cu coroana
                .overlay(alignment: .top) { HStack(spacing: 3) { ForEach(0..<n, id: \.self) { k in Rectangle().fill(k == h.action ? Color.ember : .black.opacity(0.6)).frame(width: 6, height: 6).overlay(Rectangle().stroke(Color.gold, lineWidth: 1)).rotationEffect(.degrees(45)) } }.offset(y: -8) }
                .contentShape(Circle())
        }.buttonStyle(.plain).accessibilityLabel(h.action == 0 ? "Rostogolire" : "Relicvă")
        if #available(watchOS 11.0, *) { b.handGestureShortcut(.primaryAction) } else { b }
    }
    /// Atingere: mergi acolo. Tragere: joystick din locul atins.
    private func move(_ s: ArenaScene, _ size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($dragging) { _, on, _ in on = true }
            .onChanged { v in
                let dx = v.translation.width, dy = v.translation.height, l = hypot(dx, dy)
                if l > 9 { s.stick = ArenaScene.direction(dx, dy) * min(1, l / 34) }
            }
            .onEnded { v in
                if hypot(v.translation.width, v.translation.height) <= 9 { s.target = s.ground(v.location, in: size) }
                s.stick = .zero
            }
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
