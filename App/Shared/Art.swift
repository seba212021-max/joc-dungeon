import SwiftUI
import UIKit
import VatraCore
import VatraVoxel

/// Piesele desenate de `UIArt`, gata de folosit în SwiftUI și în straturi.
enum Art {
    static func image(_ f: UIArt.Frame) -> UIImage { IconCache.image("f-\(f.rawValue)") { UIArt.frame(f) } }
    static func disc(_ r: Int, _ a: UIArt.Accent, _ s: UIArt.DiscState, facets: Int = 0) -> UIImage { IconCache.image("d-\(r)-\(a.rawValue)-\(s.rawValue)-\(facets)") { UIArt.disc(radius: r, a, s, facets: facets) } }
    static func fill(_ a: UIArt.Accent) -> UIImage { IconCache.image("l-\(a.rawValue)") { UIArt.fill(a.rgb) } }
    /// Ramă la o mărime fixă, pentru straturile care nu știu să repete mijlocul.
    static func sized(_ f: UIArt.Frame, _ w: Int, _ h: Int) -> UIImage { IconCache.image("z-\(f.rawValue)-\(w)-\(h)") { UIArt.compose(f, w, h) } }
}
/// Ramă care se întinde fără să deformeze colțurile sau textura.
struct ArtFrame: View {
    var kind: UIArt.Frame
    init(_ k: UIArt.Frame) { kind = k }
    var body: some View { let c = CGFloat(UIArt.cap(kind)); Image(uiImage: Art.image(kind)).resizable(capInsets: EdgeInsets(top: c, leading: c, bottom: c, trailing: c), resizingMode: .tile).interpolation(.none).accessibilityHidden(true) }
}
/// Simbol din setul comun, în locul celor de sistem.
struct Symbol: View {
    var id: String, size: CGFloat
    init(_ id: String, _ size: CGFloat = 24) { self.id = id; self.size = size }
    var body: some View { Image(uiImage: IconCache.symbol(id)).resizable().scaledToFit().frame(width: size, height: size).accessibilityHidden(true) }
}
struct Disc: View {
    var radius: Int, accent = UIArt.Accent.ember, state = UIArt.DiscState.ready
    var body: some View { Image(uiImage: Art.disc(radius, accent, state)).interpolation(.none).accessibilityHidden(true) }
}
/// Titlu sculptat: litere cu serife, din bronz încălzit.
struct CarvedTitle: View {
    var text: String, size: CGFloat, cold = false
    init(_ t: String, _ s: CGFloat = 24, cold: Bool = false) { text = t; size = s; self.cold = cold }
    var body: some View {
        Text(text).font(.carved(size)).foregroundStyle(LinearGradient(colors: cold ? [Color(red: 1, green: 0.72, blue: 0.66), .blood] : [Color(red: 1, green: 0.93, blue: 0.72), .gold, .ember], startPoint: .top, endPoint: .bottom))
            .shadow(color: Color(red: 0.1, green: 0.03, blue: 0.04), radius: 0, x: 0, y: max(1, size / 14)).shadow(color: .black.opacity(0.7), radius: 3)
            .accessibilityAddTraits(.isHeader)
    }
}
struct RuneDivider: View { var body: some View { Image(uiImage: IconCache.image("divider") { UIArt.divider(220) }).interpolation(.none).accessibilityHidden(true) } }
extension Font { static func carved(_ s: CGFloat) -> Font { .system(size: s, weight: .black, design: .serif) } }

/// O tresărire scurtă când se schimbă valoarea.
struct Bump<V: Equatable>: ViewModifier {
    var value: V, amount: CGFloat
    @State private var on = false
    func body(content: Content) -> some View {
        content.scaleEffect(on ? amount : 1).brightness(on ? 0.18 : 0)
            .onChange(of: value) { on = true; withAnimation(.spring(duration: 0.38, bounce: 0.45)) { on = false } }
    }
}
extension View {
    func bump<V: Equatable>(_ v: V, _ k: CGFloat = 1.16) -> some View { modifier(Bump(value: v, amount: k)) }
    func framed(_ f: UIArt.Frame, h: CGFloat = 12, v: CGFloat = 8) -> some View { padding(.horizontal, h).padding(.vertical, v).background(ArtFrame(f)) }
}
