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
                        CoinLabel(h.coins).padding(.horizontal, 10).frame(height: 40).background(RoundedRectangle(cornerRadius: 8).fill(.black.opacity(0.45)))
                        icon("backpack.fill", "Inventar", badge: game.save.inventory.contains(where: \.isNew) || game.save.runePointsFree > 0) { game.panel = .inventory }
                        icon(camp ? "gearshape.fill" : "pause.fill", camp ? "Setări" : "Pauză", badge: false) { game.panel = camp ? .settings : .pause }
                    }
                }
                Spacer()
            }
            VStack(spacing: 6) {
                Spacer().frame(height: 44) // sub rândul de sus, ca să nu acopere viețile și monedele
                if let b = h.boss { BossBar(b: b) } else if !h.objective.isEmpty { Text(h.objective).font(.chunky(14)).padding(.horizontal, 12).padding(.vertical, 6).background(Capsule().fill(.black.opacity(0.5))) }
                if let t = h.tutorial { TutorialCard(text: t) }
                if let d = h.dps { Text("\(d) daune pe secundă").font(.chunky(16)).foregroundStyle(Color.gold).padding(8).background(RoundedRectangle(cornerRadius: 8).fill(.black.opacity(0.5))) }
                if let b = game.banner {
                    VStack(spacing: 2) { Text(b.title).font(.chunky(32, .black)).foregroundStyle(Color.ember); Text(b.subtitle).font(.chunky(15, .semibold)) }
                        .shadow(color: .black, radius: 4).padding(.top, 8).transition(.scale(scale: 0.8).combined(with: .opacity))
                }
                Spacer()
            }.allowsHitTesting(false)
            VStack(alignment: .leading, spacing: 5) {
                Spacer().frame(height: 84)
                ForEach(game.toasts) { t in
                    HStack(spacing: 7) { if let i = t.icon { Image(uiImage: i).resizable().scaledToFit().frame(width: 26, height: 26) }; Text(t.text).font(.chunky(13)).foregroundStyle(t.color) }
                        .padding(.horizontal, 9).padding(.vertical, 5).background(RoundedRectangle(cornerRadius: 7).fill(.black.opacity(0.6))).transition(.move(edge: .leading).combined(with: .opacity))
                }
                Spacer()
            }.frame(maxWidth: .infinity, alignment: .leading).allowsHitTesting(false)
        }
        .foregroundStyle(.white).padding(.top, 10).padding(.horizontal, 8)
    }
    private func lives(_ n: Int) -> some View {
        HStack(spacing: 3) { ForEach(0..<GameData.shared.progression.hero.lives, id: \.self) { k in Image(systemName: "flame.fill").font(.system(size: 15, weight: .black)).foregroundStyle(k < n ? Color.ember : .white.opacity(0.2)) } }
            .padding(.horizontal, 10).frame(height: 40).background(RoundedRectangle(cornerRadius: 8).fill(.black.opacity(0.45))).accessibilityLabel("Vieți: \(n)")
    }
    private func icon(_ s: String, _ label: String, badge: Bool, _ f: @escaping () -> Void) -> some View {
        Button(action: f) { Image(systemName: s).font(.system(size: 18, weight: .bold)).frame(width: 46, height: 40).background(RoundedRectangle(cornerRadius: 8).fill(.black.opacity(0.5))).overlay(RoundedRectangle(cornerRadius: 8).stroke(.white.opacity(0.25), lineWidth: 1.5)) }
            .overlay(alignment: .topTrailing) { if badge { Circle().fill(Color.gold).frame(width: 11, height: 11).offset(x: 3, y: -3) } }.accessibilityLabel(label)
    }
}
private struct VitalsView: View {
    var h: HUDState, camp: Bool
    var body: some View {
        HStack(spacing: 9) {
            Text("\(h.level)").font(.chunky(18, .black)).foregroundStyle(Color.ink).frame(width: 40, height: 40).background(RoundedRectangle(cornerRadius: 7).fill(Color.ember)).accessibilityLabel("Nivel \(h.level)")
            VStack(alignment: .leading, spacing: 4) {
                Meter(value: h.hp / h.maxHP, color: h.hp / h.maxHP < 0.3 ? .blood : Color(red: 0.9, green: 0.32, blue: 0.3), height: 19)
                    .overlay { HStack(spacing: 6) { Text("\(Int(h.hp.rounded(.up))) / \(Int(h.maxHP.rounded(.up)))"); if h.shield > 0 { Label("\(Int(h.shield))", systemImage: "shield.fill") } }.font(.chunky(12)).shadow(color: .black, radius: 1) }
                if camp { Meter(value: h.levelProgress, color: .gold, height: 9) } else { Meter(value: h.essence, color: .sky, height: 9) }
            }.frame(width: 176)
        }
    }
}
private struct BossBar: View {
    var b: HUDState.Boss
    var body: some View {
        VStack(spacing: 3) {
            Text(b.name).font(.chunky(17, .black)).shadow(color: .black, radius: 2)
            Meter(value: b.hp, color: .blood, height: 14).overlay { HStack(spacing: 0) { ForEach(0..<3) { k in Rectangle().fill(.clear).overlay(alignment: .trailing) { if k < 2 { Rectangle().fill(.black.opacity(0.7)).frame(width: 2) } } } } }.frame(width: 290)
        }
    }
}
private struct TutorialCard: View {
    @EnvironmentObject var game: Game
    var text: String
    var body: some View { Text(text).font(.chunky(18)).multilineTextAlignment(.center).padding(.horizontal, 18).padding(.vertical, 10).background(RoundedRectangle(cornerRadius: 10).fill(Color.ink.opacity(0.85)).overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.ember, lineWidth: 2))).animation(.default, value: text) }
}
