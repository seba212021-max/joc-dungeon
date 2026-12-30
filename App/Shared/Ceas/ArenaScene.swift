import SpriteKit
import VatraCore
import VatraVoxel

/// Noduri refolosite: în luptă nu se creează și nu se șterge nimic.
private final class Pool {
    private var nodes: [SKSpriteNode] = [], used = 0
    private let parent: SKNode, make: () -> SKSpriteNode
    init(_ p: SKNode, _ n: Int, _ make: @escaping () -> SKSpriteNode) { parent = p; self.make = make; for _ in 0..<n { grow() } }
    private func grow() { let n = make(); n.isHidden = true; parent.addChild(n); nodes.append(n) }
    func next() -> SKSpriteNode { if used == nodes.count { grow() }; let n = nodes[used]; used += 1; if n.isHidden { n.isHidden = false }; return n }
    func each(_ f: (SKSpriteNode) -> Void) { nodes.forEach(f) }
    func finish() { var k = used; while k < nodes.count, !nodes[k].isHidden { nodes[k].isHidden = true; k += 1 }; used = 0 }
}

/// Arena de pe ceas. Regizorul (`WatchDirector`) hotărăște ce se vede; scena doar pune fiecare lucru pe un nod SpriteKit.
final class ArenaScene: SKScene {
    let sim: GameSim, art: ArenaArt, director: WatchDirector
    weak var game: WatchGame?
    var asleep = false { didSet { isPaused = asleep; last = 0; if asleep { controls.stop(); finger = nil } } }
    var frozen = false
    /// Cine joacă în locul degetelor, în probele automate.
    var driver: ((GameSim, Double) -> Input)?
    /// Comenzile degetului, cu cele date prea devreme ținute în așteptare.
    var controls = WatchControls()
    /// Unde e degetul pe ecran; camera îl ocolește.
    var finger: CGPoint?
    /// Ritmul și calitatea; scad singure dacă ceasul nu ține pasul.
    var pace = WatchPace() { didSet { if pace.step != oldValue.step { applyTier() } } }
    private let eye = SKCameraNode(), ground: SKSpriteNode, shaders: ArenaShaders
    private var pieces: [SKSpriteNode] = [], flood: SKSpriteNode?, bodies: Pool!, shades: Pool!, fx: [Int: Pool] = [:], bulk: [SKSpriteNode] = []
    private var last = 0.0, hudT = 0.0, frames = 0

    init(sim: GameSim, art: ArenaArt) {
        self.sim = sim; self.art = art; director = WatchDirector(sim: sim, info: art.info); shaders = ArenaShaders(art, director.mood, wet: WatchLight.wet(sim.mission.zone))
        let k = ArenaArt.points; ground = SKSpriteNode(texture: art.scene, size: CGSize(width: CGFloat(art.info.width) / 2, height: CGFloat(art.info.height) / 2))
        super.init(size: CGSize(width: 208, height: 248))
        scaleMode = .resizeFill; anchorPoint = CGPoint(x: 0.5, y: 0.5)
        let f = Theme.fogColor(sim.mission.zone); backgroundColor = SKColor(red: f.0, green: f.1, blue: f.2, alpha: 1)
        addChild(eye); camera = eye
        let mid = Iso.project(Vec2(art.info.x, art.info.y)); ground.position = CGPoint(x: mid.x * k, y: mid.y * k); ground.zPosition = -10; ground.blendMode = .replace; ground.setValue(SKAttributeValue(vectorFloat4: F4(1, 1, 0, 0)), forAttribute: "a_map"); addChild(ground)
        let W = Float(art.info.width), H = Float(art.info.height)
        for (p, t) in zip(art.info.pieces, art.pieces) {
            let n = SKSpriteNode(texture: t, size: CGSize(width: CGFloat(p.w) / 2, height: CGFloat(p.h) / 2)); n.isHidden = true
            // din coordonatele decupajului în cele ale fundalului, cu y în sus
            n.setValue(SKAttributeValue(vectorFloat4: F4(Float(p.w) / W, Float(p.h) / H, Float(p.bx) / W, 1 - Float(p.by + p.h) / H)), forAttribute: "a_map"); addChild(n); pieces.append(n)
        }
        if let t = art.tide { let n = SKSpriteNode(texture: t, size: ground.size); n.position = ground.position; n.shader = shaders.flood; n.isHidden = true; addChild(n); flood = n }
        bodies = Pool(self, 80) { [weak self] in let n = SKSpriteNode(); n.shader = self?.skin; return n }; shades = Pool(self, 12) { SKSpriteNode() }
        for w in WFX.allCases { for g in [true, false] { let s = shaders.fx(w, g); fx[w.rawValue * 2 + (g ? 1 : 0)] = Pool(self, 2) { let n = SKSpriteNode(texture: ArenaShaders.noise); n.shader = s; n.blendMode = g ? .add : .alpha; return n } } }
        for _ in 0..<WatchDirector.most + 40 { let n = SKSpriteNode(color: .black, size: CGSize(width: 1, height: 1)); n.zPosition = -20; n.isHidden = true; addChild(n); bulk.append(n) }
        applyTier(); director.view = span; director.settle(span); draw()
    }
    required init?(coder: NSCoder) { fatalError() }

    /// Direcția degetului pe ecran, dusă în planul lumii.
    static func direction(_ dx: Double, _ dy: Double) -> Vec2 { let v = Iso.unproject(dx, -dy); return v.length > 0.001 ? v.normalized : .zero }
    /// Ecranul, în unități de lume.
    private var span: SIMD2<Double> { SIMD2(Double(size.width / ArenaArt.points), Double(size.height / ArenaArt.points)) }
    /// Shaderul personajelor la treapta de acum.
    private var skin: SKShader { pace.step.tier < 0 ? shaders.richBody : shaders.body }
    private func applyTier() { let t = pace.step.tier, s = skin; director.tier = t; bodies?.each { $0.shader = s }; ground.shader = shaders.ground(t); pieces.forEach { $0.shader = shaders.ground(t) }; warm = 4 }

    // MARK: Cadru
    // LABORATOR: un rând pe secundă în /tmp/vatra-cadre.txt
    private var jN = 0, jT = 0.0, jCPU = 0.0, jGap = 0.0, jSim = 0.0, jLast = 0.0
    private func jurnal(_ a: Double) {
        let b = ProcessInfo.processInfo.systemUptime; jCPU += b - a; jN += 1; if jLast > 0 { jGap = max(jGap, a - jLast) }; jLast = a
        guard b - jT >= 1 else { return }
        let l = sim.lesson
        let r = String(format: "%.1f cadre %d in %.1f s, sim +%.2f, cpu/cadru %.1f ms, gol %.0f ms, lectia %d rest %.2f used %d, lucruri %d, treapta %d fps %d, inamici %d\n", Date().timeIntervalSince1970, jN, b - jT, sim.time - jSim, jCPU / Double(jN) * 1000, jGap * 1000, l?.step.rawValue ?? -1, l?.rest ?? -1, l?.used == true ? 1 : 0, director.items.count, pace.step.tier, pace.step.fps, sim.enemies.count)
        if let f = fopen("/tmp/vatra-cadre.txt", "a") { fputs(r, f); fclose(f) }
        jN = 0; jT = b; jCPU = 0; jGap = 0; jSim = sim.time
    }
    override func update(_ now: TimeInterval) {
        let j0 = ProcessInfo.processInfo.systemUptime; defer { jurnal(j0) }
        if frozen { frames += 1; if frames < 5 { director.settle(span); draw(); MainActor.assumeIsolated { hud(1) } }; return }
        guard !asleep else { return }
        let gap = last == 0 ? 0 : now - last, dt = gap == 0 ? 1.0 / Double(pace.step.fps) : min(0.07, gap); last = now
        if pace.frame(gap) { MainActor.assumeIsolated { game?.paced(pace) } }
        if let driver {
            for _ in 0..<2 * WatchGame.testSpeed where sim.outcome == .running { sim.step(dt / 2, driver(sim, dt / 2)) }
        } else {
            controls.slot = MainActor.assumeIsolated { game?.slot }
            let n = max(1, Int((dt * 60).rounded())); for _ in 0..<n { sim.step(dt / Double(n), controls.input(sim, dt / Double(n))) }
        }
        let ev = sim.drainEvents(); director.view = span
        director.finger = finger.map { SIMD2(Double($0.x - size.width / 2), Double(size.height / 2 - $0.y)) / Double(ArenaArt.points) }
        director.step(dt, ev); draw()
        MainActor.assumeIsolated { hud(dt); game?.after(sim, ev, dt) } // SpriteKit apelează update pe firul principal
    }
    @MainActor private func hud(_ dt: Double) {
        hudT -= dt; guard hudT <= 0, let g = game else { return }
        hudT = 0.1
        let h = sim.hero
        var n = g.hud
        n.hp = max(0, (h.hp / sim.stats.maxHP * 50).rounded() / 50); n.shield = h.shield > 0; n.wave = sim.wave
        n.boss = sim.brief.boss == nil ? nil : sim.enemies.first { $0.boss != nil && $0.alive }.map { (max(0, $0.hp / $0.maxHP) * 40).rounded(.up) / 40 } ?? (sim.time > 1 ? 0 : 1)
        if let k = g.slot { n.cooldown = h.relicCD[k] / max(0.1, h.relicMax[k]); n.ready = sim.canUseRelic(k) && sim.allowsRelic }
        n.cooldown = (max(0, min(1, n.cooldown)) * 20).rounded() / 20
        n.fps = g.options.showFPS && pace.now > 0 ? "\(pace.now) FPS" : nil
        if n != g.hud { g.hud = n }
        guard let l = sim.lesson, g.lesson != nil else { return }
        let d = sim.data.lesson, won = l.after && l.rest > 0.25
        var x = LessonHUD(step: won ? LessonStep(rawValue: l.step.rawValue - 1)! : l.step, hand: l.t < d.showFor && l.step != .fight && l.step != .done && !l.used, slow: l.helping(d), resting: l.rest > 0, won: won)
        x.lifted = l.step == .strike && !l.used && !l.after && finger == nil
        if !won { x.count = l.count; x.of = l.step == .move ? d.goals.count : l.step == .roll ? d.rolls : 0 }
        if let t = l.goal { let a = Iso.project(h.pos), b = Iso.project(t); x.way = (Int((atan2(b.y - a.y, b.x - a.x) / (.pi / 4)).rounded()) + 8) % 8 }
        if x != g.lesson { g.lesson = x }
    }

    /// Pune lista regizorului pe noduri.
    private func draw() {
        let d = director, k = ArenaArt.points
        shaders.clock.floatValue = d.time; ArenaSheets.shared.tick()
        ArenaShaders.put(shaders.spots, d.lamps.map { F4(Float($0.p.x), Float($0.p.y), $0.h, max(0.01, $0.r)) }, rest: F4(0, 0, 1, 0.01))
        ArenaShaders.put(shaders.colors, d.lamps.map { F4($0.c.x, $0.c.y, $0.c.z, 0) }, rest: .zero)
        if d.tier < 0 { ArenaShaders.put(shaders.solids, d.solids, rest: F4(-99, -99, 0.1, 0)) }
        // camera stă pe pixeli întregi față de fundal, ca imaginea să rămână clară
        let g: CGPoint = ground.position, dx: CGFloat = CGFloat(d.camera.x) * k - g.x, dy: CGFloat = CGFloat(d.camera.y) * k - g.y
        eye.position = CGPoint(x: g.x + (dx * 2).rounded() / 2, y: g.y + (dy * 2).rounded() / 2)
        var shown = Set<Int>(), wet = false
        for i in d.items {
            let z = CGFloat(i.z)
            switch i.kind {
            case .piece: shown.insert(i.key); let n = pieces[i.key]; n.position = CGPoint(x: CGFloat(i.x) * k, y: CGFloat(i.y) * k); n.zPosition = z
            case .shadow, .body:
                let name = i.sheet == WatchDirector.hero ? art.hero : i.sheet
                let dark = i.kind == .shadow, m: Float = dark ? 1 : 0.5; guard let c = ArenaSheets.shared.frame(name, i.key, shadow: dark) else { continue }
                let f = c.frame, n = dark ? shades.next() : bodies.next(); n.texture = c.texture
                let mx: Float = m * i.sx, my: Float = m * i.sy, ox: CGFloat = CGFloat(f.ox * mx), oy: CGFloat = CGFloat(f.oy * my)
                n.size = CGSize(width: CGFloat(Float(f.w) * mx), height: CGFloat(Float(f.h) * abs(my))); if !dark { n.yScale = my < 0 ? -1 : 1 }; n.position = CGPoint(x: CGFloat(i.x) * k + ox, y: CGFloat(i.y) * k + oy); n.zPosition = z
                if dark { n.alpha = CGFloat(i.alpha); continue }
                n.zRotation = CGFloat(i.turn); n.setValue(SKAttributeValue(vectorFloat4: i.light), forAttribute: "a_light"); n.setValue(SKAttributeValue(vectorFloat4: i.tint), forAttribute: "a_tint"); n.setValue(SKAttributeValue(vectorFloat4: F4(i.dissolve, i.alpha, Float(f.w), Float(f.h))), forAttribute: "a_melt")
                if director.tier < 0 { n.setValue(SKAttributeValue(vectorFloat4: i.rim), forAttribute: "a_rim"); n.setValue(SKAttributeValue(vectorFloat3: i.glow), forAttribute: "a_glow") }
            case .blend, .glow:
                let n = fx[i.fx.rawValue * 2 + (i.kind == .glow ? 1 : 0)]!.next(); let w: CGFloat = CGFloat(i.s.x) * 2, h: CGFloat = CGFloat(i.s.y) * 2, x: CGFloat = CGFloat(i.x + i.s.z), y: CGFloat = CGFloat(i.y + i.s.w); n.size = CGSize(width: w * k, height: h * k); n.position = CGPoint(x: x * k, y: y * k); n.zPosition = z; n.zRotation = CGFloat(i.turn)
                n.setValue(SKAttributeValue(vectorFloat4: i.c), forAttribute: "a_c"); n.setValue(SKAttributeValue(vectorFloat4: i.k), forAttribute: "a_k"); n.setValue(SKAttributeValue(vectorFloat4: i.s), forAttribute: "a_s")
            case .flood: wet = true; flood?.zPosition = z; flood?.setValue(SKAttributeValue(vectorFloat4: i.c), forAttribute: "a_tint"); flood?.setValue(SKAttributeValue(vectorFloat2: SIMD2(0, i.alpha)), forAttribute: "a_fade")
            }
        }
        for (i, n) in pieces.enumerated() { n.isHidden = !shown.contains(i) }; flood?.isHidden = !wet
        if warm > 0 {
            // Primele cadre trec prin fiecare shader, cu opacitate zero, ca nimic să nu se compileze în luptă. Punctele ascunse sub podea
            // îi cer lui SpriteKit de la început toată memoria pentru valori: dacă ar mări-o în luptă, aplicația s-ar putea închide.
            warm -= 1; for n in bulk { n.isHidden = warm == 0; n.position = eye.position }
            if !wet, let f = flood { f.isHidden = warm == 0; f.zPosition = 1; f.setValue(SKAttributeValue(vectorFloat4: .zero), forAttribute: "a_tint"); f.setValue(SKAttributeValue(vectorFloat2: .zero), forAttribute: "a_fade") }
            for p in fx.values { let n = p.next(); n.size = CGSize(width: 4, height: 4); n.position = eye.position; n.zPosition = 1; n.setValue(SKAttributeValue(vectorFloat4: .zero), forAttribute: "a_c"); n.setValue(SKAttributeValue(vectorFloat4: F4(0, 1, 0, 1)), forAttribute: "a_k"); n.setValue(SKAttributeValue(vectorFloat4: F4(0.1, 0.1, 0, 0)), forAttribute: "a_s") }
        }
        bodies.finish(); shades.finish(); fx.values.forEach { $0.finish() }
    }
    private var warm = 4
}
