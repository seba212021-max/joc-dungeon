import SwiftUI
import VatraCore
import VatraVoxel

enum Style {
    static var wide: Bool { max(UIScreen.main.bounds.width, UIScreen.main.bounds.height) >= 740 }
    /// Telefoanele fără margini sigure laterale (iPhone SE) primesc una a noastră.
    static var side: CGFloat { wide ? 0 : 12 }
}
/// Antetul meniurilor: titlu, monede, închidere.
struct PanelHeader: View {
    @EnvironmentObject var game: Game
    var title: String, coins = true
    var body: some View {
        HStack(spacing: 10) {
            CarvedTitle(title, 26)
            Spacer()
            if coins { CoinLabel(game.save.coins).padding(.horizontal, 14).frame(height: 40).background(ArtFrame(.capsule)).bump(game.save.coins, 1.08) }
            Button { game.close() } label: { Symbol("inchide", 24).frame(width: 44, height: 44).background(ArtFrame(.stone)).contentShape(Rectangle()) }.buttonStyle(CellButton())
                .accessibilityLabel("Închide")
        }
    }
}
/// Locul liber prin care se vede scena 3D. Tras cu degetul, o rotește.
struct HeroStage: View {
    @EnvironmentObject var game: Game
    @State private var last: CGFloat = 0
    var body: some View {
        Color.clear.contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 2).onChanged { game.turn($0.translation.width - last); last = $0.translation.width }.onEnded { _ in last = 0 })
            .padTarget(adjust: { game.turn($0 * 30) }).accessibilityLabel("Personajul tău. Trage pentru a-l roti.")
    }
}
extension View {
    /// Listele se sting lin sus și jos, în loc să taie ultimul rând.
    func softEdges(_ n: CGFloat = 16) -> some View {
        mask { VStack(spacing: 0) { LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 5); Color.black; LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: n) } }
    }
}
/// Comutator: o piatră care alunecă în jgheab și se aprinde.
struct RuneToggle: ToggleStyle {
    func makeBody(configuration c: Configuration) -> some View {
        HStack {
            c.label; Spacer()
            ZStack(alignment: c.isOn ? .trailing : .leading) {
                ArtFrame(.track).frame(width: 64, height: 30)
                if c.isOn { Rectangle().fill(Color.ember.opacity(0.35)).frame(width: 56, height: 22).padding(.trailing, 4) }
                Image(uiImage: IconCache.image("comutator-\(c.isOn)") { UIArtThumb.make(c.isOn) }).interpolation(.none).padding(.horizontal, 1)
            }.frame(width: 64, height: 44).contentShape(Rectangle())
        }.contentShape(Rectangle()).onTapGesture { withAnimation(.spring(duration: 0.22)) { c.isOn.toggle() }; PadMenu.shared.feedback?() }
            .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton).accessibilityValue(c.isOn ? "Pornit" : "Oprit")
    }
}
/// Cursor din același set: jgheab de bronz, umplutură de jar, buton rotund.
struct RuneSlider: View {
    @Binding var value: Double
    var body: some View {
        GeometryReader { g in
            let w = g.size.width - 30, x = 15 + w * CGFloat(value)
            ZStack(alignment: .leading) {
                Meter(value: Double(x / g.size.width), accent: .ember, height: 16)
                Image(uiImage: IconCache.image("comutator-true") { UIArtThumb.make(true) }).interpolation(.none).position(x: x, y: g.size.height / 2)
            }.frame(maxHeight: .infinity).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { value = Double(min(1, max(0, ($0.location.x - 15) / w))) })
        }.frame(height: 44)
            .accessibilityElement().accessibilityValue("\(Int(value * 100))%").accessibilityAdjustableAction { value = min(1, max(0, value + ($0 == .increment ? 0.1 : -0.1))) }
    }
}
enum UIArtThumb { static func make(_ on: Bool) -> Bitmap { on ? UIArt.stickThumb(30) : UIArt.disc(radius: 15, .ember, .cooldown) } }
/// Taburi și alegeri scurte, toate în aceeași ramă.
struct TabButton: View {
    var text: String, on: Bool, locked = false, action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 3) { if locked { Symbol("lacat", 16) }; Text(text).font(.chunky(13)).lineLimit(1).minimumScaleFactor(0.7) }
                .foregroundStyle(on ? Color(red: 1, green: 0.9, blue: 0.66) : .white.opacity(0.8)).padding(.horizontal, 6).frame(maxWidth: .infinity, minHeight: 44).background(ArtFrame(on ? .tabOn : .tab)).contentShape(Rectangle())
        }.buttonStyle(CellButton()).accessibilityAddTraits(on ? [.isSelected] : [])
    }
}
