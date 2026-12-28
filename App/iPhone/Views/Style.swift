import SwiftUI
import VatraCore
import VatraVoxel

extension Color {
    static let ink = Color(red: 0.09, green: 0.07, blue: 0.11), slab = Color(red: 0.15, green: 0.12, blue: 0.18), edge = Color(red: 0.33, green: 0.27, blue: 0.38)
    static let ember = Color(red: 1, green: 0.6, blue: 0.22), blood = Color(red: 0.93, green: 0.27, blue: 0.27), leaf = Color(red: 0.47, green: 0.82, blue: 0.42), sky = Color(red: 0.38, green: 0.82, blue: 1), gold = Color(red: 1, green: 0.82, blue: 0.36)
}
extension Font { static func chunky(_ s: CGFloat, _ w: Font.Weight = .heavy) -> Font { .system(size: s, weight: w, design: .rounded) } }

/// Buton gros, cu muchie, ca un bloc apăsat.
struct BlockButton: ButtonStyle {
    var color = Color.ember, dark = true, wide = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.chunky(15)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(dark ? Color.ink : .white)
            .padding(.horizontal, 16).frame(minHeight: 42).frame(maxWidth: wide ? .infinity : nil)
            .background(RoundedRectangle(cornerRadius: 7).fill(color.opacity(c.isPressed ? 0.8 : 1)))
            .offset(y: c.isPressed ? 3 : 0)
            .background(RoundedRectangle(cornerRadius: 7).fill(color).overlay(RoundedRectangle(cornerRadius: 7).fill(.black.opacity(0.45))).offset(y: 4))
            .saturation(enabled ? 1 : 0.1).opacity(enabled ? 1 : 0.5)
            .contentShape(Rectangle())
    }
}
struct Slab: ViewModifier {
    var pad: CGFloat = 12
    func body(content: Content) -> some View { content.padding(pad).background(RoundedRectangle(cornerRadius: 10).fill(Color.slab.opacity(0.96)).overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.edge, lineWidth: 2))) }
}
extension View { func slab(_ p: CGFloat = 12) -> some View { modifier(Slab(pad: p)) } }

/// Antetul meniurilor: titlu, monede, închidere.
struct PanelHeader: View {
    @EnvironmentObject var game: Game
    var title: String, coins = true
    var body: some View {
        HStack(spacing: 14) {
            Text(title).font(.chunky(22, .black)).foregroundStyle(Color.ember)
            Spacer()
            if coins { CoinLabel(game.save.coins) }
            Button { game.panel = nil } label: { Image(systemName: "xmark").font(.chunky(16)).frame(width: 44, height: 40) }
                .foregroundStyle(.white).background(RoundedRectangle(cornerRadius: 8).fill(Color.slab)).overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.edge, lineWidth: 2))
                .accessibilityLabel("Închide")
        }
    }
}
struct CoinLabel: View {
    var n: Int, size: CGFloat
    init(_ n: Int, size: CGFloat = 16) { self.n = n; self.size = size }
    var body: some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3).fill(Color.gold).frame(width: size * 0.72, height: size * 0.72).overlay(RoundedRectangle(cornerRadius: 1).fill(.black.opacity(0.25)).padding(size * 0.2)).rotationEffect(.degrees(45))
            Text("\(n)").font(.chunky(size)).monospacedDigit().foregroundStyle(Color.gold)
        }
    }
}
/// Celulă de obiect: iconiță, raritate, putere, locuri de rune.
struct ItemCell: View {
    var item: Item, size: CGFloat = 58, selected = false, equipped = false
    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            RoundedRectangle(cornerRadius: 8).fill(LinearGradient(colors: [item.rarity.color.opacity(0.42), Color.ink], startPoint: .top, endPoint: .bottom))
            Image(uiImage: IconCache.item(item)).resizable().scaledToFit().padding(size * 0.07)
            Text("\(item.power)").font(.chunky(size * 0.22)).foregroundStyle(.white).padding(.horizontal, 4).background(RoundedRectangle(cornerRadius: 3).fill(.black.opacity(0.65))).padding(3)
        }
        .frame(width: size, height: size)
        .overlay(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: 2) {
                if equipped { Image(systemName: "checkmark").font(.system(size: size * 0.16, weight: .black)).foregroundStyle(Color.ink).padding(3).background(RoundedRectangle(cornerRadius: 3).fill(Color.leaf)) }
                if item.isNew { Text("NOU").font(.chunky(size * 0.15)).foregroundStyle(Color.ink).padding(.horizontal, 3).background(RoundedRectangle(cornerRadius: 3).fill(Color.gold)) }
            }.padding(3)
        }
        .overlay(alignment: .bottomLeading) { HStack(spacing: 2) { ForEach(0..<item.slots.count, id: \.self) { k in Rectangle().fill(item.slots[k].tier > 0 ? Color.ember : .white.opacity(0.45)).frame(width: 5, height: 5).rotationEffect(.degrees(45)) } }.padding(6) }
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(selected ? .white : item.rarity.color.opacity(0.75), lineWidth: selected ? 3 : 1.5))
    }
}
struct RelicCell: View {
    var id: String?, size: CGFloat = 46, selected = false, badge: String?
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8).fill(Color.ink)
            if let id { Image(uiImage: IconCache.relic(id)).resizable().scaledToFit().padding(size * 0.06) } else { Image(systemName: "plus").foregroundStyle(.white.opacity(0.3)) }
        }
        .frame(width: size, height: size).overlay(RoundedRectangle(cornerRadius: 8).stroke(selected ? .white : Color.purple.opacity(0.8), lineWidth: selected ? 3 : 1.5))
        .overlay(alignment: .topLeading) { if let badge { Text(badge).font(.chunky(11)).foregroundStyle(Color.ink).padding(.horizontal, 4).background(RoundedRectangle(cornerRadius: 3).fill(Color.leaf)).padding(3) } }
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
struct Meter: View {
    var value: Double, color: Color, height: CGFloat = 12
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4).fill(.black.opacity(0.6))
                RoundedRectangle(cornerRadius: 3).fill(color).overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.3)).frame(height: 2).padding(.horizontal, 3) }.frame(width: max(0, (g.size.width - 4) * min(1, max(0, value)))).padding(2)
            }
        }.frame(height: height).animation(.easeOut(duration: 0.18), value: value)
    }
}
