import SpriteKit
#if os(watchOS)
import WatchKit
#endif
import SwiftUI
import VatraCore
import VatraVoxel

/// Lupta: tot ecranul e suprafață de atins. Pe el stau doar viața, valul și o iconiță mică a relicvei.
struct ArenaView: View {
    @EnvironmentObject var game: WatchGame
    /// Pe ceas, `SpriteView` nu are opțiuni; ordinea o dau oricum adâncimile.
    private func picture(_ s: ArenaScene) -> SpriteView {
        #if os(watchOS)
        return SpriteView(scene: s, isPaused: game.still, preferredFramesPerSecond: game.fps)
        #else
        return SpriteView(scene: s, isPaused: game.still, preferredFramesPerSecond: game.fps, options: [.ignoresSiblingOrder])
        #endif
    }
    var body: some View {
        let h = game.hud, l = game.lesson, left = game.options.leftHand
        GeometryReader { g in
            let w = g.size.width
            ZStack(alignment: .topLeading) {
                Color.black
                if game.crownPicks, !game.leaving { CrownCatcher { game.turnCrown($0) } }
                if let s = game.scene { picture(s).id(ObjectIdentifier(s)) }
                if l == nil { LifeArc(value: h.hp, shield: h.shield, corner: w * 0.235) }
                top(h, l, w).padding(.leading, w * 0.075).padding(.top, w * 0.055)
                if let id = game.relicID, l.map({ $0.step.rawValue >= LessonStep.relic.rawValue && !$0.resting }) ?? true, !game.options.bigButton || l != nil { corner(RelicBadge(id: id, hud: h, size: 34, call: l?.step == .relic), left ? .bottomTrailing : .bottomLeading, w * 0.06) }
                if let f = h.fps { Text(f).font(.chunky(13)).monospacedDigit().foregroundStyle(Color.gold).padding(.horizontal, 7).padding(.vertical, 2).background(Capsule().fill(.black.opacity(0.6))).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom).padding(.bottom, 5).allowsHitTesting(false) }
                if let m = h.message { CarvedTitle(m, 26).multilineTextAlignment(.center).minimumScaleFactor(0.6).padding(.horizontal, 10).frame(maxWidth: .infinity).padding(.top, g.size.height * 0.22) }
                if let t = h.tip { plate(t, w).padding(.top, g.size.height * 0.17) }
                if let l { LessonCard(lesson: l, frozen: game.scene?.frozen == true).id(l.step) }
                TouchSurface(second: game.options.secondFinger, send: game.touch) { game.touchLost() }.accessibilityHidden(true)
                if game.options.bigButton, l == nil, let id = game.relicID { corner(big(id, h), left ? .bottomLeading : .bottomTrailing, 5) }
                if game.crownShown, let id = game.relicID { CrownPick(id: id).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: crownLeft ? .leading : .trailing).padding(.bottom, g.size.height * 0.44).allowsHitTesting(false) }
                if game.countdown > 0 { CarvedTitle("\(game.countdown)", 64).frame(maxWidth: .infinity, maxHeight: .infinity).background(.black.opacity(0.35)).allowsHitTesting(false) } // degetul trece prin ea: pauza merge și acum
                if game.fingerSpot { Ellipse().fill(Color(red: 0.78, green: 0.58, blue: 0.48)).frame(width: 74, height: 88).position(x: w * 0.6, y: g.size.height * 0.78) }
                if game.leaving { PauseCard(lesson: l != nil) }
            }
        }
        .ignoresSafeArea()
        .animation(.easeOut(duration: 0.15), value: game.crownShown)
    }
    private var crownLeft: Bool {
        #if os(watchOS)
        WKInterfaceDevice.current().crownOrientation == .left
        #else
        false
        #endif
    }
    private func corner<V: View>(_ v: V, _ a: Alignment, _ pad: CGFloat) -> some View { v.padding(pad).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: a) }
    @ViewBuilder private func top(_ h: ArenaHUD, _ l: LessonHUD?, _ w: CGFloat) -> some View {
        if l != nil {
            // o atingere în colț deschide pauza, unde tutorialul se poate sări
            Text("Sari").font(.chunky(14)).foregroundStyle(.white.opacity(0.9)).padding(.horizontal, 9).frame(height: 26).background(ArtFrame(.stone))
        } else {
            HStack(spacing: 6) {
                Symbol("pauza", 15).frame(width: 26, height: 26).background(ArtFrame(.stone)).accessibilityElement().accessibilityLabel("Pauză").accessibilityAddTraits(.isButton).accessibilityAction { game.pause() }
                if let b = h.boss {
                    // viața bossului, în locul valurilor
                    HStack(spacing: 4) { Symbol("craniu", 18); GeometryReader { r in ZStack(alignment: .leading) { Capsule().fill(.black.opacity(0.75)); Capsule().fill(Color.blood).frame(width: max(0, r.size.width - 3) * b).padding(1.5) } }.frame(width: w * 0.24, height: 8) }.accessibilityElement().accessibilityLabel("Bossul").accessibilityValue("\(Int((b * 100).rounded())) la sută")
                } else { HStack(spacing: 4) { ForEach(0..<h.waves, id: \.self) { k in Rectangle().fill(k < h.wave ? Color.ember : .black.opacity(0.6)).frame(width: 7, height: 7).overlay(Rectangle().stroke(k < h.wave ? Color.gold : .white.opacity(0.4), lineWidth: 1)).rotationEffect(.degrees(45)) } }.accessibilityElement().accessibilityLabel("Valul \(h.wave) din \(h.waves)") }
            }
        }
    }
    private func plate(_ t: String, _ w: CGFloat) -> some View { Text(t).font(.chunky(15)).foregroundStyle(.white).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8).padding(.horizontal, 10).padding(.vertical, 5).background(RoundedRectangle(cornerRadius: 10).fill(.black.opacity(0.72))).frame(width: w * 0.88).frame(maxWidth: .infinity) }
    private func big(_ id: String, _ h: ArenaHUD) -> some View {
        RelicBadge(id: id, hud: h, size: 66, call: false).frame(width: 72, height: 72)
    }
}

/// Viața: un arc subțire lipit de marginea stângă a ecranului, plin de jos în sus.
struct LifeArc: View {
    let value: Double, shield: Bool, corner: CGFloat
    private struct Edge: Shape {
        var fill: Double, corner: CGFloat; let inset: CGFloat = 4.5
        var animatableData: Double { get { fill } set { fill = newValue } }
        func path(in r: CGRect) -> Path {
            let q = corner - inset, x = r.minX + inset; var p = Path()
            p.addArc(center: CGPoint(x: x + q, y: r.maxY - inset - q), radius: q, startAngle: .degrees(100), endAngle: .degrees(180), clockwise: false)
            p.addArc(center: CGPoint(x: x + q, y: r.minY + inset + q), radius: q, startAngle: .degrees(180), endAngle: .degrees(222), clockwise: false)
            return p.trimmedPath(from: 0, to: max(0, min(1, fill)))
        }
    }
    var body: some View {
        let low = value < 0.3
        ZStack {
            Edge(fill: 1, corner: corner).stroke(.black.opacity(0.8), style: .init(lineWidth: 8, lineCap: .round))
            Edge(fill: 1, corner: corner).stroke(.white.opacity(0.18), style: .init(lineWidth: 4.5, lineCap: .round))
            Edge(fill: value, corner: corner).stroke(Color.white.opacity(0.85), style: .init(lineWidth: 4.5, lineCap: .round)).animation(.easeOut(duration: 0.7).delay(0.15), value: value)
            Edge(fill: value, corner: corner).stroke(shield ? Color.sky : low ? .blood : .leaf, style: .init(lineWidth: 4.5, lineCap: .round))
        }.allowsHitTesting(false).accessibilityElement().accessibilityLabel("Viața").accessibilityValue("\(Int((value * 100).rounded())) la sută")
    }
}

/// Relicva aleasă: iconița și inelul de încărcare. Pe ceas e și controlul pornit de atingerea dublă a degetelor; atingerea pe ecran merge oriunde.
struct RelicBadge: View {
    @EnvironmentObject var game: WatchGame
    let id: String, hud: ArenaHUD, size: CGFloat
    var call = false
    /// Mărirea stă în afara butonului, ca forma lui rotundă să nu o taie.
    var body: some View { badge.bump(hud.ready, 1.2).scaleEffect(call ? 1.25 : 1, anchor: .bottomLeading) }
    @ViewBuilder private var badge: some View {
        let b = Button { game.useRelic() } label: { image }.buttonStyle(.plain).accessibilityLabel("Relicva")
        #if os(watchOS)
        if #available(watchOS 11.0, *) { b.clipShape(Circle()).handGestureShortcut(.primaryAction) } else { b }
        #else
        b
        #endif
    }
    private var image: some View {
        ZStack {
            Circle().fill(.black.opacity(0.6)); Circle().stroke(Color.ink, lineWidth: 5)
            Circle().trim(from: 0, to: hud.cooldown > 0.01 ? 1 - hud.cooldown : 1).stroke(hud.ready ? Color.gold : .white.opacity(0.45), style: .init(lineWidth: size > 50 ? 4 : 2.5)).rotationEffect(.degrees(-90)).padding(1.5)
            Image(uiImage: IconCache.relic(id)).resizable().scaledToFit().padding(size * 0.14).saturation(hud.ready ? 1 : 0.25).opacity(hud.ready ? 1 : 0.6)
        }.frame(width: size, height: size)
    }
}
/// Relicva aleasă cu coroana, arătată o clipă lângă ea.
private struct CrownPick: View {
    let id: String
    var body: some View {
        HStack(spacing: 5) {
            Text(GameData.shared.relic(id)?.name ?? "").font(.chunky(13)).foregroundStyle(.white).lineLimit(2).multilineTextAlignment(.trailing).minimumScaleFactor(0.93).frame(maxWidth: 74, alignment: .trailing)
            Image(uiImage: IconCache.relic(id)).resizable().scaledToFit().frame(width: 34, height: 34)
        }.padding(5).background(RoundedRectangle(cornerRadius: 12).fill(.black.opacity(0.75))).padding(3).transition(.opacity)
    }
}
/// O lecție: textul scurt sus, mâna jos, bifa la reușită.
struct LessonCard: View {
    let lesson: LessonHUD
    var frozen = false
    private var hand: HandMove? { switch lesson.step { case .move: .drag; case .strike: lesson.lifted ? .drag : .lift; case .roll: .flick; case .relic: .tap; case .fight, .done: nil } }
    var body: some View {
        GeometryReader { g in
            ZStack {
                if lesson.won {
                    Symbol("bifa", 72).shadow(color: .black, radius: 4).position(x: g.size.width / 2, y: g.size.height * 0.4).transition(.scale(scale: 0.4).combined(with: .opacity))
                } else if !lesson.resting, !lesson.step.text.isEmpty {
                    Text(lesson.text).font(.chunky(18)).foregroundStyle(.white).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.75).padding(.horizontal, 10).padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 12).fill(.black.opacity(0.72))).frame(width: g.size.width * 0.9).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top).padding(.top, g.size.width * 0.055 + 30)
                    if lesson.of > 1 { HStack(spacing: 6) { ForEach(0..<lesson.of, id: \.self) { k in Circle().fill(k < lesson.count ? Color.leaf : .black.opacity(0.6)).frame(width: 9, height: 9).overlay(Circle().stroke(.white.opacity(0.7), lineWidth: 1)) } }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom).padding(.bottom, 24).accessibilityElement().accessibilityLabel("\(lesson.count) din \(lesson.of)") }
                    if lesson.hand, let hand { HandHint(move: hand, slow: lesson.slow, frozen: frozen).position(x: g.size.width / 2, y: g.size.height * 0.76).transition(.opacity) }
                }
                HStack(spacing: 5) { ForEach(0..<5, id: \.self) { k in Rectangle().fill(k < lesson.step.rawValue || lesson.won && k == lesson.step.rawValue ? Color.ember : .black.opacity(0.6)).frame(width: 7, height: 7).overlay(Rectangle().stroke(Color.gold, lineWidth: 1)).rotationEffect(.degrees(45)) } }.position(x: g.size.width / 2, y: g.size.height - 12)
            }
        }.animation(.spring(duration: 0.3), value: lesson).accessibilityElement(children: .combine).accessibilityValue(lesson.way.map { "Lumina e spre " + LessonHUD.ways[$0] } ?? "")
    }
}
/// Pauza: aceleași două butoane mari și în luptă, și în tutorial.
struct PauseCard: View {
    @EnvironmentObject var game: WatchGame
    let lesson: Bool
    var body: some View {
        VStack(spacing: 8) {
            CarvedTitle("Pauză", 24)
            Button { game.resume() } label: { Text("Continuă").font(.chunky(18)).frame(maxWidth: .infinity, minHeight: 50) }.buttonStyle(WatchButton(kind: .primary, down: .primaryDown))
            Button { game.abandon() } label: { Text(lesson ? "Sari peste tutorial" : "Ieși cu prada").font(.chunky(16)).lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity, minHeight: 46) }.buttonStyle(WatchButton())
        }.foregroundStyle(.white).padding(.horizontal, 14).frame(maxWidth: .infinity, maxHeight: .infinity).background(.black.opacity(0.78))
    }
}
