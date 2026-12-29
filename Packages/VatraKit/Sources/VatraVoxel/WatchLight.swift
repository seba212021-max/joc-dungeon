import Foundation
import VatraCore

/// Lumina vie a ceasului: shaderele SpriteKit și, lângă ele, aceleași formule în Swift, pentru previzualizări și pentru lumina personajelor.
/// Orice schimbare se face în amândouă.
public enum WatchLight {
    /// O lumină din lume: loc pe podea, înălțime, rază, culoare liniară.
    public struct Lamp: Sendable { public var p: Vec2, h: Float, r: Float, c: F3; public init(_ p: Vec2, h: Float = 1, radius: Float, _ c: F3) { self.p = p; self.h = h; r = radius; self.c = c } }
    public static let lamps = 6
    /// În modul Calitate: mai multe lămpi, dintre care primele aruncă umbre, și corpurile care le opresc lumina.
    public static let rich = 8, casters = 4, bodies = 6
    /// Atmosfera unei zone.
    public struct Mood: Sendable { public var ambient: F3, hero: F3, mist: F3, amount: Float, glint: F3, lava: Bool }
    public static func mood(_ zone: String) -> Mood {
        let t = Theme.of(zone), s = t.sky / max(0.001, max(t.sky.x, t.sky.y, t.sky.z)), lava = t.liquidLayer == .lava
        return Mood(ambient: mix(F3(repeating: 1), s, 0.35) * 0.36, hero: F3(0.98, 0.84, 0.62), mist: t.mist * 0.75, amount: 0.34 + 0.3 * t.mistAmount, glint: lava ? F3(1, 0.5, 0.12) : mix(t.liquid, F3(1, 1, 1), 0.5), lava: lava)
    }

    /// Zgomot neted care se repetă, patru canale: 128×128, 16 celule pe latură.
    public static let noise: Bitmap = {
        let n = 128, c = 16; var b = Bitmap(n, n)
        for y in 0..<n { for x in 0..<n { for q in 0..<4 {
            let u = Float(x) / Float(n) * Float(c), v = Float(y) / Float(n) * Float(c), i = Int(u), j = Int(v), a = u - Float(i), e = v - Float(j), s = a * a * (3 - 2 * a), t = e * e * (3 - 2 * e)
            func h(_ i: Int, _ j: Int) -> Float { hash(i % c, j % c, 11 + q * 7) }
            b.data[(y * n + x) * 4 + q] = q == 3 ? 255 : UInt8(mix(mix(h(i, j), h(i + 1, j), s), mix(h(i, j + 1), h(i + 1, j + 1), s), t) * 255)
        } } }
        return b
    }()
    /// O unitate de lume = o celulă de zgomot.
    static func n(_ x: Float, _ y: Float, _ q: Int = 0) -> Float { tap(Shade.fract(x / 16), Shade.fract(y / 16), q) }
    /// Citire netedă din zgomot, ca pe placa video: `u, v` în 0…1, cu v în sus. Ultimul texel nu se amestecă cu primul, deci marginea nu se vede.
    static func tap(_ u: Float, _ v: Float, _ q: Int) -> Float {
        let x = u * 127, y = v * 127, i = Int(x), j = Int(y), a = x - Float(i), b = y - Float(j), i1 = min(127, i + 1), j1 = min(127, j + 1)
        return noise.data.withUnsafeBufferPointer { d in func at(_ i: Int, _ j: Int) -> Float { Float(d[((127 - j) * 128 + i) * 4 + q]) }; return mix(mix(at(i, j), at(i1, j), a), mix(at(i, j1), at(i1, j1), a), b) / 255 }
    }
    /// Aceeași citire, în GLSL.
    static func tap(_ tex: String, _ p: String, _ ch: String) -> String { "texture2D(\(tex), fract(\(p)) * 0.9921875 + 0.00390625).\(ch)" }

    /// Lumina primită de un punct cu normala dată pe ecran.
    @inline(__always) static func light(_ g: SIMD2<Float>, _ nx: Float, _ ny: Float, _ mood: Mood, _ l: [Lamp]) -> F3 {
        let nz = max(0, 1 - nx * nx - ny * ny).squareRoot(); var s = mood.ambient
        for q in l {
            let d = SIMD2(Float(q.p.x), Float(q.p.y)) - g, len = (d.x * d.x + d.y * d.y).squareRoot(); if len >= q.r { continue }
            let v = normalize(F3((d.x - d.y) * 0.7071, (d.x + d.y) * Iso.up.x + q.h * Iso.up.y, (d.x + d.y) * Iso.dir.x + q.h * Iso.dir.y)), k = 1 - len / q.r
            let face: Float = nx * v.x + ny * v.y + nz * v.z, near: Float = k * k * (3 - 2 * k), power: Float = near * (0.35 + 0.8 * max(0, face)) // pe rând: compilatorul de pe Mac se încurcă în formule lungi
            s += q.c * power
        }
        return s
    }
    /// Lumina de pe un personaj: aceleași lămpi, din față, cu o parte minimă ca să se citească mereu.
    /// `most` = cât poate primi: luminile adunate (erou, lovitură, foc) ar albi culorile, mai ales la un boss. `pure` = cât de albă devine lumina, ca un trup albastru să nu se facă gri lângă torța eroului.
    public static func body(_ p: Vec2, _ mood: Mood, _ l: [Lamp], hero: Bool, most: Float = 1.12, pure: Float = 0) -> F3 {
        let v = light(SIMD2(Float(p.x), Float(p.y)), 0, 0.35, mood, l) + mood.ambient * 0.5
        if hero { return pointwiseMin(pointwiseMax(v, F3(repeating: 0.98)), F3(repeating: 1.08)) }
        let lit = pointwiseMax(v, F3(repeating: 0.62)), peak = max(lit.x, max(lit.y, lit.z)); let even = mix(lit, F3(repeating: peak), pure); return peak > most ? even * (most / peak) : even
    }

    /// Culoarea finală a unui pixel din fundal, în Swift. `x, y` = pixelul din imagine.
    static func ground(_ st: Stage, _ x: Int, _ y: Int, _ mood: Mood, _ l: [Lamp], hero: Vec2, t: Float, rich: Rich? = nil) -> F3 {
        if let rich { return richGround(st, x, y, mood, l, hero: hero, t: t, rich) }
        let W = st.color.width, H = st.color.height, k = Stage.scale
        func at(_ b: Bitmap, _ x: Int, _ y: Int) -> F3 { let i = (min(H - 1, max(0, y)) * W + min(W - 1, max(0, x))) * 4; return F3(Float(b.data[i]), Float(b.data[i + 1]), Float(b.data[i + 2])) / 255 }
        let q = Iso.unproject(Double((Float(x) + 0.5 - Float(W) / 2) / k), Double((Float(H) / 2 - Float(y) - 0.5) / k)), g = SIMD2(Float(q.x + st.info.x), Float(q.y + st.info.y))
        let r = at(st.relief, x, y); var c = at(st.color, x, y), nx = r.x * 2 - 1, ny = r.y * 2 - 1, glow = r.z < 0.49 ? r.z * 2.2 : 0
        if r.z > 0.49 {
            let p = SIMD2((g.x * 24).rounded(.down) / 24, (g.y * 24).rounded(.down) / 24), a = n(p.x * 1.1 + t * 0.35, p.y * 1.1 + t * 0.16), b = n(p.x * 2.3 - t * 0.3, p.y * 2.3 + t * 0.38, 1), shore = max(0, (r.z - 0.55) / 0.45)
            let dx = Int((a - 0.5) * 10), dy = Int((b - 0.5) * 8); if at(st.relief, x + dx, y + dy).z > 0.49 { c = at(st.color, x + dx, y + dy) }
            c *= c
            if mood.lava { let w = n(p.x * 0.7 + t * 0.12, p.y * 0.7 - t * 0.09, 2); c *= 0.55 + 1.1 * w; glow = 0.9; let e = max(0, 1 - abs(a - b) * 7); c += mood.glint * (e * e * 0.35) }
            else { let e = max(0, 1 - abs(a - b) * 9), f = Shade.ss(0.72, 0.8, shore + (b - 0.5) * 0.5 + 0.06 * sin(t * 1.6 + p.x * 2)); let shine: Float = e * e * 0.3 + f * 0.22; c += mood.glint * shine; glow = 0.12; nx = (a - 0.5) * 0.9; ny = 0.75 + (b - 0.5) * 0.4 }
        } else { c *= c }
        let own: Float = glow * (0.82 + 0.3 * n(t * 1.7 + g.x * 0.2, g.y * 0.2, 2)); var o = c * light(g, nx, ny, mood, l) + c * own
        let far = Shade.ss(1.6, 6.5, length(F3(g.x - Float(hero.x), 0, g.y - Float(hero.y)))), m = n(g.x * 0.34 + t * 0.11, g.y * 0.34 - t * 0.07) * 0.65 + n(g.x * 0.9 - t * 0.13, g.y * 0.9 + t * 0.05, 1) * 0.35
        o = mix(o, mood.mist, mood.amount * Shade.ss(0.38, 0.85, m) * far)
        return F3(max(0, o.x).squareRoot(), max(0, o.y).squareRoot(), max(0, o.z).squareRoot())
    }

    static func f(_ x: Float) -> String { String(format: "%.5f", x) }
    /// Două reguli ale SpriteKit, verificate de `scripts/check-spritekit.swift` (când un shader nu se compilează, imaginea se desenează simplu, fără nicio eroare):
    /// `gl_FragColor` se scrie o singură dată, la sfârșit, fără `return`; valorile și imaginile trimise nu pot trece de 31, așa că lămpile stau câte patru într-o matrice.
    /// Totul e scris pe loc, în `main`: SpriteKit nu garantează că funcțiile ajutătoare văd texturile și uniformele.
    static func lampAt(_ k: Int) -> String { "u_lamp\(k / 4)[\(k % 4)]" }
    static func toneAt(_ k: Int) -> String { "u_tone\(k / 4)[\(k % 4)].rgb" }
    static func solidAt(_ k: Int) -> String { "u_solid\(k / 4)[\(k % 4)]" }
    /// Valorile unei grupe de patru, coloană cu coloană; `rest` ține locul celor care lipsesc.
    public static func four(_ v: [F4], _ group: Int, rest: F4 = .zero) -> [F4] { (group * 4..<group * 4 + 4).map { $0 < v.count ? v[$0] : rest } }
    static func nz(_ p: String, _ ch: String = "r") -> String { tap("u_noise", "(\(p)) / 16.0", ch) }
    private static func lamp(_ k: Int) -> String { """
            d = \(lampAt(k)).xy - g; k = max(0.0, 1.0 - length(d) / \(lampAt(k)).w);
            v = normalize(vec3((d.x - d.y) * 0.7071, (d.x + d.y) * \(f(Iso.up.x)) + \(lampAt(k)).z * \(f(Iso.up.y)), (d.x + d.y) * \(f(Iso.dir.x)) + \(lampAt(k)).z * \(f(Iso.dir.y))));
            l += \(toneAt(k)) * (k * k * (3.0 - 2.0 * k) * (0.35 + 0.8 * max(0.0, dot(n3, v))));
    """ }
    /// Fundalul. `a_map` = scara și decalajul din coordonatele texturii proprii în cele ale fundalului (decupajele au foaia lor).
    public static func groundSource(lamps n: Int, mist: Bool, lava: Bool) -> String { """
    void main() {
        vec4 own = texture2D(u_texture, v_tex_coord);
        vec2 uv = v_tex_coord * a_map.xy + a_map.zw;
        vec2 p = (uv - 0.5) * u_size;
        float gy = p.y * \(f(0.5 / Iso.up.x));
        vec2 g = vec2(0.70711 * p.x + gy, -0.70711 * p.x + gy) + u_center;
        vec3 r = texture2D(u_relief, uv).rgb;
        vec3 c = own.rgb;
        vec2 nn = r.xy * 2.0 - 1.0;
        float glow = r.z < 0.49 ? r.z * 2.2 : 0.0;
        float t = u_clock;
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
            float e = max(0.0, 1.0 - abs(a - b) * 7.0);
            c += u_glint * (e * e * 0.35);
    """ : """
            float e = max(0.0, 1.0 - abs(a - b) * 9.0);
            float fm = smoothstep(0.72, 0.8, shore + (b - 0.5) * 0.5 + 0.06 * sin(t * 1.6 + q.x * 2.0));
            c += u_glint * (e * e * 0.3 + fm * 0.22); glow = 0.12;
            nn = vec2((a - 0.5) * 0.9, 0.75 + (b - 0.5) * 0.4);
    """)
        } else { c = c * c; }
        vec3 n3 = vec3(nn, sqrt(max(0.0, 1.0 - dot(nn, nn))));
        vec3 l = u_ambient; vec2 d; vec3 v; float k;
    \((0..<n).map(lamp).joined(separator: "\n"))
        vec3 o = c * l + c * (glow * (0.82 + 0.3 * \(nz("vec2(t * 1.7 + g.x * 0.2, g.y * 0.2)", "b"))));
    \(mist ? """
        float far = smoothstep(1.6, 6.5, length(g - \(lampAt(0)).xy));
        float m = \(nz("g * 0.34 + vec2(t * 0.11, -t * 0.07)")) * 0.65 + \(nz("g * 0.9 + vec2(-t * 0.13, t * 0.05)", "g")) * 0.35;
        o = mix(o, u_mist.rgb, u_mist.a * smoothstep(0.38, 0.85, m) * far);
    """ : "")
        gl_FragColor = vec4(sqrt(max(o, vec3(0.0))) * own.a, own.a);
    }
    """ }
    /// Personajele: lumină, sclipirea loviturii, nuanța stărilor, dizolvarea. `a_light` = rgb + sclipire; `a_tint` = rgb + cantitate; `a_melt` = dizolvare, opacitate, mărimea imaginii.
    public static let bodySource = """
    void main() {
        vec4 s = texture2D(u_texture, v_tex_coord); vec4 done = vec4(0.0);
        if (s.a >= 0.004) {
            vec3 c = s.rgb / s.a;
            c = c * c * a_light.rgb;
            float y = dot(c, vec3(0.3, 0.6, 0.1));
            c = mix(c, a_tint.rgb * (0.25 + 1.3 * y), a_tint.a);
            c = mix(c, vec3(1.0, 0.95, 0.86), a_light.a);
            float a = s.a * a_melt.y;
            if (a_melt.x > 0.0) {
                float d = \(tap("u_noise", "floor(v_tex_coord * a_melt.zw / 4.0) * vec2(0.137, 0.273)", "r")) * 0.9 + 0.05 - a_melt.x;
                if (d < 0.0) { a = 0.0; }
                if (d < 0.12) { c += vec3(1.5, 0.62, 0.16) * (1.0 - d / 0.12); }
            }
            done = vec4(sqrt(min(c, vec3(1.0))) * a, a);
        }
        gl_FragColor = done;
    }
    """
    // MARK: Mareea
    /// Cât de departe de mal e fiecare punct pe care îl acoperă apa: 0 = uscat, 1 = mijlocul apei. O optime din mărimea fundalului.
    public static func tide(_ d: Dungeon, _ i: Stage.Info) -> Bitmap {
        let w = i.width / 8, h = i.height / 8; var b = Bitmap(w, h)
        for y in 0..<h { for x in 0..<w {
            let q = Iso.unproject(Double((Float(x) + 0.5 - Float(w) / 2) * 8 / Stage.scale), Double((Float(h) / 2 - Float(y) - 0.5) * 8 / Stage.scale)), p = Vec2(q.x + i.x, q.y + i.y); var s = 0
            for u in -2...2 { for v in -2...2 { let t = (p + Vec2(Double(u), Double(v)) * 0.24).tile; if d.cover(t.x, t.y) == 3 || d[t.x, t.y] == .liquid { s += 1 } } }
            let o = (y * w + x) * 4; b.data[o] = UInt8(s * 10); b.data[o + 1] = 0; b.data[o + 2] = 0; b.data[o + 3] = 255
        } }
        return b
    }
    static func flood(_ m: Float, _ g: SIMD2<Float>, _ c: F3, _ rise: Float, _ t: Float) -> F4 {
        let e = 1 - rise * 0.92, a = n(g.x * 1.1 + t * 0.35, g.y * 1.1 + t * 0.16), b = n(g.x * 2.3 - t * 0.3, g.y * 2.3 + t * 0.38, 1), f = m + (b - 0.5) * 0.14 - e; if f <= 0 { return .zero }
        let w = max(0, 1 - abs(a - b) * 9), foam = 1 - Shade.ss(0.03, 0.12, f), col = c * F3(0.5, 0.62, 0.75) + F3(0.75, 0.95, 1) * (w * w * 0.2 + foam * 0.55); return F4(min(1, col.x), min(1, col.y), min(1, col.z), 0.5 + 0.3 * foam)
    }
    public static let floodSource = """
    void main() {
        vec2 p = (v_tex_coord - 0.5) * u_size; float t = u_clock;
        float gy = p.y * \(f(0.5 / Iso.up.x)); vec2 g = vec2(0.70711 * p.x + gy, -0.70711 * p.x + gy) + u_center;
        float a = \(nz("g * 1.1 + vec2(t * 0.35, t * 0.16)")); float b = \(nz("g * 2.3 + vec2(-t * 0.3, t * 0.38)", "g"));
        float f = texture2D(u_texture, v_tex_coord).r + (b - 0.5) * 0.14 - (1.0 - a_fade.y * 0.92);
        float w = max(0.0, 1.0 - abs(a - b) * 9.0); float foam = 1.0 - smoothstep(0.03, 0.12, f);
        vec3 c = a_tint.rgb * vec3(0.5, 0.62, 0.75) + vec3(0.75, 0.95, 1.0) * (w * w * 0.2 + foam * 0.55);
        float o = f > 0.0 ? 0.5 + 0.3 * foam : 0.0;
        gl_FragColor = vec4(min(c, vec3(1.0)) * o, o);
    }
    """
    /// Toate sursele, pentru verificarea din Linux.
    public static var sources: [(String, String)] {
        var l = [("corp", bodySource), ("maree", floodSource)]
        for v in [false, true] { l.append((v ? "fundal-lava" : "fundal-apa", groundSource(lamps: lamps, mist: true, lava: v))); l.append((v ? "fundal-lava-mic" : "fundal-apa-mic", groundSource(lamps: 2, mist: false, lava: v))); l.append((v ? "fundal-lava-bogat" : "fundal-apa-bogat", richSource(lava: v))) }
        l.append(("corp-bogat", richBody))
        for w in WFX.allCases { l.append(("fx-\(w.rawValue)", w.source(glows: true))); l.append(("fx-\(w.rawValue)-plin", w.source(glows: false))) }
        return l
    }

    /// Aceeași formulă pentru un pixel de personaj, în previzualizări.
    static func body(_ c0: F3, light l: F3, flash: Float = 0, tint: F4 = .zero, dissolve: Float = 0, at p: SIMD2<Float> = .zero, edge: ((F3) -> F3)? = nil) -> F3? {
        var c = c0 * c0 * l; if let edge { c = edge(c) }; let y = dot(c, F3(0.3, 0.6, 0.1))
        c = mix(c, F3(tint.x, tint.y, tint.z) * (0.25 + 1.3 * y), tint.w); c = mix(c, F3(1, 0.95, 0.86), flash)
        if dissolve > 0 {
            let u = Shade.fract((p.x / 4).rounded(.down) * 0.137), v = Shade.fract((p.y / 4).rounded(.down) * 0.273), d = tap(u, v, 0) * 0.9 + 0.05 - dissolve
            if d < 0 { return nil }; if d < 0.12 { c += F3(1.5, 0.62, 0.16) * (1 - d / 0.12) }
        }
        return F3(min(1, c.x).squareRoot(), min(1, c.y).squareRoot(), min(1, c.z).squareRoot())
    }
}
