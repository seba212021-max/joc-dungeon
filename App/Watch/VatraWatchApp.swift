import SwiftUI

/// Aplicația de pe ceas. Ecranele și lupta stau în `App/Shared/Ceas`, folosite și de simulatorul de pe telefon.
@main struct VatraWatchApp: App {
    @StateObject private var game = WatchGame()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup { WatchRoot().environmentObject(game) }
            .onChange(of: phase) { _, p in if p == .active { game.wake() } else { game.sleep() } }
    }
}
