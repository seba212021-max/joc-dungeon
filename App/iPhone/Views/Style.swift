import SwiftUI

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
