import SwiftUI
import VatraCore
import VatraVoxel

/// „Testează versiunea de ceas”: aplicația de ceas, aceeași, într-un cadru Series 10 de 46 mm, cu o copie a progresului.
struct WatchLab: View {
    @EnvironmentObject var game: Game
    @ObservedObject var watch: WatchGame
    @State private var large = false
    /// Ecranul de 46 mm în puncte și cât se micșorează pe iPhone 17 Pro ca să aibă mărimea adevărată (326 de puncte pe inch la 2x pe ceas, 460 la 3x pe telefon).
    private static let screen = CGSize(width: 208, height: 248), real = (460.0 / 3) / (326.0 / 2)
    var body: some View {
        GeometryReader { g in
            let k = large ? min(1.5, (g.size.height - 34) / Self.screen.height) : Self.real
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 9) {
                    Text("Ceasul de probă").font(.carved(19)).foregroundStyle(Color.gold)
                    Text("Aceeași aplicație ca pe ceas, cu o copie a progresului tău. Nimic de aici nu se păstrează pe telefon.").font(.chunky(12, .medium)).foregroundStyle(.white.opacity(0.8)).fixedSize(horizontal: false, vertical: true)
                    Button(large ? "Mărime reală" : "Mărește") { large.toggle() }.buttonStyle(BlockButton(color: .edge, dark: false, wide: true))
                    Button("Ca la prima pornire") { game.openWatchLab(fresh: true) }.buttonStyle(BlockButton(color: .edge, dark: false, wide: true))
                    Button("Închide ceasul") { game.closeWatchLab() }.buttonStyle(BlockButton(wide: true))
                }.frame(width: 200)
                Spacer(minLength: 0)
                HStack(spacing: 5) { face(k); Crown(k: k) { watch.crownTicks.turns.send($0) } }
                Spacer(minLength: 0)
                Text("Rotița din dreapta ecranului e coroana. Trage de ea în sus sau în jos.").font(.chunky(12, .medium)).foregroundStyle(.white.opacity(0.7)).fixedSize(horizontal: false, vertical: true).frame(width: 130, alignment: .leading)
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        }.foregroundStyle(.white).background(Color(red: 0.07, green: 0.06, blue: 0.08).ignoresSafeArea()).contentShape(Rectangle())
    }
    private func face(_ k: Double) -> some View {
        let s = Self.screen
        return WatchRoot().environmentObject(watch)
            .safeAreaPadding(EdgeInsets(top: 28, leading: 2, bottom: 20, trailing: 2)) // locul orei și al colțurilor, ca pe ceas
            .frame(width: s.width, height: s.height)
            .overlay(alignment: .topTrailing) { TimelineView(.everyMinute) { c in Text(c.date, format: .dateTime.hour(.twoDigits(amPM: .omitted)).minute()).font(.system(size: 17, weight: .medium)).monospacedDigit() }.padding(.top, 8).padding(.trailing, 22).allowsHitTesting(false).accessibilityHidden(true) }
            .background(.black).clipShape(RoundedRectangle(cornerRadius: 50, style: .continuous))
            .padding(9).background(RoundedRectangle(cornerRadius: 58, style: .continuous).fill(.black)).overlay(RoundedRectangle(cornerRadius: 58, style: .continuous).stroke(Color(white: 0.42), lineWidth: 3))
            .scaleEffect(k).frame(width: (s.width + 18) * k, height: (s.height + 18) * k)
            .accessibilityElement(children: .contain).accessibilityIdentifier("ceas")
    }
    /// Coroana: o rotiță zimțată, cu câte un pas la fiecare câțiva milimetri.
    private struct Crown: View {
        let k: Double, turn: (Int) -> Void
        @State private var used = 0
        @State private var offset = 0.0
        private let step = 14.0
        var body: some View {
            Canvas { c, s in
                c.fill(Path(roundedRect: CGRect(origin: .zero, size: s), cornerRadius: 7), with: .linearGradient(Gradient(colors: [Color(white: 0.14), Color(white: 0.55), Color(white: 0.14)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: s.height)))
                var y = offset.truncatingRemainder(dividingBy: 5) - 5
                while y < s.height { c.fill(Path(CGRect(x: 2, y: y, width: s.width - 4, height: 1.6)), with: .color(.black.opacity(0.55))); y += 5 }
            }.frame(width: 18, height: 66 * k).clipShape(RoundedRectangle(cornerRadius: 7))
                .padding(.vertical, 26).padding(.trailing, 30).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                    offset = v.translation.height
                    let n = Int((-v.translation.height / step).rounded(.towardZero)), d = n - used
                    if d != 0 { used = n; turn(d) }
                }.onEnded { _ in used = 0; offset = 0 })
                .accessibilityElement().accessibilityLabel("Coroana").accessibilityAdjustableAction { turn($0 == .increment ? 1 : -1) }
                .offset(y: -34 * k)
        }
    }
}
