import SwiftUI
import VatraCore

struct HUDView: View {
    @EnvironmentObject var game: Game
    var body: some View {
        let h = game.hud, camp = game.sim.mode == .camp
        ZStack {
            VStack(spacing: 0) {
                HStack(alignment: .top) {
                    VitalsView(h: h, camp: camp)
                    Spacer()
                    HStack(spacing: 8) {
                        if !camp && game.sim.mode != .tutorial { lives(h.lives) }
                        CoinLabel(h.coins, size: 15).padding(.horizontal, 14).frame(height: 40).background(ArtFrame(.capsule)).bump(h.coins, 1.1)
                        icon("tolba", "Inventory", badge: game.save.inventory.contains(where: \.isNew) || game.save.runePointsFree > 0) { game.panel = .inventory }
                        icon(camp ? "rotita" : "pauza", camp ? "Settings" : "Pause", badge: false) { game.panel = camp ? .settings : .pause }
                    }
                }
                Spacer()
            }
            VStack(spacing: 6) {
                Spacer().frame(height: 48) // sub rândul de sus, ca să nu acopere viețile și monedele
                if let d = h.dps { Text("\(d) damage per second").font(.chunky(16)).foregroundStyle(Color.gold).framed(.plate, h: 14, v: 8) }
                if let b = game.banner {
                    VStack(spacing: 3) { CarvedTitle(b.title, 34); RuneDivider(); Text(b.subtitle).font(.chunky(15, .semibold)).shadow(color: .black, radius: 2).shadow(color: .black, radius: 3) }
                        .padding(.top, 6).transition(.scale(scale: 0.8).combined(with: .opacity))
                }
                Spacer()
                if let b = h.boss { BossBar(b: b).padding(.bottom, 4).transition(.move(edge: .bottom).combined(with: .opacity)) } // jos, între joystick și butoane: capul bossului rămâne vizibil
            }.allowsHitTesting(false)
            VStack(alignment: .leading, spacing: 5) {
                Spacer().frame(height: 84)
                // obiectivul și sfaturile stau sub viață, nu peste luptă
                if h.boss == nil, h.tutorial == nil, !h.objective.isEmpty { HStack(spacing: 6) { Symbol("harta", 18); Text(h.objective).font(.chunky(12)) }.framed(.plate, h: 11, v: 6).bump(h.objective, 1.08) }
                if let t = h.tutorial { TutorialCard(text: t) }
                ForEach(game.toasts) { t in
                    HStack(spacing: 7) { if let i = t.icon { Image(uiImage: i).resizable().scaledToFit().frame(width: 26, height: 26) }; Text(t.text).font(.chunky(13)).foregroundStyle(t.color) }
                        .framed(.plate, h: 11, v: 6).transition(.move(edge: .leading).combined(with: .opacity))
                }
                Spacer()
            }.frame(maxWidth: .infinity, alignment: .leading).allowsHitTesting(false)
        }
        .foregroundStyle(.white).padding(.top, 10).padding(.horizontal, 8)
    }
    private func lives(_ n: Int) -> some View {
        HStack(spacing: 2) { ForEach(0..<GameData.shared.progression.hero.lives, id: \.self) { k in Symbol("viata", 24).saturation(k < n ? 1 : 0).opacity(k < n ? 1 : 0.28) } }
            .padding(.horizontal, 13).frame(height: 40).background(ArtFrame(.capsule)).bump(n, 1.2).accessibilityElement(children: .ignore).accessibilityLabel("Lives: \(n)")
    }
    private func icon(_ s: String, _ label: String, badge: Bool, _ f: @escaping () -> Void) -> some View {
        Button(action: f) { Symbol(s, 27).frame(width: 44, height: 44).background(ArtFrame(.stone)).contentShape(Rectangle()) }.buttonStyle(CellButton())
            .overlay(alignment: .topTrailing) { if badge { Rectangle().fill(Color.gold).frame(width: 9, height: 9).overlay(Rectangle().stroke(Color.ink, lineWidth: 1.5)).rotationEffect(.degrees(45)).offset(x: 2, y: -2) } }.accessibilityLabel(label)
    }
}
private struct VitalsView: View {
    var h: HUDState, camp: Bool
    private var low: Bool { h.hp / h.maxHP < 0.3 }
    var body: some View {
        HStack(spacing: 6) {
            Disc(radius: 25).overlay(Text("\(h.level)").font(.carved(17)).foregroundStyle(.white).shadow(color: .black, radius: 1)).bump(h.level, 1.35).accessibilityElement(children: .ignore).accessibilityLabel("Level \(h.level)")
            VStack(alignment: .leading, spacing: 3) {
                Meter(value: h.hp / h.maxHP, accent: .blood, height: 22).frame(width: 178)
                    .overlay { HStack(spacing: 5) { Text("\(Int(h.hp.rounded(.up))) / \(Int(h.maxHP.rounded(.up)))").monospacedDigit(); if h.shield > 0 { Symbol("scut", 16); Text("\(Int(h.shield))") } }.font(.chunky(12)).shadow(color: .black, radius: 1).shadow(color: .black, radius: 1) }
                    .overlay { if low { ArtFrame(.selected).colorMultiply(.blood).phaseAnimator([0.25, 1]) { v, o in v.opacity(o) } animation: { _ in .easeInOut(duration: 0.5) } } }
                    .bump(Int(h.hp), 1.03)
                HStack(spacing: 3) { Meter(value: camp ? h.levelProgress : h.essence, accent: camp ? .ember : .sky, height: 14).frame(width: 136); Symbol(camp ? "stea" : "esenta", 18) }
            }
        }
    }
}
private struct BossBar: View {
    var b: HUDState.Boss
    var body: some View {
        HStack(spacing: -6) {
            Disc(radius: 27, accent: .blood).overlay(Image(uiImage: IconCache.portrait(b.id)).resizable().scaledToFit().frame(width: 38, height: 38).clipShape(Circle())).bump(b.phase, 1.3).zIndex(1)
            VStack(spacing: 1) {
                Text(b.name).font(.carved(16)).foregroundStyle(.white).shadow(color: .black, radius: 1).shadow(color: .black, radius: 2)
                Meter(value: b.hp, accent: .blood, height: 20).frame(width: Style.wide ? 268 : 212)
                    // cele două praguri de fază: rombul se aprinde când a fost trecut
                    .overlay { GeometryReader { g in ForEach(Array(b.marks.enumerated()), id: \.offset) { n, at in let k = n + 1; Rectangle().fill(b.phase >= k ? Color.ember : Color.ink).frame(width: 9, height: 9).overlay(Rectangle().stroke(Color.gold, lineWidth: 1.5)).rotationEffect(.degrees(45)).position(x: g.size.width * at, y: g.size.height / 2) } } }
            }
        }.accessibilityElement(children: .ignore).accessibilityLabel("\(b.name), phase \(b.phase + 1), health \(Int(b.hp * 100))%")
    }
}
private struct TutorialCard: View {
    @EnvironmentObject var game: Game
    var text: String
    var body: some View { Text(text).font(.chunky(15)).fixedSize(horizontal: false, vertical: true).frame(maxWidth: 230, alignment: .leading).framed(.panel, h: 18, v: 12).animation(.default, value: text) }
}
