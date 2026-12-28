import SwiftUI

/// Antetul meniurilor: titlu, monede, închidere.
struct PanelHeader: View {
    @EnvironmentObject var game: Game
    var title: String, coins = true
    var body: some View {
        HStack(spacing: 14) {
            CarvedTitle(title, 26)
            Spacer()
            if coins { CoinLabel(game.save.coins).padding(.horizontal, 14).frame(height: 40).background(ArtFrame(.capsule)) }
            Button { game.close() } label: { Symbol("inchide", 24).frame(width: 44, height: 44).background(ArtFrame(.stone)).contentShape(Rectangle()) }.buttonStyle(CellButton())
                .accessibilityLabel("Închide")
        }
    }
}
