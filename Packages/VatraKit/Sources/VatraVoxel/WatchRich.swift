import Foundation
import VatraCore

/// Modul Calitate al ceasului: umbre aruncate de ziduri și de corpuri, reflexii în podeaua udă, sclipiri pe piatră, ceață cu volum, lumină pe marginile personajelor.
/// Ca în `WatchLight`: aceeași formulă o dată în Swift și o dată în GLSL; orice schimbare se face în amândouă.
extension WatchLight {
    /// Ce primește în plus fundalul: harta zidurilor, cât de udă e podeaua, corpurile care aruncă umbră (loc, rază, înălțime).
    public struct Rich: Sendable { public var walls: Bitmap, room: SIMD2<Float>, wet: Float, bodies: [F4] }
    /// Pași de la punct la lampă; lampa eroului primește mai mulți, fiindcă umbrele ei se mișcă mereu.
    static let march = [10, 7, 7, 7], ray = 11, rayStep: Float = 0.2
    /// Contrastul modului Calitate: cât rămâne din lumina ambientală, cât cresc lămpile, cât de adâncă e umbra, cât de tare ies pietrele în relief, cât oglindește apa, cât de colorat e totul.
    static let dim: Float = 0.55, gain: Float = 1.75, deepShade: Float = 0.94, carve: Float = 1.3, mirror: Float = 0.78, vivid: Float = 1.18
    /// Înălțimea zidurilor pe podea, 8 puncte pe pătrat, puțin topită la margini ca umbra să iasă moale.
    public static func walls(_ i: Stage.Info) -> Bitmap {
        let a = max(1, i.across), b = max(1, i.tops.count / a), n = 8; var o = Bitmap(a * n, b * n)
        func top(_ x: Int, _ y: Int) -> Float { x < 0 || y < 0 || x >= a * n || y >= b * n || i.tops.isEmpty ? 0 : i.tops[y / n * a + x / n] }
        for y in 0..<(b * n) { for x in 0..<(a * n) {
            var s: Float = 0; for v in -1...1 { for u in -1...1 { s += top(x + u, y + v) } }
            let k = (y * a * n + x) * 4, h = byte(s / 9 / 4); for e in 0..<3 { o.data[k + e] = h }; o.data[k + 3] = 255
        } }
        return o
    }
    public static func room(_ i: Stage.Info) -> SIMD2<Float> { SIMD2(Float(max(1, i.across)), Float(max(1, i.tops.count / max(1, i.across)))) }
    public static func wet(_ zone: String) -> Float { Theme.wet(zone, camp: false) }
    /// Cât de udă e podeaua într-un loc.
    public static func puddle(_ g: SIMD2<Float>, _ wet: Float) -> Float {
        let q = SIMD2((g.x * 32).rounded(.down) / 32, (g.y * 32).rounded(.down) / 32), k: Float = n(q.x * 0.55 + 7, q.y * 0.55 + 7) * 0.75 + n(q.x * 1.7 + 3, q.y * 1.7 + 3, 1) * 0.25
        return Shade.ss(0, 0.08, k - (0.70 - 0.3 * wet))
    }
    /// Citire netedă dintr-o imagine oarecare, ca pe placa video; `u, v` în 0…1, cu v în sus.
    static func smooth(_ b: Bitmap, _ u: Float, _ v: Float) -> F3 {
        let x = min(Float(b.width) - 1, max(0, u * Float(b.width) - 0.5)), y = min(Float(b.height) - 1, max(0, (1 - v) * Float(b.height) - 0.5)), i = Int(x), j = Int(y), a = x - Float(i), c = y - Float(j), i1 = min(b.width - 1, i + 1), j1 = min(b.height - 1, j + 1)
        func at(_ i: Int, _ j: Int) -> F3 { let k = (j * b.width + i) * 4; return F3(Float(b.data[k]), Float(b.data[k + 1]), Float(b.data[k + 2])) / 255 }
        return mix(mix(at(i, j), at(i1, j), a), mix(at(i, j1), at(i1, j1), a), c)
    }
    /// Cât din lumina lămpii e oprită până în punct: 0…1.
    static func blocked(_ w0: F3, _ L: F3, _ steps: Int, _ r: Rich) -> Float {
        let e = L - w0; var oc: Float = 0
        for i in 0..<steps { let s = w0 + e * ((Float(i) + 0.5) / Float(steps)), top = smooth(r.walls, s.x / r.room.x, 1 - s.z / r.room.y).x * 4; oc = max(oc, Shade.ss(0, 0.35, top - s.y)) }
        let ll = max(0.01, e.x * e.x + e.z * e.z)
        for b in r.bodies {
            let bx = b.x - w0.x, bz = b.y - w0.z, q = min(1, max(0, (bx * e.x + bz * e.z) / ll)), dx = bx - e.x * q, dz = bz - e.z * q, ds = (dx * dx + dz * dz).squareRoot(), lx = b.x - L.x, lz = b.y - L.z
            let side: Float = 1 - Shade.ss(b.z * 0.5, b.z * 1.15, ds), start: Float = Shade.ss(0, 0.08, q), over: Float = 1 - Shade.ss(b.w - 0.3, b.w, w0.y + e.y * q), own: Float = Shade.ss(b.z * 0.6, b.z * 1.4, (lx * lx + lz * lz).squareRoot())
            oc = max(oc, side * start * over * own)
        }
        return oc
    }
    static func richGround(_ st: Stage, _ x: Int, _ y: Int, _ mood: Mood, _ l: [Lamp], hero: Vec2, t: Float, _ R: Rich) -> F3 {
        let W = st.color.width, H = st.color.height, k = Stage.scale, uv = SIMD2((Float(x) + 0.5) / Float(W), 1 - (Float(y) + 0.5) / Float(H)), size = SIMD2(Float(W), Float(H)) / k
        func at(_ b: Bitmap, _ u: SIMD2<Float>) -> F3 { let i = (min(H - 1, max(0, Int((1 - u.y) * Float(H)))) * W + min(W - 1, max(0, Int(u.x * Float(W))))) * 4; return F3(Float(b.data[i]), Float(b.data[i + 1]), Float(b.data[i + 2])) / 255 }
        let p = (uv - 0.5) * size, r = at(st.relief, uv), h = max(-0.5, at(st.deep, uv).x * 4 - 0.5), gy = (p.y - h * Iso.up.y) * (0.5 / Iso.up.x), g = SIMD2(0.70711 * p.x + gy + Float(st.info.x), -0.70711 * p.x + gy + Float(st.info.y))
        var c = at(st.color, uv), nn = SIMD2(r.x * 2 - 1, r.y * 2 - 1), glow: Float = r.z < 0.49 ? r.z * 2.2 : 0, wet: Float = 0, rip: Float = 0
        if r.z > 0.49 {
            let q = SIMD2((g.x * 24).rounded(.down) / 24, (g.y * 24).rounded(.down) / 24), a = n(q.x * 1.1 + t * 0.35, q.y * 1.1 + t * 0.16), b = n(q.x * 2.3 - t * 0.3, q.y * 2.3 + t * 0.38, 1), shore = max(0, (r.z - 0.55) / 0.45)
            let w = uv + SIMD2((a - 0.5) * 10, (0.5 - b) * 8) / (size * k); if at(st.relief, w).z > 0.49 { c = at(st.color, w) }
            c *= c
            if mood.lava { let wv = n(q.x * 0.7 + t * 0.12, q.y * 0.7 - t * 0.09, 2); c *= 0.55 + 1.1 * wv; glow = 0.9; let e = max(0, 1 - abs(a - b) * 7); c += mood.glint * (e * e * 0.35) }
            else { let e = max(0, 1 - abs(a - b) * 9), fm = Shade.ss(0.72, 0.8, shore + (b - 0.5) * 0.5 + 0.06 * sin(t * 1.6 + q.x * 2)); let shine: Float = e * e * 0.3 + fm * 0.22; c += mood.glint * shine; glow = 0.12; nn = SIMD2((a - 0.5) * 0.9, 0.75 + (b - 0.5) * 0.4); wet = 0.75 * (1 - fm); rip = (a - 0.5) * 0.35 }
        } else {
            c *= c; nn *= carve
            if abs(h) < 0.05, glow < 0.1 { wet = puddle(g, R.wet); rip = (n(g.x * 2.1 + t * 0.3, g.y * 2.1) - 0.5) * 0.05; nn += (SIMD2<Float>(rip, Iso.up.y) - nn) * (wet * 0.8); c *= 1 - 0.6 * wet }
        }
        let nz = max(0, 1 - nn.x * nn.x - nn.y * nn.y).squareRoot(), N = Iso.right * nn.x + Iso.up * nn.y + Iso.dir * nz, w0 = F3(g.x, h, g.y) + N * 0.1
        let dark = mood.ambient * dim; var lit = dark, sp = F3.zero, halo = F3.zero
        let mist: Float = 0.5 + n(g.x * 0.8 + t * 0.2, g.y * 0.8 - t * 0.15, 1)
        for (i, q) in l.prefix(rich).enumerated() {
            if i < casters { let a = Float(q.p.x - st.info.x), b = Float(q.p.y - st.info.y), ex = 0.70711 * (a - b) - p.x, ey = (a + b) * Iso.up.x + q.h * Iso.up.y - p.y; halo += q.c * (exp(-(ex * ex + ey * ey) * 1.5) * mist * (i == 0 ? 0.05 : 0.3)) }
            let d = SIMD2(Float(q.p.x), Float(q.p.y)) - g, len = (d.x * d.x + d.y * d.y).squareRoot(), near0 = max(0, 1 - len / q.r); if near0 <= 0 { continue }
            let dh = q.h - h, v = normalize(F3((d.x - d.y) * 0.7071, (d.x + d.y) * Iso.up.x + dh * Iso.up.y, (d.x + d.y) * Iso.dir.x + dh * Iso.dir.y))
            var near: Float = near0 * near0 * (3 - 2 * near0); if i < casters { near *= 1 - deepShade * blocked(w0, F3(Float(q.p.x), q.h, Float(q.p.y)), march[i], R) }
            let face: Float = max(0, nn.x * v.x + nn.y * v.y + nz * v.z), hv = normalize(v + F3(0, 0, 1)), sh: Float = max(0, nn.x * hv.x + nn.y * hv.y + nz * hv.z)
            lit += q.c * (near * (0.35 + 0.8 * face) * gain); let s4: Float = sh * sh * sh * sh, s16: Float = s4 * s4 * s4 * s4; sp += q.c * (near * s16)
        }
        let own: Float = glow * (0.82 + 0.3 * n(t * 1.7 + g.x * 0.2, g.y * 0.2, 2)); var o = c * lit + c * own + sp * (0.07 + 0.5 * wet)
        if wet > 0.02, !mood.lava || r.z < 0.49 { // raza oglindită urcă pe ecran până dă de un zid
            let bounce = F3(-Iso.dir.x, Iso.dir.y, -Iso.dir.z), rise = dot(bounce, Iso.up); let e0: Float = max(0, 1 - abs(n(g.x * 1.6 + t * 0.22, g.y * 1.6 - t * 0.1) - n(g.x * 1.1 - t * 0.17, g.y * 1.1 + t * 0.2, 2)) * 11)
            var m = o * 0.7 + mood.mist * 0.05 + mood.glint * lit * (e0 * e0 * 0.3), hit = false
            for i in 1...ray { let far = Float(i) * rayStep, w = uv + SIMD2(rip * far, rise * far / size.y); if hit { continue }; let d = at(st.deep, w).x * 4 - 0.5 - h - bounce.y * far; if d > -0.03, d < 0.6 { let q = at(st.color, w); hit = true; m = m * 0.35 + q * q * (lit + mood.ambient) * 1.15 } }
            if !hit { for q in l.prefix(casters) { let e = F3(Float(q.p.x) - g.x, q.h - h, Float(q.p.y) - g.y) + F3(rip, 0, -rip) * 2, along = max(0, dot(e, bounce)), off = e - bounce * along; m += q.c * (exp(-dot(off, off) * 2.2) * 1.7 * max(0, 1 - along / q.r)) } }
            o = mix(o, m, wet * mirror)
        }
        let far = Shade.ss(1.6, 6.5, length(F3(g.x - Float(hero.x), 0, g.y - Float(hero.y)))), m = n(g.x * 0.34 + t * 0.11, g.y * 0.34 - t * 0.07) * 0.65 + n(g.x * 0.9 - t * 0.13, g.y * 0.9 + t * 0.05, 1) * 0.35
        let low: Float = 1 - 0.75 * Shade.ss(0, 1.3, h), amount: Float = min(0.85, mood.amount * 1.5) * Shade.ss(0.34, 0.85, m) * (0.25 + 0.75 * far) * low
        o = mix(o, mood.mist * (F3(repeating: 0.55) + lit * 0.6), amount) + halo // ceața stă jos și prinde culoarea luminilor
        o = mix(F3(repeating: dot(o, F3(0.3, 0.6, 0.1))), o, vivid)
        return F3(max(0, o.x).squareRoot(), max(0, o.y).squareRoot(), max(0, o.z).squareRoot())
    }

    // MARK: Perechea GLSL
    private static func richLamp(_ k: Int) -> String {
        let bodies = (0..<Self.bodies).map { j in """
                bv = \(solidAt(j)).xy - w0.xz; q = clamp(dot(bv, e.xz) / ll, 0.0, 1.0);
                oc = max(oc, (1.0 - smoothstep(\(solidAt(j)).z * 0.5, \(solidAt(j)).z * 1.15, length(bv - e.xz * q))) * smoothstep(0.0, 0.08, q) * (1.0 - smoothstep(\(solidAt(j)).w - 0.3, \(solidAt(j)).w, w0.y + e.y * q)) * smoothstep(\(solidAt(j)).z * 0.6, \(solidAt(j)).z * 1.4, length(\(solidAt(j)).xy - \(lampAt(k)).xy)));
        """ }.joined(separator: "\n")
        let cast = k >= casters ? "" : """
                e = vec3(\(lampAt(k)).x, \(lampAt(k)).z, \(lampAt(k)).y) - w0; oc = 0.0;
                for (int i = 0; i < \(march[k]); i++) {
                    vec3 s = w0 + e * ((float(i) + 0.5) / \(march[k]).0);
                    oc = max(oc, smoothstep(0.0, 0.35, texture2D(u_walls, vec2(s.x / u_room.x, 1.0 - s.z / u_room.y)).r * 4.0 - s.y));
                }
                ll = max(0.01, dot(e.xz, e.xz));
        \(bodies)
                k *= 1.0 - \(f(deepShade)) * oc;
        """
        let halo = k >= casters ? "" : "    e.xy = vec2(0.70711 * (\(lampAt(k)).x - \(lampAt(k)).y - u_center.x + u_center.y), (\(lampAt(k)).x + \(lampAt(k)).y - u_center.x - u_center.y) * \(f(Iso.up.x)) + \(lampAt(k)).z * \(f(Iso.up.y))) - p; ha += \(toneAt(k)) * (exp(-dot(e.xy, e.xy) * 1.5) * mi * \(k == 0 ? "0.05" : "0.3"));\n"
        return halo + """
            d = \(lampAt(k)).xy - g; k = max(0.0, 1.0 - length(d) / \(lampAt(k)).w);
            if (k > 0.0) {
                k = k * k * (3.0 - 2.0 * k);
                float dh = \(lampAt(k)).z - h;
                v = normalize(vec3((d.x - d.y) * 0.7071, (d.x + d.y) * \(f(Iso.up.x)) + dh * \(f(Iso.up.y)), (d.x + d.y) * \(f(Iso.dir.x)) + dh * \(f(Iso.dir.y))));
        \(cast)
                l += \(toneAt(k)) * (k * (0.35 + 0.8 * max(0.0, dot(n3, v))) * \(f(gain)));
                float sh = max(0.0, dot(n3, normalize(v + vec3(0.0, 0.0, 1.0)))); sh *= sh; sh *= sh; sh *= sh; sh *= sh;
                sp += \(toneAt(k)) * (k * sh);
            }
        """
    }
    public static func richSource(lava: Bool) -> String {
        let bounce = F3(-Iso.dir.x, Iso.dir.y, -Iso.dir.z), rise = dot(bounce, Iso.up)
        return """
    void main() {
        vec4 own = texture2D(u_texture, v_tex_coord);
        vec4 done = vec4(0.0);
        if (own.a >= 0.004) {
        vec2 uv = v_tex_coord * a_map.xy + a_map.zw;
        vec2 p = (uv - 0.5) * u_size;
        float h = max(-0.5, texture2D(u_deep, uv).r * 4.0 - 0.5);
        float gy = (p.y - h * \(f(Iso.up.y))) * \(f(0.5 / Iso.up.x));
        vec2 g = vec2(0.70711 * p.x + gy, -0.70711 * p.x + gy) + u_center;
        vec3 r = texture2D(u_relief, uv).rgb;
        vec3 c = own.rgb;
        vec2 nn = r.xy * 2.0 - 1.0;
        float glow = r.z < 0.49 ? r.z * 2.2 : 0.0;
        float t = u_clock; float wet = 0.0; float rip = 0.0;
        if (r.z > 0.49) {
            vec2 q = floor(g * 24.0) / 24.0;
            float a = \(nz("q * 1.1 + vec2(t * 0.35, t * 0.16)"));
            float b = \(nz("q * 2.3 + vec2(-t * 0.3, t * 0.38)", "g"));
            float shore = max(0.0, (r.z - 0.55) / 0.45);
            vec2 w = uv + vec2((a - 0.5) * 10.0, (0.5 - b) * 8.0) / (u_size * \(f(Stage.scale)));
            if (texture2D(u_relief, w).b > 0.49) { c = texture2D(u_scene, w).rgb; }
            c = c * c;
    \(lava ? """
            float wv = \(nz("q * 0.7 + vec2(t * 0.12, -t * 0.09)", "b"));
            c *= 0.55 + 1.1 * wv; glow = 0.9;
            float e0 = max(0.0, 1.0 - abs(a - b) * 7.0);
            c += u_glint * (e0 * e0 * 0.35);
    """ : """
            float e0 = max(0.0, 1.0 - abs(a - b) * 9.0);
            float fm = smoothstep(0.72, 0.8, shore + (b - 0.5) * 0.5 + 0.06 * sin(t * 1.6 + q.x * 2.0));
            c += u_glint * (e0 * e0 * 0.3 + fm * 0.22); glow = 0.12;
            nn = vec2((a - 0.5) * 0.9, 0.75 + (b - 0.5) * 0.4);
            wet = 0.75 * (1.0 - fm); rip = (a - 0.5) * 0.35;
    """)
        } else {
            c = c * c; nn *= \(f(carve));
            if (abs(h) < 0.05 && glow < 0.1) {
                vec2 q = floor(g * 32.0) / 32.0;
                float k0 = \(nz("q * 0.55 + 7.0")) * 0.75 + \(nz("q * 1.7 + 3.0", "g")) * 0.25;
                wet = smoothstep(0.0, 0.08, k0 - (0.70 - 0.3 * u_wet));
                rip = (\(nz("g * 2.1 + vec2(t * 0.3, 0.0)")) - 0.5) * 0.05;
                nn = mix(nn, vec2(rip, \(f(Iso.up.y))), wet * 0.8); c *= 1.0 - 0.6 * wet;
            }
        }
        vec3 n3 = vec3(nn, sqrt(max(0.0, 1.0 - dot(nn, nn))));
        vec3 w0 = vec3(g.x, h, g.y) + vec3(0.70711 * n3.x + \(f(Iso.up.x)) * n3.y + \(f(Iso.dir.x)) * n3.z, \(f(Iso.up.y)) * n3.y + \(f(Iso.dir.y)) * n3.z, -0.70711 * n3.x + \(f(Iso.up.z)) * n3.y + \(f(Iso.dir.z)) * n3.z) * 0.1;
        float mi = 0.5 + \(nz("g * 0.8 + vec2(t * 0.2, -t * 0.15)", "g"));
        vec3 l = u_ambient * \(f(dim)); vec3 sp = vec3(0.0); vec3 ha = vec3(0.0); vec2 d; vec2 bv; vec3 v; vec3 e; float k; float oc; float ll; float q;
    \((0..<rich).map(richLamp).joined(separator: "\n"))
        vec3 o = c * l + c * (glow * (0.82 + 0.3 * \(nz("vec2(t * 1.7 + g.x * 0.2, g.y * 0.2)", "b")))) + sp * (0.07 + 0.5 * wet);
        if (wet > 0.02) {
            float e0 = max(0.0, 1.0 - abs(\(nz("g * 1.6 + vec2(t * 0.22, -t * 0.1)")) - \(nz("g * 1.1 + vec2(-t * 0.17, t * 0.2)", "b"))) * 11.0);
            vec3 m = o * 0.7 + u_mist.rgb * 0.05 + u_glint * l * (e0 * e0 * 0.3); float hit = 0.0;
            for (int i = 1; i <= \(ray); i++) {
                float s = float(i) * \(f(rayStep)); vec2 w = uv + vec2(rip * s, \(f(rise)) * s / u_size.y);
                if (hit < 0.5) {
                    float dd = texture2D(u_deep, w).r * 4.0 - 0.5 - h - \(f(bounce.y)) * s;
                    if (dd > -0.03 && dd < 0.6) { vec3 cc = texture2D(u_scene, w).rgb; hit = 1.0; m = m * 0.35 + cc * cc * (l + u_ambient) * 1.15; }
                }
            }
            if (hit < 0.5) {
                vec3 to = vec3(\(f(bounce.x)), \(f(bounce.y)), \(f(bounce.z))); float al;
    \((0..<casters).map { "            e = vec3(\(lampAt($0)).x - g.x, \(lampAt($0)).z - h, \(lampAt($0)).y - g.y) + vec3(rip, 0.0, -rip) * 2.0; al = max(0.0, dot(e, to)); e -= to * al; m += \(toneAt($0)) * (exp(-dot(e, e) * 2.2) * 1.7 * max(0.0, 1.0 - al / \(lampAt($0)).w));" }.joined(separator: "\n"))
            }
            o = mix(o, m, wet * \(f(mirror)));
        }
        float far = smoothstep(1.6, 6.5, length(g - \(lampAt(0)).xy));
        float mm = \(nz("g * 0.34 + vec2(t * 0.11, -t * 0.07)")) * 0.65 + \(nz("g * 0.9 + vec2(-t * 0.13, t * 0.05)", "g")) * 0.35;
        o = mix(o, u_mist.rgb * (0.55 + l * 0.6), min(0.85, u_mist.a * 1.5) * smoothstep(0.34, 0.85, mm) * (0.25 + 0.75 * far) * (1.0 - 0.75 * smoothstep(0.0, 1.3, h))) + ha;
        o = mix(vec3(dot(o, vec3(0.3, 0.6, 0.1))), o, \(f(vivid)));
        done = vec4(sqrt(max(o, vec3(0.0))) * own.a, own.a);
        }
        gl_FragColor = done;
    }
    """ }

    /// Lumina pe un personaj în modul Calitate: partea dinspre lampă e mai vie, iar marginea ei prinde culoarea lămpii. `rim` = direcția pe ecran și tăria; `alpha` citește opacitatea dintr-un punct vecin.
    static func edge(_ c: F3, uv: SIMD2<Float>, size: SIMD2<Float>, rim: F4, glow: F3, a: Float, alpha: (SIMD2<Float>) -> Float) -> F3 {
        let s = SIMD2(rim.x, rim.y), side: Float = ((uv.x - 0.5) * s.x + (uv.y - 0.5) * s.y) * 2, e: Float = max(0, a - alpha(uv + s * 4 / size)) * 0.55 + max(0, a - alpha(uv + s * 9 / size)) * 0.35
        return c * (1 + 0.32 * side * rim.z) + glow * (e * rim.z)
    }
    /// `a_rim` = direcția spre lampă pe ecran, tărie; `a_glow` = culoarea ei.
    public static let richBody = bodySource.replacingOccurrences(of: "    float y = dot(c, vec3(0.3, 0.6, 0.1));", with: """
            float sd = dot(v_tex_coord - 0.5, a_rim.xy) * 2.0;
            float ed = max(0.0, s.a - texture2D(u_texture, v_tex_coord + a_rim.xy * 4.0 / a_melt.zw).a) * 0.55 + max(0.0, s.a - texture2D(u_texture, v_tex_coord + a_rim.xy * 9.0 / a_melt.zw).a) * 0.35;
            c = c * (1.0 + 0.32 * sd * a_rim.z) + a_glow * (ed * a_rim.z);
            float y = dot(c, vec3(0.3, 0.6, 0.1));
    """)
}
