import Foundation
import VatraCore

/// Un cadru de ceas desenat în Linux din lista regizorului, cu formulele shaderelor: pentru reglaj și pentru verificarea la mărimea reală.
public final class WatchPreview {
    public let sim: GameSim, director: WatchDirector, stage: Stage
    private var sheets: [String: Sheet] = [:], tide: Bitmap?, walls: Bitmap?
    public init(_ s: GameSim, stage: Stage? = nil) { sim = s; let st = stage ?? Stage.bake(s); self.stage = st; director = WatchDirector(sim: s, info: st.info) }

    /// Joacă până când se vede o luptă adevărată: un atac în curs, un semn de pericol și dușmani aproape.
    public func play(seed: UInt64 = 2, least: Int = 200, limit: Int = 9000) {
        var bot = ThumbBot(seed: seed, skill: 0.6); director.settle(SIMD2(6.5, 7.75))
        for k in 0..<limit {
            sim.step(1.0 / 60, bot.input(sim, 1.0 / 60)); director.step(1.0 / 60, sim.drainEvents()); if sim.outcome != .running { break }
            let near = sim.enemies.filter { $0.alive && $0.pos.distance(sim.hero.pos) < 3.6 }.count
            if k > least, near >= 2 || sim.enemies.contains(where: { $0.boss != nil }), sim.hero.swinging, sim.hero.swingT > sim.hero.swingDuration * 0.4, sim.telegraphs.contains(where: { !$0.peaceful && $0.t > $0.duration * 0.4 }) { break }
        }
    }
    public func advance(_ t: Double, _ input: (GameSim) -> Input) { for _ in 0..<Int(t * 60) { sim.step(1.0 / 60, input(sim)); director.step(1.0 / 60, sim.drainEvents()) } }

    private func sheet(_ n: String) -> Sheet {
        if let s = sheets[n] { return s }
        let s: Sheet
        if n == WatchDirector.hero { s = Sheet.hero(sim.loadout) } else if n == WatchObjects.file { s = WatchObjects.sheet() } else { let p = n.split(separator: "-"); s = Sheet.enemy(String(p[0]), phase: p.count > 1 ? Int(p[1])! : 0) }
        sheets[n] = s; return s
    }
    public func frame(width W: Int = 416, height H: Int = 496) -> Bitmap {
        let d = director, k = Stage.scale, t = d.time, cam = SIMD2(Float((d.camera.x * Double(k)).rounded()) / k, Float((d.camera.y * Double(k)).rounded()) / k), i = stage.info, mid = Iso.project(Vec2(i.x, i.y))
        var o = Bitmap(W, H)
        // punctul din fundal de sub colțul din stânga sus al ecranului
        let ox = Int(((cam.x - Float(mid.x)) * k).rounded()) + i.width / 2 - W / 2, oy = i.height / 2 - Int(((cam.y - Float(mid.y)) * k).rounded()) - H / 2
        if d.tier < 0, walls == nil { walls = WatchLight.walls(i) }
        let rich = d.tier < 0 ? WatchLight.Rich(walls: walls!, room: WatchLight.room(i), wet: WatchLight.wet(sim.mission.zone), bodies: d.solids) : nil
        func ground(_ X: Int, _ Y: Int) -> F3 { WatchLight.ground(stage, X, Y, d.mood, d.lamps, hero: sim.hero.pos, t: t, rich: rich) }
        nonisolated(unsafe) var px = o.data; let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: H) { y in var row = [UInt8](repeating: 255, count: W * 4); for x in 0..<W { let c = ground(x + ox, y + oy); for q in 0..<3 { row[x * 4 + q] = byte(c[q]) } }; lock.lock(); px.replaceSubrange((y * W * 4)..<((y + 1) * W * 4), with: row); lock.unlock() }
        o.data = px
        func over(_ j: Int, _ c: F3, _ a: Float, add: Bool = false) { for q in 0..<3 { let b = Float(o.data[j + q]) / 255; o.data[j + q] = byte(add ? b + c[q] * a : b * (1 - a) + c[q] * a) } }
        /// Un dreptunghi rotit, în unități de plan.
        func quad(_ x: Float, _ y: Float, _ hx: Float, _ hy: Float, _ turn: Float, _ f: (Float, Float, Int) -> Void) {
            let cx = (x - cam.x) * k + Float(W) / 2, cy = Float(H) / 2 - (y - cam.y) * k, cs = cos(turn), sn = sin(turn), rx = (abs(hx * cs) + abs(hy * sn)) * k, ry = (abs(hx * sn) + abs(hy * cs)) * k
            let x0 = max(0, Int(cx - rx)), x1 = min(W - 1, Int(cx + rx) + 1), y0 = max(0, Int(cy - ry)), y1 = min(H - 1, Int(cy + ry) + 1); guard x0 <= x1, y0 <= y1, hx > 0, hy > 0 else { return }
            for Y in y0...y1 { for X in x0...x1 {
                let dx = (Float(X) + 0.5 - cx) / k, dy = (cy - Float(Y) - 0.5) / k, u = (dx * cs + dy * sn) / hx * 0.5 + 0.5, v = (dy * cs - dx * sn) / hy * 0.5 + 0.5; if u < 0 || v < 0 || u >= 1 || v >= 1 { continue }; f(u, v, (Y * W + X) * 4)
            } }
        }
        for m in d.items.sorted(by: { $0.z < $1.z }) {
            switch m.kind {
            case .piece:
                let p = i.pieces[m.key]; for y in 0..<p.h { for x in 0..<p.w { let X = p.bx + x - ox, Y = p.by + y - oy; if X < 0 || Y < 0 || X >= W || Y >= H || stage.cutouts.data[((p.y + y) * stage.cutouts.width + p.x + x) * 4 + 3] == 0 { continue }; over((Y * W + X) * 4, ground(p.bx + x, p.by + y), 1) } }
            case .shadow, .body:
                let s = sheet(m.sheet), dark = m.kind == .shadow; guard let f = (dark ? s.info.shadow : s.info.body)[m.key] else { continue }
                let flip = m.sy < 0, z: Float = dark ? 2 : 1, b = s.pages[f.p], cx = f.ox * z * m.sx / k, cy = f.oy * z * m.sy / k, l = F3(m.light.x, m.light.y, m.light.z)
                quad(m.x + cx, m.y + cy, Float(f.w) * z * m.sx / k / 2, Float(f.h) * z * abs(m.sy) / k / 2, m.turn) { u, v0, j in
                    let v = flip ? 1 - v0 : v0
                    let x = f.x + min(f.w - 1, Int(u * Float(f.w))), y = f.y + min(f.h - 1, Int((1 - v) * Float(f.h))), q = (y * b.width + x) * 4, a = Float(b.data[q + 3]) / 255 * m.alpha; if a <= 0 { return }
                    if dark { over(j, .zero, a); return }
                    if let c = WatchLight.body(F3(Float(b.data[q]), Float(b.data[q + 1]), Float(b.data[q + 2])) / 255, light: l, flash: m.light.w, tint: m.tint, dissolve: m.dissolve, at: SIMD2(Float(x - f.x), Float(y - f.y)), edge: m.rim.z <= 0 ? nil : { c in
                        WatchLight.edge(c, uv: SIMD2(u, v), size: SIMD2(Float(f.w), Float(f.h)), rim: m.rim, glow: m.glow, a: Float(b.data[q + 3]) / 255) { w in if w.x < 0 || w.y < 0 || w.x >= 1 || w.y >= 1 { return 0 }; return Float(b.data[((f.y + min(f.h - 1, Int((1 - w.y) * Float(f.h)))) * b.width + f.x + min(f.w - 1, Int(w.x * Float(f.w)))) * 4 + 3]) / 255 }
                    }) { over(j, c, a) }
                }
            case .blend, .glow: quad(m.x + m.s.z, m.y + m.s.w, m.s.x, m.s.y, m.turn) { u, v, j in let c = WFX.color(m.fx, u, v, m.c, m.k, m.s, t); if c.w > 0 { over(j, F3(c.x, c.y, c.z), c.w, add: m.kind == .glow) } }
            case .flood:
                let b = tide ?? WatchLight.tide(sim.dungeon, i); tide = b
                for y in 0..<H { for x in 0..<W {
                    let fx = (Float(x + ox) + 0.5) / 8 - 0.5, fy = (Float(y + oy) + 0.5) / 8 - 0.5, X = Int(max(0, fx)), Y = Int(max(0, fy)), ax = max(0, fx) - Float(X), ay = max(0, fy) - Float(Y)
                    func at(_ i: Int, _ j: Int) -> Float { Float(b.data[(min(b.height - 1, j) * b.width + min(b.width - 1, i)) * 4]) / 255 }
                    let v = mix(mix(at(X, Y), at(X + 1, Y), ax), mix(at(X, Y + 1), at(X + 1, Y + 1), ax), ay); if v <= 0 { continue }
                    let q = Iso.unproject(Double((Float(x + ox) + 0.5 - Float(i.width) / 2) / k), Double((Float(i.height) / 2 - Float(y + oy) - 0.5) / k)), c = WatchLight.flood(v, SIMD2(Float(q.x + i.x), Float(q.y + i.y)), F3(m.c.x, m.c.y, m.c.z), m.alpha, t); if c.w > 0 { over((y * W + x) * 4, F3(c.x, c.y, c.z), c.w) }
                } }
            }
        }
        return o
    }
}
