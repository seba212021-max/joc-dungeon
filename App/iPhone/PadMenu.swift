import SwiftUI
import UIKit

/// Navigarea meniurilor cu un controller sau cu tastatura: un cadru alb arată butonul ales.
@MainActor final class PadMenu: ObservableObject {
    static let shared = PadMenu()
    @Published private(set) var current: ObjectIdentifier?
    @Published private(set) var active = false
    /// Vibrația scurtă de la orice atingere de buton.
    var feedback: (() -> Void)?
    private let spots = NSHashTable<PadSpotView>.weakObjects()

    func add(_ v: PadSpotView) { spots.add(v) }
    func remove(_ v: PadSpotView) { spots.remove(v); if current == ObjectIdentifier(v) { DispatchQueue.main.async { self.current = nil } } }
    func hide() { if active { active = false; current = nil } }

    /// Doar stratul de deasupra primește comenzi (un meniu deschis peste ecranul de titlu, de exemplu).
    private var usable: [PadSpotView] {
        let all = spots.allObjects.filter { $0.window != nil && $0.isEnabled && $0.bounds.width > 1 }, top = all.map(\.layerIndex).max() ?? 0
        return all.filter { $0.layerIndex == top }
    }
    func move(_ dx: Int, _ dy: Int) {
        let list = usable
        active = true
        guard let now = list.first(where: { ObjectIdentifier($0) == current }) else { select(list.min { ($0.middle.y, $0.middle.x) < ($1.middle.y, $1.middle.x) }); return }
        if dx != 0, let f = now.adjust { f(Double(dx)); return }
        let from = now.middle
        // cel mai apropiat buton în direcția cerută; abaterea laterală costă mai mult
        let next = list.compactMap { v -> (PadSpotView, CGFloat)? in
            guard v !== now else { return nil }
            let x = v.middle.x - from.x, y = v.middle.y - from.y
            let along = dx != 0 ? x * CGFloat(dx) : y * CGFloat(dy), side = abs(dx != 0 ? y : x)
            return along > 4 ? (v, along + side * 2.2) : nil
        }.min { $0.1 < $1.1 }?.0
        if let next { select(next) }
    }
    func press() {
        guard active, let v = usable.first(where: { ObjectIdentifier($0) == current }) else { move(0, 1); return }
        if let a = v.action { a() } else { v.adjust?(1) }
    }
    private func select(_ v: PadSpotView?) { guard let v else { return }; current = ObjectIdentifier(v); v.reveal() }
}

/// Marchează poziția unui buton pe ecran, fără să prindă atingeri.
final class PadSpotView: UIView {
    var action: (() -> Void)?, adjust: ((Double) -> Void)?, isEnabled = true, layerIndex = 0
    var middle: CGPoint { let r = convert(bounds, to: nil); return CGPoint(x: r.midX, y: r.midY) }
    override func didMoveToWindow() { super.didMoveToWindow(); if window == nil { PadMenu.shared.remove(self) } else { PadMenu.shared.add(self) } }
    func reveal() {
        var v = superview
        while let x = v { if let s = x as? UIScrollView { s.scrollRectToVisible(convert(bounds, to: s).insetBy(dx: -12, dy: -24), animated: true); return }; v = x.superview }
    }
}
private struct PadSpot: UIViewRepresentable {
    var enabled: Bool, layer: Int, action: (() -> Void)?, adjust: ((Double) -> Void)?
    @Binding var id: ObjectIdentifier?
    func makeUIView(context: Context) -> PadSpotView {
        let v = PadSpotView(); v.isUserInteractionEnabled = false; v.backgroundColor = .clear
        DispatchQueue.main.async { id = ObjectIdentifier(v) }
        return v
    }
    func updateUIView(_ v: PadSpotView, context: Context) { v.action = action; v.adjust = adjust; v.isEnabled = enabled; v.layerIndex = layer }
}
private struct PadLayerKey: EnvironmentKey { static let defaultValue = 0 }
extension EnvironmentValues { var padLayer: Int { get { self[PadLayerKey.self] } set { self[PadLayerKey.self] = newValue } } }

private struct PadTarget: ViewModifier {
    @ObservedObject private var menu = PadMenu.shared
    @Environment(\.isEnabled) private var enabled
    @Environment(\.padLayer) private var layer
    @State private var id: ObjectIdentifier?
    var action: (() -> Void)?, adjust: ((Double) -> Void)?
    func body(content: Content) -> some View {
        content.background(PadSpot(enabled: enabled, layer: layer, action: action, adjust: adjust, id: $id))
            .overlay { if menu.active, let id, id == menu.current { RoundedRectangle(cornerRadius: 9).stroke(.white, lineWidth: 3).padding(-3).allowsHitTesting(false) } }
    }
}
extension View {
    /// `adjust` primește stânga/dreapta (-1 sau 1), pentru cursoare și liste.
    func padTarget(_ action: (() -> Void)? = nil, adjust: ((Double) -> Void)? = nil) -> some View { modifier(PadTarget(action: action, adjust: adjust)) }
}

/// Butonul din SwiftUI, dar care poate fi ales și cu controllerul. Numele îl acoperă intenționat pe cel standard în tot targetul.
struct Button<Label: View>: View {
    private let action: () -> Void, label: Label
    init(action: @escaping () -> Void, @ViewBuilder label: () -> Label) { self.action = action; self.label = label() }
    var body: some View { SwiftUI.Button(action: { PadMenu.shared.feedback?(); action() }) { label }.padTarget(action) }
}
extension Button where Label == Text {
    init(_ title: String, action: @escaping () -> Void) { self.init(action: action) { Text(title) } }
}
