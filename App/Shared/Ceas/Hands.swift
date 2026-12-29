import Combine
import SwiftUI
import VatraCore
import VatraVoxel

/// Pașii coroanei. Pe telefon vin de la rotița desenată lângă ecranul de ceas.
final class CrownTicks { let turns = PassthroughSubject<Int, Never>() }
/// Ascultă coroana cât e pe ecran.
struct CrownCatcher: View {
    @EnvironmentObject var game: WatchGame
    /// Pasul tactil al sistemului. În meniuri jocul îl dă singur, la fiecare pagină, altfel s-ar simți de două ori.
    var buzz = true
    let step: (Int) -> Void
    #if os(watchOS)
    @State private var raw = 0.0
    @State private var last = 0
    @FocusState private var focus: Bool
    var body: some View {
        Color.clear.focusable().focused($focus)
            .digitalCrownRotation($raw, from: -500, through: 500, by: 1, sensitivity: .low, isContinuous: true, isHapticFeedbackEnabled: buzz)
            .onChange(of: raw) { _, v in let n = Int(v.rounded()), d = n - last; guard d != 0 else { return }; last = n; if abs(d) < 400 { step(d) } }
            .onAppear { focus = true }.accessibilityHidden(true)
    }
    #else
    var body: some View { Color.clear.onReceive(game.crownTicks.turns) { step($0) }.accessibilityHidden(true) }
    #endif
}

/// Suprafața care citește degetul, oriunde pe ecran.
struct TouchSurface: View {
    /// Al doilea deget cere un alt gest de sistem, folosit doar când opțiunea e pornită.
    var second = false
    let send: (AnyHashable, TouchPad.Phase, CGPoint, Double) -> Void
    let lost: () -> Void
    @GestureState private var held = false
    var body: some View {
        if second, #available(iOS 18.0, watchOS 11.0, *) {
            Color.clear.contentShape(Rectangle()).gesture(SpatialEventGesture().onChanged(spatial).onEnded { spatial($0); lost() })
        } else {
            Color.clear.contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .local).updating($held) { _, h, _ in h = true }
                    .onChanged { v in send(0, .active, v.location, v.time.timeIntervalSinceReferenceDate) }
                    .onEnded { v in send(0, .ended, v.location, v.time.timeIntervalSinceReferenceDate) })
                .onChange(of: held) { _, h in if !h { lost() } } // și când sistemul întrerupe gestul
        }
    }
    @available(iOS 18.0, watchOS 11.0, *) private func spatial(_ all: SpatialEventCollection) {
        for e in all { send(e.id, e.phase == .active ? .active : e.phase == .ended ? .ended : .cancelled, e.location, e.timestamp) }
    }
}

/// Gesturile care se pot arăta și exersa.
enum HandMove: Int, CaseIterable {
    case drag, lift, flick, tap, crown, pinch, second
    static let practice: [HandMove] = [.drag, .flick, .tap, .crown, .pinch, .second]
    var title: String { switch self { case .drag, .lift: "Mers"; case .flick: "Rostogolire"; case .tap: "Relicva"; case .crown: "Coroana"; case .pinch: "Două degete"; case .second: "Al doilea deget" } }
    var text: String {
        switch self {
        case .drag: "Ține și trage. Ridici, eroul atacă"
        case .lift: "Ridică degetul. Eroul atacă singur"
        case .flick: "Mișcă scurt și repede"
        case .tap: "Atinge scurt, oriunde"
        case .crown: "Rotește: alegi altă relicvă"
        case .pinch: "Lipește degetele de două ori"
        case .second: "Atinge cu alt deget"
        }
    }
    /// Cât durează o buclă și momentul cel mai grăitor, pentru imaginile oprite.
    var time: Double { switch self { case .drag: 2.4; case .lift: 2.2; case .flick: 1.5; case .tap: 1.4; case .crown: 2; case .pinch: 1.8; case .second: 2 } }
    var still: Double { switch self { case .drag: 0.55; case .lift: 0.5; case .flick: 0.36; case .tap: 0.3; case .crown: 0.4; case .pinch: 0.28; case .second: 0.45 } }
}
/// Mâna animată care arată exact gestul. Vârful degetului e în centrul imaginii.
struct HandHint: View {
    let move: HandMove
    var slow = false, frozen = false
    @State private var start = Date()
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: frozen)) { c in
            let t = frozen ? move.still : (c.date.timeIntervalSince(start) / (move.time * (slow ? 1.8 : 1))).truncatingRemainder(dividingBy: 1)
            picture(max(0, t))
        }.frame(width: 130, height: 104).accessibilityHidden(true).onAppear { start = Date() }
    }
    private func ease(_ t: Double, _ a: Double, _ b: Double) -> Double { let u = min(1, max(0, (t - a) / (b - a))); return u * u * (3 - 2 * u) }
    @ViewBuilder private func picture(_ t: Double) -> some View {
        switch move {
        case .drag:
            let u = ease(t, 0.16, 0.42), x = -26 + 52 * u, y = 14 - 24 * u, on = t > 0.1 && t < 0.86
            ZStack { Capsule().fill(Color.gold.opacity(on ? 0.5 : 0)).frame(width: 58 * u, height: 7).rotationEffect(.radians(atan2(-24, 52))).offset(x: -26 + 26 * u, y: 14 - 12 * u); ring(on ? 1 : 0).offset(x: -26, y: 14); hand(x, y, down: on) }
        case .lift:
            let up = ease(t, 0.35, 0.55)
            ZStack { ring(up < 1 ? 1 : 0).scaleEffect(1 + up * 1.2).opacity(1 - up); Symbol("sabie", 40).scaleEffect(0.6 + 0.5 * ease(t, 0.5, 0.64)).rotationEffect(.degrees(-50 + 80 * ease(t, 0.58, 0.74))).opacity(ease(t, 0.48, 0.56) - ease(t, 0.9, 1)).offset(x: -34, y: -10); hand(0, -28 * up, down: up < 0.3) }
        case .flick:
            let u = ease(t, 0.22, 0.42), on = t > 0.12 && t < 0.42
            ZStack { Capsule().fill(LinearGradient(colors: [.clear, .sky], startPoint: .leading, endPoint: .trailing)).frame(width: max(1, 76 * u), height: 13).offset(x: -38 + 38 * u).opacity(1 - ease(t, 0.45, 0.7)); hand(-38 + 76 * u, -16 * ease(t, 0.42, 0.52), down: on) }
        case .tap:
            let on = t > 0.2 && t < 0.38, u = ease(t, 0.24, 0.55)
            ZStack { ring(1).scaleEffect(0.5 + 1.4 * u).opacity(t > 0.22 ? 1 - u : 0); hand(0, on ? 0 : -12, down: on) }
        case .crown:
            let u = ease(t, 0.1, 0.7)
            HStack(spacing: 10) { Symbol("rotita", 54).rotation3DEffect(.degrees(70), axis: (0, 1, 0)).rotationEffect(.degrees(0)).offset(y: 0).overlay { Symbol("sus", 26).offset(x: 34, y: 18 - 36 * u).opacity(1 - ease(t, 0.75, 0.95)) } }
        case .pinch:
            let a = abs(sin(min(1, max(0, (t - 0.1) / 0.5)) * 2 * .pi)), gap = 15 - 13 * a
            ZStack { ring(1).scaleEffect(1.25).opacity(a > 0.9 ? 1 : 0.15); finger(.degrees(-38)).offset(x: -gap - 13, y: 20); finger(.degrees(38)).offset(x: gap + 13, y: 20) }
        case .second:
            let on = t > 0.4 && t < 0.56, u = ease(t, 0.42, 0.7)
            ZStack { ring(1).offset(x: -34, y: 6); hand(-34, 6, down: true); ring(1).scaleEffect(0.5 + 1.3 * u).opacity(t > 0.4 ? 1 - u : 0).offset(x: 34, y: -8); hand(34, on ? -8 : -20, down: on) }
        }
    }
    private func finger(_ a: Angle) -> some View { Capsule().fill(Color(red: 0.96, green: 0.9, blue: 0.82)).frame(width: 17, height: 58).overlay(Capsule().stroke(Color.ink, lineWidth: 2)).rotationEffect(a) }
    private func ring(_ o: Double) -> some View { Circle().stroke(Color.gold, lineWidth: 3).frame(width: 36, height: 36).opacity(o) }
    private func hand(_ x: Double, _ y: Double, down: Bool) -> some View { Symbol("mana", 56).scaleEffect(down ? 0.9 : 1.04, anchor: UnitPoint(x: 0.25, y: 0)).shadow(color: .black.opacity(0.7), radius: down ? 2 : 6, y: down ? 1 : 6).offset(x: x + 14, y: y + 24) }
}

/// Pagina „Gesturi”: câte un ecran pentru fiecare, unde gestul se exersează pe loc.
struct GesturesView: View {
    @EnvironmentObject var game: WatchGame
    @State private var k = 0
    @State private var done = 0
    @State private var note: String?
    @State private var pad = TouchPad(TouchReader())
    private var move: HandMove { HandMove.practice[k] }
    var body: some View {
        VStack(spacing: 3) {
            Text(move.title).font(.carved(18)).foregroundStyle(Color.gold)
            Text(move.text).font(.chunky(14)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.86).frame(height: 36)
            ZStack {
                RoundedRectangle(cornerRadius: 12).fill(.black.opacity(0.35)).overlay(RoundedRectangle(cornerRadius: 12).stroke(done > 0 ? Color.leaf : .white.opacity(0.18), lineWidth: 2))
                HandHint(move: move, frozen: game.demo != nil).id(k).opacity(note == nil ? 1 : 0.25)
                if let note { HStack(spacing: 5) { if done > 0 { Symbol("bifa", 26) }; Text(note).font(.chunky(16)).multilineTextAlignment(.center) }.padding(6) }
                if move == .crown { CrownCatcher { _ in good() } }
                if move == .pinch { pinch } else { TouchSurface(second: move == .second, send: touch) { pad.cancel() } }
            }.frame(maxHeight: .infinity)
            HStack(spacing: 0) {
                arrow("stanga", -1, "Gestul dinainte")
                Text("\(k + 1) din \(HandMove.practice.count)").font(.chunky(13)).frame(maxWidth: .infinity)
                arrow("dreapta", 1, "Gestul următor")
            }
        }.foregroundStyle(.white).padding(.horizontal, 8).background(WatchBackdrop())
    }
    private func arrow(_ s: String, _ d: Int, _ l: String) -> some View { Button { let n = HandMove.practice.count; k = (k + d + n) % n; done = 0; note = nil; pad = TouchPad(TouchReader()) } label: { Symbol(s, 22).frame(width: 60, height: 44).contentShape(Rectangle()) }.buttonStyle(CellButton()).accessibilityLabel(l) }
    private func good() { done += 1; say(done == 1 ? "Bravo!" : "Bravo! \(done)"); game.play(.win) }
    private func say(_ t: String) { note = t; let n = done, i = k; DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { if n == done, i == k { note = nil } } }
    @ViewBuilder private var pinch: some View {
        let b = Button { good() } label: { Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(RoundedRectangle(cornerRadius: 12)) }.buttonStyle(.plain).accessibilityLabel("Exersează")
        #if os(watchOS)
        if #available(watchOS 11.0, *) { b.handGestureShortcut(.primaryAction) } else { b }
        #else
        b.disabled(true).overlay(alignment: .bottom) { Text("Doar pe ceasul adevărat").font(.chunky(12, .medium)).foregroundStyle(.white.opacity(0.8)).padding(.bottom, 6) }
        #endif
    }
    private func touch(_ id: AnyHashable, _ p: TouchPad.Phase, _ at: CGPoint, _ t: Double) {
        let was = pad.reader.down, two = pad.most
        let c = pad.handle(id, p, Vec2(at.x, at.y), t)
        if move == .second {
            if c == .relic, pad.reader.down { good() } else if was, !pad.reader.down { note = two > 1 ? note : "Ține un deget și atinge cu altul" }
            return
        }
        guard c != nil || (was && !pad.reader.down) else { return }
        let g: TouchReader.Gesture? = if case .roll = c { .flick } else { pad.reader.last }
        switch (move, g) {
        case (.drag, .drag?), (.flick, .flick?), (.tap, .tap?): good()
        case (.crown, _): say("Rotește coroana")
        case (_, .tap?): say("Asta e atingere")
        case (_, .flick?): say("Asta e glisare")
        case (_, .drag?): say("Asta e tragere")
        case (_, .press?): say("Ai ținut pe loc")
        default: break
        }
    }
}

/// După două săptămâni fără joc: cele trei gesturi, pe un singur ecran.
struct RemindView: View {
    @EnvironmentObject var game: WatchGame
    var body: some View {
        GeometryReader { g in
            let small = g.size.height < 190
            VStack(spacing: small ? 4 : 6) {
                Text("Bine ai revenit").font(.carved(small ? 16 : 19)).foregroundStyle(Color.gold)
                row("dreapta", "Ține și trage", "mergi", small)
                row("rostogol", "Glisează", "te ferești", small)
                row("esenta", "Atinge", "relicva", small)
                Button { game.reminded() } label: { Text("Am înțeles").font(.chunky(17)).frame(maxWidth: .infinity, minHeight: 44) }.buttonStyle(WatchButton(kind: .primary, down: .primaryDown))
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        }.foregroundStyle(.white).padding(.horizontal, 6).background(WatchBackdrop())
    }
    private func row(_ s: String, _ a: String, _ b: String, _ small: Bool) -> some View { HStack(spacing: 5) { Symbol(s, small ? 20 : 26); Text(a).font(.chunky(small ? 14 : 15)).layoutPriority(1); Spacer(minLength: 0); Text(b).font(.chunky(small ? 13 : 14)).foregroundStyle(Color.gold) }.lineLimit(1).minimumScaleFactor(0.75).padding(.horizontal, small ? 8 : 10).frame(height: small ? 31 : 36).background(ArtFrame(.stone)) }
}
