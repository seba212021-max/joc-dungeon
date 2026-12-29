import SwiftUI
import VatraCore
import VatraVoxel

/// Aplicația de pe ceas. Ecranele și lupta stau în `App/Shared/Ceas`, folosite și de simulatorul de pe telefon.
@main struct VatraWatchApp: App {
    @StateObject private var game = WatchGame()
    @Environment(\.scenePhase) private var phase
    /// Modelele și primele iconițe se fac în fundal, sub siglă, ca aplicația să se deschidă pe loc.
    @State private var ready = false
    var body: some Scene {
        WindowGroup {
            ZStack {
                if ready { WatchRoot().environmentObject(game) } else { VoxelLogo(unit: 5).frame(maxWidth: .infinity, maxHeight: .infinity).background(WatchBackdrop()) }
            }.task {
                await Task.detached(priority: .userInitiated) {
                    _ = ModelLibrary.shared
                    ["sabie", "stanga", "dreapta", "moneda", "bifa"].forEach { _ = IconCache.symbol($0) }; [UIArt.Frame.plate, .primary, .stone].forEach { _ = Art.image($0) }
                }.value
                ready = true
            }
        }
        .onChange(of: phase) { _, p in if p == .active { game.wake() } else { game.sleep() } }
    }
}
