import SwiftUI
import VatraCore
import VatraVoxel

struct WatchRoot: View {
    @EnvironmentObject var game: WatchGame
    @Environment(\.isLuminanceReduced) private var dim
    /// Ecranul estompat se urmărește de aici, ca lupta să nu rămână adormită dacă se schimbă ecranul între timp.
    var body: some View { pages.onChange(of: dim, initial: true) { _, d in game.dimmed = d } }
    @ViewBuilder private var pages: some View {
        switch game.screen {
        case .menu:
            switch game.page {
            case nil: MenuView()
            case .item(let x): ItemPage(slot: x).overlay(alignment: .topLeading) { BackButton(to: nil) }
            case .relic(let k): RelicPage(slot: k).overlay(alignment: .topLeading) { BackButton(to: nil) }
            case .improve(let id): ImprovePage(id: id).overlay(alignment: .topLeading) { BackButton(to: game.view.item(id).map { .item($0.definition().slot) }) }
            case .health: HealthView().overlay(alignment: .topLeading) { BackButton(to: nil) }
            case .gestures: GesturesView().overlay(alignment: .topLeading) { BackButton(to: nil) }
            }
        case .remind: RemindView()
        case .loading: VStack(spacing: 8) { VoxelLogo(unit: 5); Text(game.loadingText).font(.chunky(14)).foregroundStyle(.white.opacity(0.85)) }.frame(maxWidth: .infinity, maxHeight: .infinity).background(WatchBackdrop())
        case .arena: ArenaView()
        case .doors: DoorsView()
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

struct WatchButton: ButtonStyle {
    var kind = UIArt.Frame.stone, down = UIArt.Frame.stoneDown
    func makeBody(configuration c: Configuration) -> some View { c.label.foregroundStyle(Color(red: 1, green: 0.97, blue: 0.9)).shadow(color: .black.opacity(0.8), radius: 0, x: 0, y: 1).background(ArtFrame(c.isPressed ? down : kind)).contentShape(Rectangle()).scaleEffect(c.isPressed ? 0.97 : 1) }
}

/// Cum a mers ultima luptă pe ceasul acesta.
struct HealthView: View {
    @EnvironmentObject var game: WatchGame
    @State private var k = 0
    var body: some View {
        let h = game.health, p = h.pace
        Pager(index: $k, count: 2) {
            VStack(spacing: 5) {
                Text(k == 0 ? "Ultima luptă" : "Ceasul").font(.carved(16)).foregroundStyle(Color.gold).frame(height: 20)
                if k == 0 {
                    if p.frames == 0 { Text("Joacă o luptă, apoi revino aici.").font(.chunky(14)).multilineTextAlignment(.center).frame(maxHeight: .infinity) } else {
                        row("Cadre pe secundă", String(format: "%.0f din %d", p.fps, p.step.fps))
                        row("Cel mai lent cadru", "\(Int((p.worst * 1000).rounded())) ms")
                        row("Cadre întârziate", String(format: "%.1f%%", 100 * Double(p.slow) / Double(p.frames)))
                        row("Efecte", p.step.name)
                    }
                } else {
                    row("Încărcare", h.load > 0 ? String(format: "%.1f s", h.load) : "nicio luptă")
                    row("Imagini", "\(h.bytes / 1_048_576) MB")
                    row("Memorie", Self.memory.map { "\($0) MB" } ?? "necunoscută")
                    row("Baterie", h.battery.map { "\(Int(($0 * 100).rounded()))% în \(Int(h.minutes.rounded())) min" } ?? "doar pe ceas")
                }
                Spacer(minLength: 0)
            }
        }.background(WatchBackdrop())
    }
    private func row(_ t: String, _ v: String) -> some View { HStack(spacing: 5) { Text(t).foregroundStyle(.white.opacity(0.8)); Spacer(minLength: 0); Text(v).foregroundStyle(Color.gold).monospacedDigit() }.font(.chunky(13)).lineLimit(1).minimumScaleFactor(0.93).padding(.horizontal, 9).frame(maxWidth: .infinity, minHeight: 32).background(ArtFrame(.track)) }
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
                let small = g.size.height < 190, tight = g.size.width < 195, cell: CGFloat = small ? 38 : 48
                VStack(spacing: small ? 3 : 5) {
                    CarvedTitle(title(r), small ? 20 : 23, cold: !r.won && !r.left).lineLimit(1).minimumScaleFactor(0.7)
                    HStack(spacing: 12) { HStack(spacing: 3) { Symbol("putere", 18); Text("+\(r.xp)").font(.chunky(14)) }; CoinLabel(r.coins, size: 14); HStack(spacing: 3) { Symbol("craniu", 18); Text("\(r.kills)").font(.chunky(14)) } }
                    if r.record { Text("Record nou").font(.chunky(14)).foregroundStyle(Color.gold) }
                    if !r.items.isEmpty || !r.relics.isEmpty { HStack(spacing: 5) { ForEach(r.relics.prefix(1), id: \.self) { RelicCell(id: $0, size: cell) }; ForEach(r.items.sorted { $0.rarity > $1.rarity }.prefix(r.relics.isEmpty ? 3 : 2)) { ItemCell(item: $0, size: cell, fresh: false) } } }
                    else { Text(r.won ? "\(Ro.count(r.kills, "dușman", "dușmani")) în \(Int(r.time) / 60):\(String(format: "%02d", Int(r.time) % 60))" : "Tot ce ai strâns rămâne").font(.chunky(13, .medium)).foregroundStyle(.white.opacity(0.85)) }
                    Spacer(minLength: 0)
                    HStack(spacing: 5) {
                        Button { game.startArena() } label: { Text(again(r)).font(.chunky(17)).lineLimit(1).minimumScaleFactor(0.71).wide(46) }.buttonStyle(WatchButton(kind: r.ease ? .stone : .primary, down: r.ease ? .stoneDown : .primaryDown))
                        if r.ease { Button { game.startArena(easy: true) } label: { Text("Mai ușor").font(.chunky(17)).lineLimit(1).minimumScaleFactor(0.71).wide(46) }.buttonStyle(WatchButton(kind: .primary, down: .primaryDown)) }
                        if tight, !r.ease { menu.frame(width: 62) } // pe ecranul mic nu încap două rânduri de butoane sub pradă
                    }
                    if !tight || r.ease { menu }
                }.frame(maxWidth: .infinity, maxHeight: .infinity).foregroundStyle(.white).padding(.horizontal, 7)
            }
        }.background(WatchBackdrop())
    }
    private var menu: some View { Button { game.screen = .menu } label: { Text("Meniu").font(.chunky(16)).lineLimit(1).minimumScaleFactor(0.8).wide(44) }.buttonStyle(WatchButton()) }
    private func title(_ r: ArenaResult) -> String { r.floor > 0 ? "Etajul \(r.floor)" : r.won ? (r.mode == .expeditie ? "Expediție reușită" : r.mode == .zi ? "Provocare reușită" : "Victorie") : r.left ? "Ai ieșit" : "Ai căzut" }
    private func again(_ r: ArenaResult) -> String { r.floor > 0 ? "Coboară iar" : r.won ? "Încă o dată" : r.ease ? "La fel" : "Încearcă iar" }
}
