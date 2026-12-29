import Foundation
import VatraCore

/// Cazuri de probă pentru shaderele ceasului: valorile trimise fiecăruia și imaginea calculată de perechea lui Swift.
public enum WatchCheck {
    struct Case: Encodable { var name: String, shader: String, w: Int, h: Int, tex: [String: String], val: [String: [Float]], expect: String }
    private static func flat(_ v: F4) -> [Float] { [v.x, v.y, v.z, v.w] }
    private static func flat(_ v: F3) -> [Float] { [v.x, v.y, v.z] }
    public static func write(to dir: URL) {
        var cases: [Case] = []
        func save(_ n: String, _ b: Bitmap) { try! b.png().write(to: dir.appendingPathComponent(n + ".png")) }
        for (n, c) in WatchLight.sources { try! c.write(to: dir.appendingPathComponent(n + ".glsl"), atomically: true, encoding: .utf8) }
        save("zgomot", WatchLight.noise); let t: Float = 2.37
        // efectele: culoarea înmulțită cu opacitatea, pe negru
        let k: [WFX: (F4, F4)] = [.glow: (.zero, F4(1, 1, 0, 0)), .band: (F4(2, 0, 0, 3), F4(1.5, 0.3, 0, 0)), .streak: (F4(4, 0, 0, 0), F4(1, 0.3, 0, 0)), .circle: (F4(0.6, 0, 0, 1.6), WFX.disc(1.6)), .cone: (F4(0.5, 0.7, 0.8, 2.2), WFX.cone(2.2, 0.8, 1.4)), .rect: (F4(0.4, 1.1, 2.2, 3.4), WFX.rect(3.4, 1.1, 2.2)), .slash: (F4(0.8, -1.2, 0.5, 1.9), WFX.cone(1.9, 0.5, 2.4)), .shaft: (F4(3, 0, 0, 0), F4(0.4, 1.5, 0, 1.5)), .fog: (F4(5, 0, 0, 1.2), WFX.disc(1.2)), .sigil: (F4(2, 0, 0.7, 1.4), WFX.disc(1.4)), .flame: (F4(6, 0, 0, 0), F4(0.4, 0.8, 0, 0.8)), .dome: (.zero, F4(1, 1, 0, 0)), .ring: (F4(0.3, 2, 0.4, 1.3), WFX.disc(1.3)), .bar: (F4(0.6, 6, 0, 0), F4(0.4, 0.07, 0, 0)), .veil: (F4(0.5, 0, 1.3, 2.1), F4(3.3, 3.9, 0, 0))]
        for f in WFX.allCases {
            let (p, s) = k[f]!; let c = f == .circle ? F4(1, 0.2, 0.13, 1) : f == .cone ? F4(0.36, 0.86, 1, 1) : F4(1, 0.62, 0.3, 0.8), n = 160; var b = Bitmap(n, n)
            for y in 0..<n { for x in 0..<n { let o = WFX.color(f, (Float(x) + 0.5) / Float(n), 1 - (Float(y) + 0.5) / Float(n), c, p, s, t), i = (y * n + x) * 4; for e in 0..<3 { b.data[i + e] = byte(o[e] * o.w) }; b.data[i + 3] = 255 } }
            let e = "asteptat-fx-\(f.rawValue)"; save(e, b)
            cases.append(Case(name: "\(f)", shader: "fx-\(f.rawValue)", w: n, h: n, tex: ["u_texture": "zgomot.png"], val: ["u_clock": [t], "a_c": flat(c), "a_k": flat(p), "a_s": flat(s)], expect: e + ".png"))
        }
        // fundalul, cu apă și cu lavă
        for (z, sh) in [("cisterne", "fundal-apa"), ("forja", "fundal-lava")] {
            let s = GameSim(mode: .arena, mission: MissionConfig(zone: z, difficulty: "scanteie", threat: 1, seed: 1), loadout: .starter, tuning: .watch()), st = Stage.bake(s, supersample: 1), m = WatchLight.mood(z), W = st.info.width, H = st.info.height
            var l = [WatchLight.Lamp(s.hero.pos, h: 1.3, radius: 5.2, m.hero)]; for k in 1..<WatchLight.lamps { l.append(.init(s.hero.pos + Vec2.fromAngle(Double(k)) * 3, h: 0.6, radius: 2.8, F3(Float(k) * 0.2, 0.3, 1 - Float(k) * 0.15))) }
            var b = Bitmap(W, H); for y in 0..<H { for x in 0..<W { let o = WatchLight.ground(st, x, y, m, l, hero: s.hero.pos, t: t), i = (y * W + x) * 4; for e in 0..<3 { b.data[i + e] = byte(o[e]) }; b.data[i + 3] = 255 } }
            save("scena-" + z, st.color); save("relief-" + z, st.relief); save("asteptat-" + z, b)
            var v: [String: [Float]] = ["u_clock": [t], "a_map": [1, 1, 0, 0], "u_size": [Float(W) / Stage.scale, Float(H) / Stage.scale], "u_center": [Float(st.info.x), Float(st.info.y)], "u_ambient": flat(m.ambient), "u_glint": flat(m.glint), "u_mist": flat(m.mist) + [m.amount]]
            func group(_ n: String, _ a: [F4]) { for g in 0..<(a.count + 3) / 4 { v[n + "\(g)"] = WatchLight.four(a, g).flatMap { [$0.x, $0.y, $0.z, $0.w] } } }
            func lights() { group("u_lamp", l.map { F4(Float($0.p.x), Float($0.p.y), $0.h, $0.r) }); group("u_tone", l.map { F4($0.c.x, $0.c.y, $0.c.z, 0) }) }
            lights()
            cases.append(Case(name: sh, shader: sh, w: W, h: H, tex: ["u_texture": "scena-\(z).png", "u_scene": "scena-\(z).png", "u_relief": "relief-\(z).png", "u_noise": "zgomot.png"], val: v, expect: "asteptat-\(z).png"))
            // același loc, în modul Calitate
            for k in WatchLight.lamps..<WatchLight.rich { l.append(.init(s.hero.pos + Vec2.fromAngle(Double(k)) * 2, h: 0.8, radius: 2.2, F3(0.4, 0.5, 0.3))) }
            let R = WatchLight.Rich(walls: WatchLight.walls(st.info), room: WatchLight.room(st.info), wet: WatchLight.wet(z), bodies: (0..<WatchLight.bodies).map { let p = s.hero.pos + Vec2.fromAngle(Double($0) * 1.1) * 1.4; return F4(Float(p.x), Float(p.y), 0.35, 1.1) })
            for y in 0..<H { for x in 0..<W { let o = WatchLight.ground(st, x, y, m, l, hero: s.hero.pos, t: t, rich: R), i = (y * W + x) * 4; for e in 0..<3 { b.data[i + e] = byte(o[e]) } } }
            save("asteptat-bogat-" + z, b); save("inalt-" + z, st.deep); save("ziduri-" + z, R.walls)
            lights(); group("u_solid", R.bodies); v["u_room"] = [R.room.x, R.room.y]; v["u_wet"] = [R.wet]
            cases.append(Case(name: sh + "-bogat", shader: sh + "-bogat", w: W, h: H, tex: ["u_texture": "scena-\(z).png", "u_scene": "scena-\(z).png", "u_relief": "relief-\(z).png", "u_deep": "inalt-\(z).png", "u_walls": "ziduri-\(z).png", "u_noise": "zgomot.png"], val: v, expect: "asteptat-bogat-\(z).png"))
            if z == "cisterne" {
                let q = WatchLight.tide(s.dungeon, st.info), n = 4, w = q.width * n, h = q.height * n, c = Theme.of(z).liquid; var o = Bitmap(w, h); save("maree", q)
                for y in 0..<h { for x in 0..<w {
                    let g = Iso.unproject(Double((Float(x) + 0.5 - Float(w) / 2) * 2 / Stage.scale), Double((Float(h) / 2 - Float(y) - 0.5) * 2 / Stage.scale)), e = WatchLight.flood(Float(q.data[(y / n * q.width + x / n) * 4]) / 255, SIMD2(Float(g.x + st.info.x), Float(g.y + st.info.y)), c, 0.8, t), i = (y * w + x) * 4
                    for a in 0..<3 { o.data[i + a] = byte(e[a] * e.w) }; o.data[i + 3] = 255
                } }
                save("asteptat-maree", o); cases.append(Case(name: "maree", shader: "maree", w: w, h: h, tex: ["u_texture": "maree.png", "u_noise": "zgomot.png"], val: ["u_clock": [t], "u_size": [Float(q.width) * 8 / Stage.scale, Float(q.height) * 8 / Stage.scale], "u_center": v["u_center"]!, "a_tint": flat(c) + [1], "a_fade": [0, 0.8]], expect: "asteptat-maree.png"))
            }
        }
        // un personaj lovit, înghețat pe jumătate și pe cale să se dizolve
        let c = Sprites.enemy("muced", dir: 1, pose: .idle(0)).body.image, L = F3(1.1, 0.8, 0.6), T = F4(0.4, 0.85, 1, 0.4); var o = Bitmap(c.width, c.height); save("corp", c)
        for y in 0..<c.height { for x in 0..<c.width { let i = (y * c.width + x) * 4, a = Float(c.data[i + 3]) / 255; if a > 0, let q = WatchLight.body(F3(Float(c.data[i]), Float(c.data[i + 1]), Float(c.data[i + 2])) / 255, light: L, flash: 0.2, tint: T, dissolve: 0.4, at: SIMD2(Float(x), Float(c.height - 1 - y))) { for e in 0..<3 { o.data[i + e] = byte(q[e] * a) } }; o.data[i + 3] = 255 } }
        save("asteptat-corp", o); cases.append(Case(name: "corp", shader: "corp", w: c.width, h: c.height, tex: ["u_texture": "corp.png", "u_noise": "zgomot.png"], val: ["a_light": flat(L) + [0.2], "a_tint": flat(T), "a_melt": [0.4, 1, Float(c.width), Float(c.height)]], expect: "asteptat-corp.png"))
        // cu marginea luminată din modul Calitate
        let rim = F4(0.8, 0.6, 0.9, 0), glow = F3(1, 0.6, 0.25), size = SIMD2(Float(c.width), Float(c.height))
        func alpha(_ w: SIMD2<Float>) -> Float { let x = min(c.width - 1, max(0, Int((w.x * size.x).rounded(.down)))), y = min(c.height - 1, max(0, Int(((1 - w.y) * size.y).rounded(.down)))); return Float(c.data[(y * c.width + x) * 4 + 3]) / 255 }
        for y in 0..<c.height { for x in 0..<c.width {
            let i = (y * c.width + x) * 4, a = Float(c.data[i + 3]) / 255, uv = SIMD2((Float(x) + 0.5) / size.x, 1 - (Float(y) + 0.5) / size.y); for e in 0..<4 { o.data[i + e] = e == 3 ? 255 : 0 }; if a < 0.004 { continue }
            if let q = WatchLight.body(F3(Float(c.data[i]), Float(c.data[i + 1]), Float(c.data[i + 2])) / 255, light: L, edge: { WatchLight.edge($0, uv: uv, size: size, rim: rim, glow: glow, a: a, alpha: alpha) }) { for e in 0..<3 { o.data[i + e] = byte(q[e] * a) } }
        } }
        save("asteptat-corp-bogat", o); cases.append(Case(name: "corp-bogat", shader: "corp-bogat", w: c.width, h: c.height, tex: ["u_texture": "corp.png", "u_noise": "zgomot.png"], val: ["a_light": flat(L) + [0], "a_tint": [0, 0, 0, 0], "a_melt": [0, 1, size.x, size.y], "a_rim": flat(rim), "a_glow": flat(glow)], expect: "asteptat-corp-bogat.png"))
        try! JSONEncoder().encode(cases).write(to: dir.appendingPathComponent("cazuri.json"))
    }
}
