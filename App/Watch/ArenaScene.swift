import SpriteKit
import VatraCore
import VatraVoxel

/// Imaginile arenei: fundalul randat o singură dată și sprite-urile, pregătite în fundal.
final class ArenaArt: @unchecked Sendable {
    static let pixels: Float = 50, points = 25.0 // pixeli și puncte per unitate de lume
    struct Key: Hashable { var id: String, dir: Int, pose: SpritePose, elite = false, phase = 0 }
    private struct Mark: Hashable { var shape: String, angle: Int, fill: Int, style: Int }
    let background: SKTexture, size: CGSize, center: Vec2
    private var cache: [Key: SKTexture] = [:]
    private var marks: [Mark: SKTexture] = [:]
    private let lock = NSLock(), loadout: Loadout

    init(_ m: MissionConfig, _ l: Loadout, warm: Bool = true) {
        loadout = l
        let s = GameSim(mode: .arena, mission: m, loadout: l, tuning: .watch())
        let (b, c) = Sprites.arena(s.dungeon, pixelsPerUnit: Self.pixels)
        background = Self.texture(b); center = c
        size = CGSize(width: Double(b.width) / Double(Self.pixels) * Self.points, height: Double(b.height) / Double(Self.pixels) * Self.points)
        guard warm else { return }
        // cadrele cele mai folosite; restul se randează la prima apariție
        var keys: [Key] = []
        for d in 0..<8 {
            for p in [SpritePose.idle] + (0..<SpritePose.walkFrames).map({ .walk($0) }) + (0..<3).flatMap({ c in (0..<SpritePose.attackFrames).map { .attack(combo: c, frame: $0) } }) + (0..<4).map({ .roll($0) }) + [.shoot] { keys.append(Key(id: "", dir: d, pose: p)) }
            for e in GameData.shared.zone(m.zone).enemies.keys { for p in [SpritePose.walk(0), .walk(1), .walk(2), .walk(3), .windup, .strike] { keys.append(Key(id: e, dir: d, pose: p)) } }
        }
        DispatchQueue.concurrentPerform(iterations: keys.count) { _ = texture(keys[$0]) }
    }
    private static func texture(_ b: Bitmap) -> SKTexture {
        guard let c = b.cgImage else { return SKTexture() }
        let t = SKTexture(cgImage: c); t.filteringMode = .nearest; return t
    }
    func texture(_ k: Key) -> SKTexture {
        lock.lock(); if let t = cache[k] { lock.unlock(); return t }; lock.unlock()
        let n = Int(k.id.isEmpty ? Self.pixels * Sprites.heroSpan : k.id == "ucenic" ? Self.pixels * Sprites.span : min(210, Self.pixels * Sprites.frame(k.id).span))
        let t = Self.texture(k.id.isEmpty ? Sprites.hero(loadout, dir: k.dir, pose: k.pose, size: n) : Sprites.enemy(k.id, dir: k.dir, pose: k.pose, size: n, elite: k.elite, phase: k.phase))
        lock.lock(); cache[k] = t; lock.unlock()
        return t
    }
    /// Umplerea unui semn de avertizare are atâtea trepte; fiecare se desenează o singură dată.
    static let steps = 8
    /// Semnul de pe telefon, la o treaptă de umplere. Unghiurile se rotunjesc la 3 grade, ca imaginile să se refolosească.
    func mark(_ s: TelegraphShape, _ angle: Double, _ fill: Double, _ style: Int) -> SKTexture {
        let deg: Int, name: String
        switch s {
        case .circle(let r): deg = 0; name = "o\(Int(r * 20))"
        case .cone(let r, let a): deg = Int((angle * 60 / .pi).rounded()); name = "c\(Int(r * 20))-\(Int(a * 50))"
        case .rect(let l, let w): deg = Int((angle * 60 / .pi).rounded()); name = "r\(Int(l * 20))-\(Int(w * 20))"
        }
        let step = min(Self.steps, max(0, Int((fill * Double(Self.steps)).rounded()))), key = Mark(shape: name, angle: deg, fill: step, style: style)
        if let t = marks[key] { return t }
        if marks.count > 160 { marks.removeAll() }
        let t = Self.texture(Sprites.telegraph(s, angle: Double(deg) * .pi / 60, fill: Float(step) / Float(Self.steps), style: style, pixelsPerUnit: Float(Self.points)))
        marks[key] = t; return t
    }
}
private func color(_ f: F3, _ a: CGFloat = 1) -> SKColor { SKColor(red: CGFloat(min(1, f.x)), green: CGFloat(min(1, f.y)), blue: CGFloat(min(1, f.z)), alpha: a) }

/// Arena de pe ceas, desenată cu SpriteKit la 30 fps.
final class ArenaScene: SKScene {
    let sim: GameSim, art: ArenaArt
    weak var game: WatchGame?
    var asleep = false { didSet { isPaused = asleep; last = 0; stick = .zero } }
    var frozen = false
    /// Cine joacă în locul degetelor, în probele automate.
    var driver: ((GameSim, Double) -> Input)?
    // comenzi venite din gesturi și din coroană
    var stick = Vec2.zero, target: Vec2?, fire: Int??
    private let world = SKNode(), eye = SKCameraNode(), marker = SKShapeNode()
    private var last = 0.0, walk = 0.0, hudT = 0.0, shake = 0.0, frames = 0
    private let hero = SKSpriteNode(), heroShadow = ArenaScene.shadow(0.42)
    private var bodies: [Int: (node: SKSpriteNode, shadow: SKNode, bar: SKSpriteNode, walk: Double)] = [:]
    private var dyn: [Int: SKNode] = [:], marks: [Int: SKSpriteNode] = [:], beams: [SKShapeNode] = [], flood: SKShapeNode?
    private var ghost: SKShapeNode?
    private var cubes = 0, labels = 0

    init(sim: GameSim, art: ArenaArt) {
        self.sim = sim; self.art = art
        super.init(size: CGSize(width: 200, height: 240))
        scaleMode = .resizeFill; anchorPoint = CGPoint(x: 0.5, y: 0.5)
        let f = Theme.fogColor(sim.mission.zone); backgroundColor = SKColor(red: f.0, green: f.1, blue: f.2, alpha: 1)
        addChild(world); addChild(eye); camera = eye
        let bg = SKSpriteNode(texture: art.background, size: art.size); bg.position = at(art.center); bg.zPosition = -10; world.addChild(bg)
        hero.size = CGSize(width: Double(Sprites.heroSpan) * ArenaArt.points, height: Double(Sprites.heroSpan) * ArenaArt.points)
        world.addChild(heroShadow); world.addChild(hero)
        marker.path = Self.ellipse(0.32); marker.strokeColor = SKColor(red: 1, green: 0.7, blue: 0.3, alpha: 0.9); marker.lineWidth = 1.5; marker.isHidden = true; marker.zPosition = 1; world.addChild(marker)
        eye.position = at(sim.hero.pos); draw(0)
    }
    required init?(coder: NSCoder) { fatalError() }

    // MARK: Proiecție
    private func at(_ p: Vec2, _ h: Double = 0) -> CGPoint { let q = Iso.project(p, h); return CGPoint(x: q.x * ArenaArt.points, y: q.y * ArenaArt.points) }
    func ground(_ p: CGPoint, in s: CGSize) -> Vec2 { Iso.unproject((p.x - s.width / 2 + eye.position.x) / ArenaArt.points, (s.height / 2 - p.y + eye.position.y) / ArenaArt.points) }
    static func direction(_ dx: Double, _ dy: Double) -> Vec2 { let v = Iso.unproject(dx, -dy); return v.length > 0.001 ? v.normalized : .zero }
    private static func path(_ pts: [Vec2]) -> CGPath { let p = CGMutablePath(); for (k, v) in pts.enumerated() { let q = Iso.project(v), c = CGPoint(x: q.x * ArenaArt.points, y: q.y * ArenaArt.points); k == 0 ? p.move(to: c) : p.addLine(to: c) }; p.closeSubpath(); return p }
    private static func ellipse(_ r: Double) -> CGPath { path((0..<20).map { Vec2.fromAngle(Double($0) / 20 * 2 * .pi) * r }) }
    private static func shadow(_ r: Double) -> SKNode { let s = SKShapeNode(path: ellipse(r)); s.fillColor = SKColor(white: 0, alpha: 0.38); s.strokeColor = .clear; s.zPosition = 2; return s }
    private static func shape(_ t: TelegraphShape, _ a: Double, _ k: Double) -> CGPath {
        switch t {
        case .circle(let r): return ellipse(r * k)
        case .cone(let r, let w): return path([.zero] + (0...10).map { Vec2.fromAngle(a - w / 2 + w * Double($0) / 10) * (r * k) })
        case .rect(let l, let w): let u = Vec2.fromAngle(a), s = u.perpendicular * (w / 2); return path([s, s + u * (l * k), u * (l * k) - s, .zero - s])
        }
    }
    private func depth(_ p: Vec2) -> CGFloat { 100 + CGFloat(Iso.depth(p)) }

    // MARK: Cadru
    override func update(_ now: TimeInterval) {
        if frozen { frames += 1; if frames < 4 { eye.position = hold(at(sim.hero.pos)); draw(0); MainActor.assumeIsolated { hud(1) } }; return }
        guard !asleep else { return }
        let dt = last == 0 ? 1.0 / 30 : min(0.07, now - last); last = now
        var i = Input()
        i.move = stick
        if stick.length < 0.05 { i.moveTarget = target; if let t = target, t.distance(sim.hero.pos) < 0.25 { target = nil } } else { target = nil }
        if let f = fire { if let r = f { i.relic = r } else { i.roll = true }; fire = nil }
        for k in 0..<2 { sim.step(dt / 2, i); if k == 0 { i.roll = false; i.relic = nil } }
        if let driver { for _ in 0..<2 * WatchAuto.speed where sim.outcome == .running { sim.step(dt / 2, driver(sim, dt / 2)) } }
        let ev = sim.drainEvents()
        ev.forEach(effect)
        draw(dt)
        MainActor.assumeIsolated { hud(dt); game?.after(sim, ev, dt) } // SpriteKit apelează update pe firul principal
    }
    @MainActor private func hud(_ dt: Double) {
        hudT -= dt; guard hudT <= 0, let g = game else { return }
        hudT = 0.1
        let h = sim.hero, a = g.actions[min(g.actionIndex, g.actions.count - 1)]
        var n = g.hud
        n.hp = max(0, (h.hp / sim.stats.maxHP * 50).rounded() / 50); n.shield = h.shield > 0; n.wave = sim.wave; n.action = g.actionIndex
        n.essence = (h.essence / sim.data.progression.hero.essenceMax * 20).rounded() / 20
        if let k = a { n.cooldown = h.relicCD[k] / max(0.1, h.relicMax[k]); n.ready = sim.canUseRelic(k) } else { n.cooldown = h.rollCD / max(0.1, sim.stats.rollCooldown); n.ready = h.rollCD <= 0 }
        n.cooldown = (max(0, min(1, n.cooldown)) * 20).rounded() / 20
        if n != g.hud { g.hud = n }
    }
    private func draw(_ dt: Double) {
        let h = sim.hero
        // eroul
        let moving = h.vel.length > 0.4
        if moving { walk += dt * h.vel.length * 0.5 }
        let pose: SpritePose = h.rolling ? .roll(min(3, Int(h.rollT / sim.data.progression.hero.rollTime * 4))) : h.swinging ? .attack(combo: h.combo % 3, frame: min(2, Int(h.swingT / max(0.05, h.swingDuration) * 3))) : h.drawT > 0 ? .shoot : moving ? .walk(Int(walk * 4) % 4) : .idle
        hero.texture = art.texture(.init(id: "", dir: Sprites.direction(h.rolling ? h.rollDir.angle : h.facing), pose: pose))
        hero.position = at(h.pos, 0.62); hero.zPosition = depth(h.pos); heroShadow.position = at(h.pos)
        hero.color = .red; hero.colorBlendFactor = h.hurtFlash > 0 ? 0.6 : 0
        hero.alpha = h.alive ? (h.invulnerable > 0 && !h.rolling && Int(sim.time * 12) % 2 == 0 ? 0.5 : 1) : max(0, 1 - h.deadT)
        // dușmanii
        var seen = Set<Int>()
        for e in sim.enemies where e.alive {
            seen.insert(e.id)
            if bodies[e.id] == nil {
                let n = SKSpriteNode(), s = Self.shadow(e.radius * 1.05), b = SKSpriteNode(color: SKColor(red: 0.95, green: 0.25, blue: 0.22, alpha: 1), size: CGSize(width: 22, height: 3))
                b.anchorPoint = CGPoint(x: 0, y: 0.5); b.zPosition = 300; b.isHidden = true
                if e.elite != nil { let r = SKShapeNode(path: Self.ellipse(e.radius * 1.5)); r.strokeColor = SKColor(red: 1, green: 0.75, blue: 0.2, alpha: 0.9); r.lineWidth = 2; s.addChild(r) }
                [s, n, b].forEach(world.addChild); bodies[e.id] = (n, s, b, 0)
            }
            var b = bodies[e.id]!
            let v = e.vel.length; if v > 0.2 { b.walk += dt * v * 0.55; bodies[e.id]!.walk = b.walk }
            let p: SpritePose = e.state == .windup ? .windup : e.state == .act ? .strike : v > 0.2 ? .walk(Int(b.walk * 4) % 4) : .walk(0)
            b.node.texture = art.texture(.init(id: e.def.id, dir: Sprites.direction(e.facing), pose: p, elite: e.elite != nil, phase: e.boss == nil ? 0 : e.phase))
            let fr = Sprites.frame(e.def.id), side = Double(fr.span) * ArenaArt.points * e.scale; b.node.size = CGSize(width: side, height: side)
            let lift = e.flying ? 0.55 + sin(sim.time * 3 + Double(e.id)) * 0.12 : 0
            b.node.position = at(e.pos, Double(fr.center) * e.scale + lift); b.node.zPosition = depth(e.pos); b.shadow.position = at(e.pos)
            b.node.isHidden = e.state == .burrowed; b.shadow.alpha = e.state == .burrowed ? 0.5 : 1; b.node.alpha = e.state == .spawning ? 0.5 : 1
            let tint: (SKColor, CGFloat) = e.flash > 0 ? (.white, 0.45) : e.freezeT > 0 || e.frostT > 0 ? (.cyan, 0.45) : e.burnT > 0 ? (.orange, 0.4) : e.poisonT > 0 ? (.green, 0.35) : (.white, 0)
            b.node.color = tint.0; b.node.colorBlendFactor = tint.1
            b.bar.isHidden = e.hp >= e.maxHP; b.bar.xScale = max(0.02, e.hp / e.maxHP); let q = at(e.pos, (fr.span > Sprites.span ? Double(fr.center) * 2.2 : 1.55) * e.scale + lift); b.bar.yScale = e.boss == nil ? 1 : 1.8; b.bar.xScale *= e.boss == nil ? 1 : 2.6; b.bar.position = CGPoint(x: q.x - (e.boss == nil ? 11 : 28.6), y: q.y)
        }
        for (id, b) in bodies where !seen.contains(id) { b.shadow.removeFromParent(); b.bar.removeFromParent(); b.node.removeFromParent(); bodies[id] = nil }
        // zonele de avertizare
        var t = Set<Int>()
        for x in sim.telegraphs where !x.peaceful {
            t.insert(x.id)
            let m: SKSpriteNode
            if let old = marks[x.id] { m = old } else { m = SKSpriteNode(); m.zPosition = 3; world.addChild(m); marks[x.id] = m }
            let tex = art.mark(x.shape, x.angle, x.t / max(0.05, x.duration), x.hitsEnemies ? 1 : x.harmless ? 2 : 0)
            if m.texture !== tex { m.texture = tex; m.size = tex.size() }
            m.position = at(x.pos)
        }
        for (id, m) in marks where !t.contains(id) { m.removeFromParent(); marks[id] = nil }
        // proiectile, bălți, pradă, spirite
        var d = Set<Int>()
        func node(_ id: Int, _ make: () -> SKNode) -> SKNode { d.insert(id); if let n = dyn[id] { return n }; let n = make(); dyn[id] = n; world.addChild(n); return n }
        for p in sim.projectiles { let n = node(p.id) { Self.cube(p.hostile ? SKColor(red: 1, green: 0.35, blue: 0.25, alpha: 1) : color(elementColor(p.element)), p.hostile ? 7 : 5) }; n.position = at(p.pos, 0.6); n.zPosition = depth(p.pos) }
        for z in sim.zones { let n = node(z.id) { let s = SKShapeNode(path: Self.ellipse(z.radius)); let c = color(elementColor(z.kind == .fire ? .fire : z.kind == .frost ? .frost : z.kind == .poison ? .poison : .light)); s.fillColor = c.withAlphaComponent(0.35); s.strokeColor = c.withAlphaComponent(0.7); s.zPosition = 2.5; return s }; n.position = at(z.pos); n.alpha = CGFloat(min(1, z.life * 2)) }
        for p in sim.pickups { let n = node(p.id) { self.pickup(p.kind) }; n.position = at(p.pos, 0.25 + abs(sin(p.age * 3)) * 0.12); n.zPosition = depth(p.pos) }
        for w in sim.wisps { let n = node(w.id) { Self.cube(w.totem ? SKColor(red: 1, green: 0.72, blue: 0.3, alpha: 1) : SKColor(red: 0.7, green: 0.95, blue: 1, alpha: 1), w.totem ? 12 : 6) }; n.position = at(w.pos, w.totem ? 0.4 : 0.9); n.zPosition = depth(w.pos) }
        // mecanicile zonei, cu aceleași culori ca pe telefon
        let kind = sim.mechanic.kind
        for v in sim.vents {
            let c = kind == .spori ? SKColor(red: 0.62, green: 0.85, blue: 0.25, alpha: 1) : kind == .guri ? SKColor(red: 1, green: 0.42, blue: 0.1, alpha: 1) : SKColor(red: 0.62, green: 0.56, blue: 1, alpha: 1)
            let n = node(v.id) { let s = SKShapeNode(path: Self.ellipse(kind == .spori ? 0.34 : 0.42)); s.fillColor = c.withAlphaComponent(kind == .spori ? 0.75 : 0.25); s.strokeColor = c; s.lineWidth = 1.5; s.zPosition = 2.4; return s }
            n.position = at(v.pos); n.setScale(kind == .spori ? 0.6 + 0.4 * CGFloat(1 - max(0, v.cd) / max(0.1, sim.mechanic.every)) : 1)
            if let o = v.partner { let l = node(-v.id) { let s = SKShapeNode(); s.strokeColor = c.withAlphaComponent(0.35); s.lineWidth = 1; s.zPosition = 2.3; let p = CGMutablePath(); p.move(to: self.at(v.pos)); p.addLine(to: self.at(o)); s.path = p; return s }; l.alpha = 1 }
        }
        for h in sim.hands {
            let n = node(h.id) { let s = SKShapeNode(); s.fillColor = SKColor(red: 1, green: 0.78, blue: 0.35, alpha: 1); s.strokeColor = SKColor(red: 0.35, green: 0.2, blue: 0.05, alpha: 1); s.lineWidth = 1; s.zPosition = 4; let r = SKShapeNode(path: Self.ellipse(h.length)); r.strokeColor = SKColor(red: 1, green: 0.8, blue: 0.35, alpha: 0.35); s.addChild(r); return s }
            (n as? SKShapeNode)?.path = Self.shape(.rect(length: h.length, width: 0.24), h.angle, 1); n.position = at(h.pos)
        }
        for p in sim.pulses where p.r > 0.05 {
            let n = node(p.id) { let s = SKShapeNode(); s.strokeColor = SKColor(red: 1, green: 0.3, blue: 0.38, alpha: 0.9); s.lineWidth = 5; s.zPosition = 3.5; return s }
            (n as? SKShapeNode)?.path = Self.ellipse(p.r); n.position = at(p.pos)
        }
        // ecoul din zona ascunsă: silueta rece care calcă pe urmele tale
        if kind == .ecou {
            if ghost == nil { let g = SKShapeNode(path: Self.ellipse(0.32)); g.strokeColor = SKColor(red: 0.7, green: 1, blue: 0.92, alpha: 0.9); g.fillColor = SKColor(red: 0.3, green: 0.85, blue: 0.8, alpha: 0.35); g.lineWidth = 1.5; g.zPosition = 3; let b = Self.cube(SKColor(red: 0.75, green: 1, blue: 0.94, alpha: 0.85), 11); b.position = CGPoint(x: 0, y: 14); g.addChild(b); world.addChild(g); ghost = g }
            ghost?.isHidden = sim.echo == nil; if let e = sim.echo { ghost?.position = at(e.pos); ghost?.alpha = e.live ? (e.rest > 0 ? 0.45 : 1) : 0.2 }
        }
        for p in sim.traps { let n = node(p.id) { let s = SKShapeNode(path: Self.ellipse(p.radius)); s.strokeColor = SKColor(red: 1, green: 0.35, blue: 0.2, alpha: 0.9); s.fillColor = SKColor(red: 0.5, green: 0.4, blue: 0.25, alpha: 0.5); s.lineWidth = 1.5; s.zPosition = 2.6; return s }; n.position = at(p.pos); n.alpha = p.t > sim.data.rules.modes.trapArm ? 1 : 0.45 }
        if kind == .maree {
            if flood == nil { let s = SKShapeNode(), p = CGMutablePath(); for y in 0..<sim.dungeon.height { for x in 0..<sim.dungeon.width where sim.dungeon.cover(x, y) == 3 { let v = Vec2(Double(x), Double(y)); p.addPath(Self.path([v, v + Vec2(1, 0), v + Vec2(1, 1), v + Vec2(0, 1)])) } }; s.path = p; s.fillColor = SKColor(red: 0.2, green: 0.6, blue: 0.85, alpha: 0.5); s.strokeColor = .clear; s.zPosition = 2.2; world.addChild(s); flood = s }
            flood?.alpha = CGFloat(sim.tide)
        }
        for (id, n) in dyn where !d.contains(id) { n.removeFromParent(); dyn[id] = nil }
        for (k, b) in sim.beams.enumerated() {
            if k >= beams.count { let s = SKShapeNode(); s.fillColor = SKColor(red: 1, green: 0.45, blue: 0.2, alpha: 0.7); s.strokeColor = .clear; s.zPosition = 4; world.addChild(s); beams.append(s) }
            beams[k].isHidden = false; beams[k].path = Self.shape(.rect(length: b.length, width: b.width), b.angle, 1); beams[k].position = at(b.pos)
        }
        for k in beams.indices where k >= sim.beams.count { beams[k].isHidden = true }
        marker.isHidden = target == nil; if let g = target { marker.position = at(g) }
        // camera urmărește eroul
        shake = max(0, shake - dt * 5)
        let g = at(h.pos, 0.3), k = CGFloat(min(1, dt * 7)), j = CGFloat(shake) * 3
        eye.position = hold(CGPoint(x: eye.position.x + (g.x - eye.position.x) * k + CGFloat.random(in: -1...1) * j, y: eye.position.y + (g.y - eye.position.y) * k + CGFloat.random(in: -1...1) * j))
    }

    /// Camera nu iese din fundal: scena umple tot ecranul, până în colțuri.
    private func hold(_ p: CGPoint) -> CGPoint {
        let c = at(art.center), x = max(0, (art.size.width - size.width) / 2 - 2), y = max(0, (art.size.height - size.height) / 2 - 2)
        return CGPoint(x: min(c.x + x, max(c.x - x, p.x)), y: min(c.y + y, max(c.y - y, p.y)))
    }

    // MARK: Efecte
    private static func cube(_ c: SKColor, _ s: CGFloat) -> SKSpriteNode { let n = SKSpriteNode(color: c, size: CGSize(width: s, height: s)); n.zRotation = .pi / 4; return n }
    private func pickup(_ k: PickupKind) -> SKNode {
        switch k {
        case .coin: return Self.cube(SKColor(red: 1, green: 0.8, blue: 0.25, alpha: 1), 6)
        case .arrows: return Self.cube(SKColor(red: 0.75, green: 0.9, blue: 0.6, alpha: 1), 6)
        case .heart: return Self.cube(SKColor(red: 1, green: 0.3, blue: 0.4, alpha: 1), 8)
        case .essence: return Self.cube(SKColor(red: 0.35, green: 0.85, blue: 1, alpha: 1), 5)
        case .item(let i): return beam(IconCache.item(i), color(rarityColor(i.rarity)))
        case .relic(let id): return beam(IconCache.relic(id), SKColor(red: 0.75, green: 0.45, blue: 1, alpha: 1))
        }
    }
    private func beam(_ i: UIImage, _ c: SKColor) -> SKNode {
        let n = SKNode(), r = SKSpriteNode(color: c.withAlphaComponent(0.4), size: CGSize(width: 9, height: 62)), s = SKSpriteNode(texture: SKTexture(image: i), size: CGSize(width: 26, height: 26))
        r.anchorPoint = CGPoint(x: 0.5, y: 0); r.blendMode = .add; n.addChild(r); n.addChild(s); return n
    }
    private func burst(_ p: Vec2, _ c: SKColor, _ n: Int, _ speed: CGFloat = 26, height: Double = 0.6) {
        for _ in 0..<min(n, 36 - cubes) {
            cubes += 1
            let q = Self.cube(c, .random(in: 2.5...5)); q.position = at(p, height); q.zPosition = depth(p) + 1; world.addChild(q)
            let a = CGFloat.random(in: 0...(2 * .pi)), v = CGFloat.random(in: 0.4...1) * speed, fall = SKAction.moveBy(x: cos(a) * v, y: sin(a) * v * 0.6 - 8, duration: 0.42); fall.timingMode = .easeOut
            q.run(.sequence([.group([fall, .scale(to: 0.2, duration: 0.42)]), .removeFromParent()])) { [weak self] in self?.cubes -= 1 }
        }
    }
    private func ring(_ p: Vec2, _ r: Double, _ c: SKColor) {
        let s = SKShapeNode(path: Self.ellipse(r)); s.position = at(p); s.strokeColor = c; s.fillColor = c.withAlphaComponent(0.25); s.lineWidth = 2.5; s.zPosition = 5; s.setScale(0.2); world.addChild(s)
        s.run(.sequence([.group([.scale(to: 1, duration: 0.24), .fadeOut(withDuration: 0.32)]), .removeFromParent()]))
    }
    private func number(_ p: Vec2, _ v: Double, _ c: SKColor, _ size: CGFloat) {
        guard labels < 7, v >= 0.5 else { return }
        labels += 1
        let l = SKLabelNode(text: "\(Int(v.rounded()))"); l.fontName = "Menlo-Bold"; l.fontSize = size; l.fontColor = c; l.position = at(p, 1.4); l.position.x += .random(in: -7...7); l.zPosition = 400; world.addChild(l)
        l.run(.sequence([.group([.moveBy(x: 0, y: 17, duration: 0.5), .sequence([.wait(forDuration: 0.28), .fadeOut(withDuration: 0.22)])]), .removeFromParent()])) { [weak self] in self?.labels -= 1 }
    }
    private func line(_ pts: [Vec2], _ c: SKColor) {
        guard pts.count > 1 else { return }
        let p = CGMutablePath(); p.move(to: at(pts[0], 0.7))
        for (a, b) in zip(pts, pts.dropFirst()) { let m = at((a + b) * 0.5, 0.7); p.addLine(to: CGPoint(x: m.x + .random(in: -7...7), y: m.y + .random(in: -7...7))); p.addLine(to: at(b, 0.7)) }
        let s = SKShapeNode(path: p); s.strokeColor = c; s.lineWidth = 2.5; s.zPosition = 350; world.addChild(s); s.run(.sequence([.fadeOut(withDuration: 0.25), .removeFromParent()]))
    }
    private func effect(_ e: SimEvent) {
        switch e {
        case .swing(_, _, let a, let r, let arc, let dur):
            let n = 12, out = (0...n).map { Vec2.fromAngle(a - arc / 2 + arc * Double($0) / Double(n)) }
            let s = SKShapeNode(path: Self.path(out.map { $0 * r } + out.reversed().map { $0 * (r * 0.62) })); let rare = sim.loadout.melee.rarity, c = rare == .mitic ? SKColor(red: 1, green: 0.4, blue: 0.8, alpha: 0.7) : rare == .unic ? SKColor(red: 1, green: 0.55, blue: 0.2, alpha: 0.65) : rare == .rar ? SKColor(red: 0.4, green: 0.72, blue: 1, alpha: 0.65) : SKColor(red: 1, green: 0.86, blue: 0.6, alpha: 0.6)
            s.fillColor = c; s.strokeColor = .clear; s.blendMode = .add; s.position = at(sim.hero.pos, 0.6); s.zPosition = 250; world.addChild(s)
            let rim = SKShapeNode(path: Self.path(out.map { $0 * r } + out.reversed().map { $0 * (r * 0.9) })); rim.fillColor = SKColor(red: 1, green: 0.97, blue: 0.88, alpha: 0.9); rim.strokeColor = .clear; rim.blendMode = .add; s.addChild(rim)
            s.run(.sequence([.wait(forDuration: dur * 0.25), .fadeOut(withDuration: 0.16), .removeFromParent()]))
        case .hit(_, let p, let v, let crit, let el, let heavy): number(p, v, crit ? .yellow : el == .physical ? .white : color(elementColor(el)), crit ? 15 : 11); burst(p, color(elementColor(el)), heavy ? 6 : 3); if crit { shake = max(shake, 0.4) }
        case .heroHit(let p, let v): number(p, v, SKColor(red: 1, green: 0.35, blue: 0.3, alpha: 1), 14); burst(p, .red, 6); shake = 1
        case .heal(let p, let v, let h): if h { number(p, v, .green, 12) }
        case .enemyDied(let p, _, _, let elite, _, _): burst(p, SKColor(red: 0.75, green: 0.65, blue: 0.6, alpha: 1), elite ? 16 : 9, 34)
        case .explosion(let p, let r, let el), .shockwave(let p, let r, let el): ring(p, r, color(elementColor(el))); burst(p, color(elementColor(el)), 8, 40); shake = max(shake, 0.6)
        case .relic(_, let p, let r): ring(p, max(1, r), SKColor(red: 0.85, green: 0.6, blue: 1, alpha: 1))
        case .lightning(let pts): line(pts, SKColor(red: 0.75, green: 0.85, blue: 1, alpha: 1))
        case .beam(let a, let b, let el): line([a, b], color(elementColor(el)))
        case .roll(let p): burst(p, SKColor(white: 0.75, alpha: 1), 4, 18, height: 0.1)
        case .potion: burst(sim.hero.pos, .green, 8)
        case .summon(let p), .blink(let p): ring(p, 0.8, .purple)
        case .bossPhase(_, let p): ring(p, 3, .orange); burst(p, .orange, 14, 50); shake = 1
        case .trap(let p), .hatch(let p): burst(p, .orange, 6)
        case .shielded(let p): ring(p, 0.7, SKColor(red: 0.4, green: 0.95, blue: 0.85, alpha: 1))
        case .crateBroken(let p): burst(p, .brown, 8)
        default: break
        }
    }
}
