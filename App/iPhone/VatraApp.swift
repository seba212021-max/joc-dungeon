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
        v.colorPixelFormat = .bgra8Unorm; v.framebufferOnly = true; v.isUserInteractionEnabled = false
        root.isMultipleTouchEnabled = true
        for s in [v, c] as [UIView] { s.frame = root.bounds; s.autoresizingMask = [.flexibleWidth, .flexibleHeight]; root.addSubview(s) }
        context.coordinator.attach(v); game.controls = c
        return root
    }
    func updateUIView(_ v: UIView, context: Context) {}

    @MainActor final class Loop: NSObject, MTKViewDelegate {
        private let game: Game
        private var renderer: Renderer?, last = 0.0, frames = 0
        private weak var view: MTKView?
        private var link: CADisplayLink?, rate = 0
        private var shown = 0, since = 0.0, worst = 0.0
        init(_ g: Game) { game = g }
        /// Ecranul cheamă fiecare cadru direct, cu ritmul cerut: pe ProMotion, 120 se obține doar cerut așa.
        private func pace(_ n: Int) {
            guard n != rate, let link else { return }
            rate = n; let f = Float(n); link.preferredFrameRateRange = n > 60 ? CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120) : CAFrameRateRange(minimum: min(f, 30), maximum: f, preferred: f)
        }
        @objc private func beat(_ l: CADisplayLink) {
            pace(game.auto?.quiet == true ? 5 : game.frozen && frames > 20 ? 1 : game.settings.fps); view?.draw()
        }
        func attach(_ v: MTKView) {
            guard let d = v.device else { fail("Acest dispozitiv nu are Metal."); return }
            do { renderer = try Renderer(device: d, pixelFormat: v.colorPixelFormat) } catch { fail("\(error)") }
            v.delegate = self; v.isPaused = true; v.enableSetNeedsDisplay = false; view = v
            let l = CADisplayLink(target: self, selector: #selector(beat)); l.add(to: .main, forMode: .common); link = l; pace(60)
        }
        private func fail(_ m: String) { NSLog("VATRA renderer: %@", m); DispatchQueue.main.async { self.game.rendererError = m } }
        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
        func draw(in view: MTKView) {
            let now = CACurrentMediaTime(), dt = last == 0 ? 1.0 / 60 : now - last
            last = now
            game.tick(max(0.001, dt)); game.auto?.frame()
            if game.frozen { frames += 1 } // scenele pentru capturi stau pe loc
            guard let renderer, view.drawableSize.height > 0, game.lab == nil else { return } // sub ceasul de probă nu se desenează nimic
            let f = game.composer.frame(game.sim, aspect: Float(view.drawableSize.width / view.drawableSize.height))
            renderer.fps = game.settings.fps; renderer.steady = game.frozen || game.auto != nil
            renderer.draw(f, composer: game.composer, in: view); measure(dt, now, renderer)
        }
        /// Cadrele arătate pe secundă, pentru cine vrea să le vadă.
        private func measure(_ dt: Double, _ now: Double, _ r: Renderer) {
            guard game.settings.showFPS else { if game.meter != nil { game.meter = nil }; return }
            shown += 1; worst = max(worst, dt); if since == 0 { since = now; shown = 0; worst = 0 }
            guard now - since >= 0.5 else { return }
            game.meter = "\(Int((Double(shown) / (now - since)).rounded())) FPS · \(r.pixels.0)×\(r.pixels.1) · placa \(String(format: "%.1f", r.gpuTime)) ms · cel mai lent \(Int((worst * 1000).rounded())) ms"
            shown = 0; since = now; worst = 0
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
            if let m = game.meter { Text(m).font(.system(size: 11, weight: .semibold).monospacedDigit()).foregroundStyle(.white).padding(.horizontal, 7).padding(.vertical, 3).background(.black.opacity(0.6)).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom).allowsHitTesting(false).accessibilityHidden(true) }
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
