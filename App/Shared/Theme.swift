import SwiftUI
import VatraCore
import VatraVoxel

extension Color {
    static let ink = Color(red: 0.09, green: 0.07, blue: 0.11), slab = Color(red: 0.15, green: 0.12, blue: 0.18), edge = Color(red: 0.33, green: 0.27, blue: 0.38)
    static let ember = Color(red: 1, green: 0.6, blue: 0.22), blood = Color(red: 0.93, green: 0.27, blue: 0.27), leaf = Color(red: 0.47, green: 0.82, blue: 0.42), sky = Color(red: 0.38, green: 0.82, blue: 1), gold = Color(red: 1, green: 0.82, blue: 0.36)
}
extension Font { static func chunky(_ s: CGFloat, _ w: Font.Weight = .heavy) -> Font { .system(size: s, weight: w, design: .rounded) } }

/// Buton de piatră sau de jar, în ramă de bronz. Culoarea spune rolul: jar = acțiunea principală, roșu = fără întoarcere.
struct BlockButton: ButtonStyle {
    var color = Color.ember, dark = true, wide = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration c: Configuration) -> some View {
        let kind: UIArt.Frame = !enabled ? .stoneDown : color == .blood ? (c.isPressed ? .dangerDown : .danger) : dark ? (c.isPressed ? .primaryDown : .primary) : (c.isPressed ? .stoneDown : .stone)
        return c.label.font(.chunky(15)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(enabled ? Color(red: 1, green: 0.97, blue: 0.9) : .white.opacity(0.45))
            .shadow(color: .black.opacity(0.85), radius: 0, x: 0, y: 1).shadow(color: .black.opacity(0.5), radius: 2)
            .padding(.horizontal, 14).frame(minHeight: 44).frame(maxWidth: wide ? .infinity : nil)
            .offset(y: c.isPressed ? 1 : 0).background(ArtFrame(kind)).contentShape(Rectangle())
            .scaleEffect(c.isPressed ? 0.98 : 1).animation(.easeOut(duration: 0.1), value: c.isPressed)
    }
}
/// Apăsare discretă pentru celule și taburi.
struct CellButton: ButtonStyle { func makeBody(configuration c: Configuration) -> some View { c.label.scaleEffect(c.isPressed ? 0.95 : 1).brightness(c.isPressed ? 0.08 : 0).animation(.easeOut(duration: 0.1), value: c.isPressed) } }
struct Slab: ViewModifier {
    var pad: CGFloat = 12
    func body(content: Content) -> some View { content.padding(pad).background(ArtFrame(.card)) }
}
extension View { func slab(_ p: CGFloat = 12) -> some View { modifier(Slab(pad: p)) } }

struct CoinLabel: View {
    var n: Int, size: CGFloat
    init(_ n: Int, size: CGFloat = 16) { self.n = n; self.size = size }
    var body: some View {
        HStack(spacing: 4) { Symbol("moneda", size * 1.45); Text("\(n)").font(.chunky(size)).monospacedDigit().foregroundStyle(Color.gold).contentTransition(.numericText()) }
            .accessibilityElement(children: .ignore).accessibilityLabel("Monede: \(n)")
    }
}
extension Rarity {
    var frame: UIArt.Frame { switch self { case .comun: .common; case .rar: .rare; case .unic: .unique; case .mitic: .mythic } }
    /// Semn care nu depinde de culoare: un romb la rar, două la unic, trei la mitic.
    var pips: Int { switch self { case .comun: 0; case .rar: 1; case .unic: 2; case .mitic: 3 } }
}
/// Celulă de obiect. Raritatea se vede din rama tăiată diferit și din romburile de sus, nu doar din culoare.
struct ItemCell: View {
    var item: Item, size: CGFloat = 58, selected = false, equipped = false, fresh = true
    var body: some View {
        ZStack {
            ArtFrame(item.rarity.frame)
            Image(uiImage: IconCache.item(item)).resizable().scaledToFit().padding(size * 0.12)
        }
        .overlay(alignment: .bottomTrailing) { Text("\(item.power)").font(.chunky(max(10, size * 0.21))).monospacedDigit().foregroundStyle(.white).shadow(color: .black, radius: 1).shadow(color: .black, radius: 1).padding(.trailing, size * 0.13).padding(.bottom, size * 0.09) }
        .overlay(alignment: .topTrailing) { HStack(spacing: 1) { ForEach(0..<item.rarity.pips, id: \.self) { _ in gem(item.rarity.color, size * 0.11) } }.padding(size * 0.13) }
        .overlay(alignment: .bottomLeading) { if size >= 50 { HStack(spacing: 2) { ForEach(0..<item.slots.count, id: \.self) { k in gem(item.slots[k].tier > 0 ? .ember : .white.opacity(0.4), 5) } }.padding(.leading, size * 0.14).padding(.bottom, size * 0.15) } }
        .overlay(alignment: .topLeading) {
            if equipped { Symbol("bifa", size * 0.34).padding(size * 0.05) }
            else if item.isNew && fresh { Circle().fill(Color.gold).frame(width: 7, height: 7).overlay(Circle().stroke(Color.ink, lineWidth: 1.5)).padding(size * 0.12) }
        }
        .overlay { if selected { ArtFrame(.selected) } }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore).accessibilityLabel("\(item.name()), \(item.rarity.name), putere \(item.power)" + (equipped ? ", echipat" : item.isNew && fresh ? ", nou" : ""))
    }
    private func gem(_ c: Color, _ s: CGFloat) -> some View { Rectangle().fill(c).frame(width: s, height: s).overlay(Rectangle().stroke(Color.ink, lineWidth: 1)).rotationEffect(.degrees(45)).padding(s * 0.2) }
}
struct RelicCell: View {
    var id: String?, size: CGFloat = 46, selected = false, badge: String?
    var body: some View {
        ZStack {
            ArtFrame(id == nil ? .empty : .card)
            if let id { Image(uiImage: IconCache.relic(id)).resizable().scaledToFit().padding(size * 0.12) } else { Symbol("plus", size * 0.4).opacity(0.35) }
        }
        .overlay { if selected { ArtFrame(.selected) } }
        .overlay(alignment: .topLeading) { if let badge { Text(badge).font(.chunky(12)).foregroundStyle(.white).frame(width: 18, height: 18).background(Rectangle().fill(Color.ink)).overlay(Rectangle().stroke(Color.gold, lineWidth: 1.5)).padding(2) } }
        .frame(width: size, height: size)
    }
}
/// Logo din blocuri, desenat din fontul pixelat al jocului.
struct VoxelLogo: View {
    var text = "VATRA", unit: CGFloat = 13
    var body: some View {
        let p = PixelFont.pixels(text)
        Canvas { c, size in
            for (x, y) in p.cells {
                let r = CGRect(x: CGFloat(x) * unit + 2, y: CGFloat(4 - y) * unit + 2, width: unit - 1, height: unit - 1), k = Double(y) / 4
                c.fill(Path(r.offsetBy(dx: 3, dy: 5)), with: .color(Color(red: 0.28, green: 0.07, blue: 0.05)))
                c.fill(Path(r), with: .color(Color(red: 1, green: 0.38 + 0.44 * k, blue: 0.12 + 0.3 * k)))
                c.fill(Path(CGRect(x: r.minX, y: r.minY, width: r.width, height: 2)), with: .color(.white.opacity(0.45)))
            }
        }.frame(width: CGFloat(p.width) * unit + 8, height: unit * 5 + 10).accessibilityLabel(text)
    }
}
/// Bară în jgheab de bronz. Partea pierdută rămâne o clipă deschisă la culoare.
struct Meter: View {
    var value: Double, accent = UIArt.Accent.blood, height: CGFloat = 14
    @State private var trail = 1.0
    var body: some View {
        let v = CGFloat(min(1, max(0, value)))
        GeometryReader { g in
            let w = g.size.width - 6
            ZStack(alignment: .leading) {
                ArtFrame(.track)
                Rectangle().fill(Color(red: 1, green: 0.9, blue: 0.75).opacity(0.75)).frame(width: max(0, w * CGFloat(min(1, max(0, trail))))).padding(3)
                Image(uiImage: Art.fill(accent)).resizable(resizingMode: .tile).interpolation(.none).frame(width: max(0, w * v)).padding(3)
            }
        }
        .frame(height: height).clipped()
        .onAppear { trail = value }
        .onChange(of: value) { withAnimation(.easeOut(duration: 0.35).delay(value < trail ? 0.22 : 0)) { trail = value } }
    }
}
