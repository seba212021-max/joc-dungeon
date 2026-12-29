import MetalKit
import SwiftUI
import VatraCore
import VatraVoxel

@main struct VatraApp: App {
    @StateObject private var game = Game()
    var body: some Scene { WindowGroup { RootView().environmentObject(game).preferredColorScheme(.dark).persistentSystemOverlays(.hidden).defersSystemGestures(on: .all).statusBarHidden() } }
}

/// Suprafața de joc: Metal dedesubt, controalele deasupra.
struct GameSurface: UIViewRepresentable {
    let game: Game
    func makeCoordinator() -> Loop { Loop(game) }
    func makeUIView(context: Context) -> UIView {
        let root = UIView(), v = MTKView(frame: .zero, device: MTLCreateSystemDefaultDevice()), c = ControlsView()
        v.colorPixelFormat = .bgra8Unorm; v.preferredFramesPerSecond = 60; v.framebufferOnly = true; v.isUserInteractionEnabled = false
        root.isMultipleTouchEnabled = true
        for s in [v, c] as [UIView] { s.frame = root.bounds; s.autoresizingMask = [.flexibleWidth, .flexibleHeight]; root.addSubview(s) }
        context.coordinator.attach(v); game.controls = c
        return root
    }
    func updateUIView(_ v: UIView, context: Context) {}

    @MainActor final class Loop: NSObject, MTKViewDelegate {
        private let game: Game
        private var renderer: Renderer?, last = 0.0, frames = 0
        init(_ g: Game) { game = g }
        func attach(_ v: MTKView) {
            guard let d = v.device else { fail("Acest dispozitiv nu are Metal."); return }
            do { renderer = try Renderer(device: d, pixelFormat: v.colorPixelFormat) } catch { fail("\(error)") }
            v.delegate = self
        }
        private func fail(_ m: String) { NSLog("VATRA renderer: %@", m); DispatchQueue.main.async { self.game.rendererError = m } }
        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
        func draw(in view: MTKView) {
            let now = CACurrentMediaTime(), dt = last == 0 ? 1.0 / 60 : now - last
            last = now
            game.tick(max(0.001, dt)); game.auto?.frame()
            if game.auto?.quiet == true { view.preferredFramesPerSecond = 5 }
            if game.frozen { frames += 1; if frames == 20 { view.preferredFramesPerSecond = 1 } } // scenele pentru capturi stau pe loc
            guard let renderer, view.drawableSize.height > 0, game.lab == nil else { return } // sub ceasul de probă nu se desenează nimic
            let f = game.composer.frame(game.sim, aspect: Float(view.drawableSize.width / view.drawableSize.height))
            renderer.draw(f, composer: game.composer, in: view)
        }
    }
}

struct RootView: View {
    @EnvironmentObject var game: Game
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            GameSurface(game: game).ignoresSafeArea()
            if let w = game.lab { WatchLab(watch: w).id(ObjectIdentifier(w)) } else { content }
            if let e = game.rendererError { Text(e).font(.caption2.monospaced()).padding().background(.red).padding() }
        }
    }
    @ViewBuilder private var content: some View {
        switch game.screen {
        case .title: TitleView().padding(.horizontal, Style.side).transition(.opacity)
        case .loading: LoadingView().transition(.opacity)
        case .result: ResultView().transition(.opacity)
        case .playing: if game.panel == nil { HUDView() }
        }
        if let p = game.panel {
            ZStack {
                if [.inventory, .smith, .merchant].contains(p) { ZStack(alignment: .top) { LinearGradient(colors: [.clear, .black.opacity(0.35)], startPoint: .leading, endPoint: .trailing); LinearGradient(colors: [.black.opacity(0.82), .black.opacity(0.55), .clear], startPoint: .top, endPoint: .bottom).frame(height: 96) }.ignoresSafeArea().allowsHitTesting(false) }
                else { Color.black.opacity(p == .pause || p == .stela ? 0.5 : 0.66).ignoresSafeArea() }
                Group { switch p {
                case .inventory: InventoryView(smith: false)
                case .smith: InventoryView(smith: true)
                case .merchant: MerchantView()
                case .map: MapView()
                case .settings: SettingsView()
                case .pause: PauseView()
                case .codex: CodexView()
                case .stela: StelaView()
                case .tree: RebirthView(tab: .tree)
                case .rebirth: RebirthView(tab: .rebirth)
                } }.padding(.horizontal, Style.side)
            }.environment(\.padLayer, 1).transition(.opacity.combined(with: .scale(scale: 0.985)))
        }
    }
}
