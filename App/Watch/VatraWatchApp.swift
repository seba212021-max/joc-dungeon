import SpriteKit
import SwiftUI
import VatraCore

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
        case .loading: VStack(spacing: 8) { VoxelLogo(unit: 5); Text("Se aprinde arena").font(.chunky(14)).foregroundStyle(.white.opacity(0.7)) }
        case .arena: ArenaView()
        case .result: ArenaResultView()
        }
    }
}

struct MenuView: View {
    @EnvironmentObject var game: WatchGame
    var body: some View {
        let s = game.view
        NavigationStack(path: $game.path) {
            ScrollView {
                VStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Image(uiImage: IconCache.small(s.loadout)).resizable().scaledToFit().frame(width: 62, height: 62)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Nivel \(s.level)").font(.chunky(17, .black)).foregroundStyle(Color.ember)
                            Text("Putere \(Int(s.loadout.power.rounded()))").font(.chunky(13))
                            CoinLabel(s.coins, size: 14)
                        }
                        Spacer(minLength: 0)
                    }
                    Button { game.startArena() } label: { Text("Luptă").font(.chunky(20, .black)).frame(maxWidth: .infinity) }.buttonStyle(BlockButton(wide: true))
                    Button { game.nextZone() } label: {
                        HStack { VStack(alignment: .leading, spacing: 0) { Text(GameData.shared.zone(game.zone).name).font(.chunky(14)).lineLimit(1).minimumScaleFactor(0.7); if game.openZones.count > 1 { Text("Atinge pentru altă zonă").font(.chunky(10, .medium)).foregroundStyle(.white.opacity(0.6)) } }; Spacer(minLength: 0) }
                            .padding(9).background(RoundedRectangle(cornerRadius: 9).fill(Color.slab))
                    }.buttonStyle(.plain)
                    if game.openDifficulties.count > 1 {
                        Button { game.nextDifficulty() } label: { row("flame.fill", GameData.shared.difficulty(game.difficulty).name) }.buttonStyle(.plain).accessibilityHint("Schimbă dificultatea")
                    }
                    HStack {
                        step("minus") { game.threat = max(1, game.threat - 1) }
                        VStack(spacing: 0) { Text("\(game.threat)").font(.chunky(18, .black)); Text("Amenințare").font(.chunky(10, .medium)).foregroundStyle(.white.opacity(0.6)) }.frame(maxWidth: .infinity)
                        step("plus") { game.threat = min(6, game.threat + 1) }
                    }
                    NavigationLink(value: WatchGame.Route.gear) { row("shield.fill", "Echipament") }.buttonStyle(.plain)
                    Button { game.buyChest() } label: { HStack { row("shippingbox.fill", "Cufăr"); CoinLabel(game.chestPrice, size: 13).padding(.trailing, 9) }.background(RoundedRectangle(cornerRadius: 9).fill(Color.slab)) }.buttonStyle(.plain).opacity(s.coins < game.chestPrice ? 0.5 : 1)
                    if let i = game.lastChest { HStack { ItemCell(item: i, size: 40); Text(i.name()).font(.chunky(12)).foregroundStyle(i.rarity.color); Spacer(minLength: 0) } }
                    NavigationLink(value: WatchGame.Route.options) { row("gearshape.fill", "Opțiuni") }.buttonStyle(.plain)
                    Text(game.unsent == 0 ? "Sincronizat cu telefonul" : "Așteaptă telefonul: \(game.unsent)").font(.chunky(11, .medium)).foregroundStyle(.white.opacity(0.55)).multilineTextAlignment(.center)
                }.foregroundStyle(.white).padding(.horizontal, 4)
            }
            .navigationTitle("Vatra")
            .navigationDestination(for: WatchGame.Route.self) { r in switch r { case .gear: GearView(); case .options: OptionsView() } }
        }
    }
    private func step(_ s: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { Image(systemName: s).font(.chunky(15)).frame(width: 46, height: 38).background(RoundedRectangle(cornerRadius: 8).fill(Color.edge)) }.buttonStyle(.plain).accessibilityLabel(s == "plus" ? "Mai greu" : "Mai ușor") }
    private func row(_ i: String, _ t: String) -> some View { HStack(spacing: 8) { Image(systemName: i).foregroundStyle(Color.ember).frame(width: 22); Text(t).font(.chunky(15)); Spacer(minLength: 0) }.padding(10).background(RoundedRectangle(cornerRadius: 9).fill(Color.slab)) }
}

struct GearView: View {
    @EnvironmentObject var game: WatchGame
    @State private var slot = Slot.melee
    var body: some View {
        let s = game.view, list = s.inventory.filter { $0.definition().slot == slot }.sorted { ($0.power, $0.rarity) > ($1.power, $1.rarity) }.prefix(12), on = s.equippedItem(slot)
        ScrollView {
            VStack(spacing: 7) {
                HStack(spacing: 5) { ForEach(Slot.allCases, id: \.self) { x in let i = s.equippedItem(x); Button { slot = x } label: { ItemCell(item: i, size: 50, selected: x == slot) }.buttonStyle(.plain) } }
                Text(on.name()).font(.chunky(13)).foregroundStyle(on.rarity.color).multilineTextAlignment(.center)
                ForEach(Array(list)) { i in
                    Button { game.equip(i) } label: {
                        HStack(spacing: 7) {
                            ItemCell(item: i, size: 42, equipped: i.id == on.id)
                            VStack(alignment: .leading, spacing: 1) { Text(i.name()).font(.chunky(12)).foregroundStyle(i.rarity.color).lineLimit(2); Text(i.id == on.id ? "Echipat" : "Atinge ca să echipezi").font(.chunky(10, .medium)).foregroundStyle(.white.opacity(0.6)) }
                            Spacer(minLength: 0)
                        }.padding(5).background(RoundedRectangle(cornerRadius: 9).fill(Color.slab))
                    }.buttonStyle(.plain)
                }
                Text("Runele și relicvele se aleg pe telefon.").font(.chunky(11, .medium)).foregroundStyle(.white.opacity(0.55)).multilineTextAlignment(.center)
            }.foregroundStyle(.white).padding(.horizontal, 3)
        }.navigationTitle("Echipament")
    }
}
struct OptionsView: View {
    @EnvironmentObject var game: WatchGame
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 9) {
                Toggle(isOn: $game.sound) { Text("Sunete").font(.chunky(15)) }.tint(.ember)
                Text("Atinge un loc ca să mergi acolo sau trage cu degetul ca pe un joystick. Eroul atacă singur. Coroana alege acțiunea, butonul o pornește. Vibrația anunță o lovitură.").font(.chunky(12, .medium)).foregroundStyle(.white.opacity(0.75))
            }.foregroundStyle(.white).padding(.horizontal, 5)
        }.navigationTitle("Opțiuni")
    }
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
                    Button { game.leaving = true } label: { Image(systemName: "xmark").font(.system(size: 12, weight: .black)).frame(width: 30, height: 30).background(Circle().fill(.black.opacity(0.5))) }.buttonStyle(.plain).accessibilityLabel("Ieși din arenă")
                    VStack(alignment: .leading, spacing: 3) {
                        Meter(value: h.hp, accent: h.shield ? .sky : h.hp < 0.3 ? .blood : .leaf, height: 13)
                        HStack(spacing: 3) { ForEach(0..<h.waves, id: \.self) { k in Rectangle().fill(k < h.wave ? Color.ember : .white.opacity(0.3)).frame(height: 3) } }
                    }.frame(width: g.size.width * 0.4)
                }.padding(.leading, 6).padding(.top, 4)
                if let m = h.message { Text(m).font(.chunky(22, .black)).foregroundStyle(Color.ember).shadow(color: .black, radius: 3).frame(maxWidth: .infinity).padding(.top, g.size.height * 0.24).allowsHitTesting(false) }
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
        let b = Button { game.scene?.fire = .some(game.actions[min(h.action, n - 1)]) } label: {
            ZStack {
                Circle().fill(.black.opacity(0.62))
                Image(uiImage: game.actionIcon).resizable().interpolation(h.action == 0 ? .none : .medium).scaledToFit().padding(h.action == 0 ? 19 : 9).opacity(h.ready ? 1 : 0.4)
                Circle().trim(from: 0, to: 1 - h.cooldown).stroke(h.ready ? Color.ember : .white.opacity(0.5), style: .init(lineWidth: 4, lineCap: .round)).rotationEffect(.degrees(-90)).padding(2)
            }.frame(width: 70, height: 70)
                .overlay(alignment: .top) { HStack(spacing: 3) { ForEach(0..<n, id: \.self) { Circle().fill($0 == h.action ? Color.ember : .white.opacity(0.4)).frame(width: 5, height: 5) } }.offset(y: -9) }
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
        ScrollView {
            if let r = game.result {
                VStack(spacing: 7) {
                    Text(r.won ? "Victorie" : r.left ? "Ai ieșit" : "Ai căzut").font(.chunky(22, .black)).foregroundStyle(r.won || r.left ? Color.ember : .blood)
                    HStack(spacing: 12) { Text("+\(r.xp) XP").font(.chunky(15)); CoinLabel(r.coins, size: 15) }
                    Text("\(Ro.count(r.kills, "dușman", "dușmani")) în \(Int(r.time) / 60):\(String(format: "%02d", Int(r.time) % 60))").font(.chunky(12, .medium)).foregroundStyle(.white.opacity(0.7))
                    if !r.items.isEmpty || !r.relics.isEmpty { HStack(spacing: 5) { ForEach(r.relics.prefix(2), id: \.self) { RelicCell(id: $0, size: 46) }; ForEach(r.items.prefix(3)) { ItemCell(item: $0, size: 46) } } }
                    if !r.won { Text("Ce ai câștigat rămâne la tine.").font(.chunky(11, .medium)).foregroundStyle(.white.opacity(0.6)) }
                    Button("Încă o arenă") { game.startArena() }.buttonStyle(BlockButton(wide: true))
                    Button("Meniu") { game.screen = .menu }.buttonStyle(BlockButton(color: .edge, dark: false, wide: true)).padding(.bottom, 6)
                }.foregroundStyle(.white).padding(.horizontal, 5)
            }
        }
    }
}
