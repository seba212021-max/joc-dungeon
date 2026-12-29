import Foundation
import VatraCore

/// Efectele ceasului: câte un shader mic pentru fiecare formă. Formulele Swift de aici sunt perechea celor GLSL și desenează previzualizările.
/// Orice schimbare se face în amândouă; `scripts/check-shaders.sh` le compară pixel cu pixel.
///
/// Fiecare efect e un dreptunghi. `c` = culoare și opacitate; `k` = doi parametri ai formei, rotația pe podea, raza;
/// `s` = jumătate din lățime și înălțime, apoi mijlocul lui față de punctul din lume, în unități de plan.
public enum WFX: Int, CaseIterable, Sendable {
    case glow = 1, band = 2, streak = 3, circle = 4, cone = 5, rect = 6, slash = 7, shaft = 8, fog = 9, sigil = 10, flame = 11, dome = 12, ring = 13, bar = 14, veil = 15
    /// Formele culcate pe podea; celelalte stau cu fața la ecran.
    public var flat: Bool { switch self { case .circle, .cone, .rect, .slash, .fog, .sigil, .ring: true; default: false } }

    /// Dreptunghiul cel mai strâns pentru o formă de pe podea.
    static func bounds(_ pts: [Vec2]) -> F4 {
        var lo = SIMD2<Float>(99, 99), hi = -lo
        for p in pts { let q = Iso.project(p), v = SIMD2(Float(q.x), Float(q.y)); lo = pointwiseMin(lo, v); hi = pointwiseMax(hi, v) }
        let h = (hi - lo) / 2 + 0.03, m = (hi + lo) / 2; return F4(h.x, h.y, m.x, m.y)
    }
    static func disc(_ r: Float) -> F4 { F4(r, r * abs(Iso.up.x) * 1.41421, 0, 0) }
    static func cone(_ r: Double, _ a: Double, _ w: Double) -> F4 { bounds([.zero] + (0...8).map { Vec2.fromAngle(a - w / 2 + w * Double($0) / 8) * (r * 1.02) }) }
    static func rect(_ l: Double, _ w: Double, _ a: Double) -> F4 { let u = Vec2.fromAngle(a), n = u.perpendicular * (w / 2); return bounds([n, .zero - n, u * l + n, u * l - n]) }

    /// Culoarea unui punct; `u, v` în 0…1, cu v în sus.
    static func color(_ f: WFX, _ u: Float, _ v: Float, _ c: F4, _ k: F4, _ s: F4, _ t: Float) -> F4 {
        let sx = u * 2 - 1, sy = v * 2 - 1, white = F3(1, 0.97, 0.9); var col = F3(c.x, c.y, c.z), a = c.w, q = SIMD2(sx, sy)
        if f.flat {
            let X = s.z + sx * s.x, gy = (s.w + sy * s.y) * 0.5 / Iso.up.x, g = SIMD2(0.70711 * X + gy, -0.70711 * X + gy), cs = cos(k.z), sn = sin(k.z)
            q = SIMD2(g.x * cs + g.y * sn, g.y * cs - g.x * sn)
        }
        func n(_ x: Float, _ y: Float, _ c: Int = 0) -> Float { WatchLight.n(x, y, c) }
        let ss = Shade.ss
        switch f {
        case .glow: let r = (q.x * q.x + q.y * q.y).squareRoot(), w = max(0, 1 - r); a *= w * w * (1 + 0.6 * w)
        case .band: let w = 1 - abs(q.y), m = w * w * (3 - 2 * w); a *= m * ss(0, 0.06, u) * (0.75 + 0.5 * n(u * k.w * 1.4 - t * 6, 3 + k.x)); col = mix(col, white, ss(0.45, 0.95, w))
        case .streak: let w = max(0, 1 - abs(q.y) / max(0.05, u)); a *= u * u * w * (0.6 + 0.6 * n(u * 3 - t * 5, k.x + v * 2)); col = mix(col, white, ss(0.55, 1, u * w))
        case .circle: return Shade.fx(c, F4(q.x / k.w, q.y / k.w, k.x, k.w), kind: 4, time: t)
        case .cone: return Shade.fx(c, F4(q.x / k.w, q.y / k.w, k.x, (k.y * 100).rounded() * 32 + min(31, k.w)), kind: 5, time: t)
        case .rect: if q.x < 0 || q.x > k.w || abs(q.y) > k.y / 2 { return .zero }; return Shade.fx(c, F4(q.x / k.w, q.y / k.y * 2, k.x, (k.w * 10).rounded() * 64 + min(63, k.y * 10)), kind: 6, time: t)
        case .slash: // k.x = cât a mers lama, k.y = jumătate de arc (semnul = sensul)
            let r = (q.x * q.x + q.y * q.y).squareRoot() / k.w, half = abs(k.y), an = atan2(q.y, q.x) * (k.y < 0 ? -1 : 1), p = (an + half) / (2 * half) // 0 = început, 1 = capăt
            if r > 1 || r < 0.42 || p < 0 || p > k.x { return .zero }
            let x = max(0, 1 - (k.x - p) / 0.85), y = (r - 0.42) / 0.58, fib = n(x * 5 + s.x, y * 9), edge = ss(0.6, 0.95, y) * (1 - ss(0.98, 1, y)), body = ss(0, 0.95, y) * ss(0.25, 0.85, fib + 0.45 * x)
            a *= ss(0, 0.55, x) * min(1.2, body * 0.7 + edge * 1.2 * (0.5 + 0.5 * fib)); col = mix(col, white, min(1, edge * x * 0.55))
        case .shaft: let w = 1 - abs(sx) * (1.5 - 0.5 * v), m = 0.55 + 0.45 * n(sx * 2 + k.x, t * 0.4 + k.x); a *= ss(0, 0.8, w) * m * ss(0, 0.06, v) * (1 - ss(0.3, 1, v))
        case .fog: let p = q / k.w, r = (p.x * p.x + p.y * p.y).squareRoot(); if r > 1 { return .zero }; a *= (1 - r * r) * ss(0.25, 0.8, n(p.x * 2.2 + k.x + t * 0.12, p.y * 2.2 - t * 0.08) * 0.65 + n(p.x * 5 - t * 0.1, p.y * 5 + k.x, 1) * 0.35)
        case .sigil: return Shade.fx(c, F4(q.x / k.w, q.y / k.w, k.x, 0), kind: 10, time: t)
        case .flame:
            let m = n(sx * 1.6 + k.x, v * 2.2 - t * 3) * 0.6 + n(sx * 3.6 + k.x, v * 4 - t * 5, 1) * 0.4, w = (1 - v) * (0.55 + 0.45 * ss(0, 0.15, v)), z = ss(0.05, 0.4, m + 0.35 - abs(sx) / max(0.05, w) * 0.55 - v * 0.55) * ss(0, 0.16, v + 0.1 * (1 - abs(sx)))
            a *= z; col = mix(col, F3(1.4, 1.05, 0.45), ss(0.55, 1, z * (1 - v) * (1.25 - abs(sx))))
        case .dome: return Shade.fx(c, F4(sx, sy, 0, 0), kind: 12, time: t)
        case .ring: // k.x = grosimea, din rază; k.y = jumătate de arc (≥ 3,2 = cerc întreg)
            let r = (q.x * q.x + q.y * q.y).squareRoot() / k.w; if r > 1 { return .zero }; if k.y < 3.2, abs(atan2(q.y, q.x)) > k.y { return .zero }
            let w = (r - (1 - k.x)) / k.x; if w < 0 { return .zero }; let e = ss(0, 0.75, w) * (1 - ss(0.88, 1, w)); a *= e; col = mix(col, white, ss(0.6, 0.85, w) * 0.5)
        case .bar: // k.x = plin, k.y = lățime / înălțime
            let bx = min(u, 1 - u) * k.y, by = min(v, 1 - v); if bx < 0.24 || by < 0.24 { return F4(0.05, 0.03, 0.06, 0.88 * a) }
            let f = (u - 0.24 / k.y) / (1 - 0.48 / k.y); if f < k.x { let e: Float = v > 0.55 ? 0.16 : 0; return F4(min(1, col.x + e), min(1, col.y + e), min(1, col.z + e), a) }; return F4(0.05, 0.03, 0.06, 0.7 * a)
        case .veil: // ceața din prim-plan și marginea ecranului; k.x = pericolul, 0…1
            let r = (sx * sx * 0.8 + sy * sy * 0.8).squareRoot(), e = ss(0.62, 1.3, r), m = n(sx * 1.3 + k.z + t * 0.16, sy * 1.3 + k.w - t * 0.05) * 0.6 + n(sx * 3 + k.z * 1.6 - t * 0.1, sy * 3 + k.w * 1.6, 1) * 0.4
            let f = ss(0.42, 0.85, m) * ss(0.25, 1.1, r) * a, d = e * 0.62, h = ss(0.55, 1.15, r) * k.x
            let al = 1 - (1 - f) * (1 - d) * (1 - h); if al <= 0.001 { return .zero }
            // ceața peste umbră peste roșu
            let dark: F3 = F3(0.02, 0.01, 0.03) * (d * (1 - h)), red: F3 = F3(0.85, 0.06, 0.05) * h, rgb: F3 = col * f + (dark + red) * (1 - f); return F4(rgb.x / al, rgb.y / al, rgb.z / al, al)
        }
        return F4(min(1, col.x), min(1, col.y), min(1, col.z), min(1, max(0, a)))
    }

    /// Zgomotul, scris pe loc: SpriteKit nu garantează că funcțiile ajutătoare văd texturile.
    private static func n(_ p: String, _ ch: String = "r") -> String { WatchLight.tap("u_texture", "(\(p)) / 16.0", ch) }
    /// Shaderul unei forme. Textura nodului e zgomotul comun. `glows` = pentru amestecul aditiv.
    public func source(glows: Bool) -> String {
        let floor = """
            float X = a_s.z + s.x * a_s.x; float gy = (a_s.w + s.y * a_s.y) * \(String(format: "%.5f", 0.5 / Iso.up.x));
            vec2 g = vec2(0.70711 * X + gy, -0.70711 * X + gy); float cs = cos(a_k.z); float sn = sin(a_k.z);
            q = vec2(g.x * cs + g.y * sn, g.y * cs - g.x * sn);
        """
        // inelul comun cercului și conului: r, an, R, umplere → k, hot
        let mark = """
            float d = (1.0 - r) * R; float turns = max(6.0, floor(R * 7.0 + 0.5)); float hot = 0.0; float m = 0.1;
            float style = c.b > c.r ? 1.0 : (c.g > 0.45 ? 2.0 : 0.0); float fill = a_k.x;
            if (r < fill) { m = style < 0.5 ? 0.3 + 0.24 * step(fract(r * R * 1.6 - t * 1.1 + an * turns / 12.5664), 0.4) : 0.2 + 0.08 * r; }
            float seg = fract((an + (style > 0.5 && style < 1.5 ? t * 0.35 : 0.0)) / 6.2832 * turns);
            if (style < 0.5) { float tooth = 1.0 - abs(seg - 0.5) * 2.0; if (d < 0.09 + 0.24 * tooth && d > 0.09) { m = max(m, 0.8); } if (d < 0.075) { m = 1.0; } }
            else if (style < 1.5) { if (d < 0.05) { m = 1.0; } else if (d > 0.24 && d < 0.275) { m = max(m, 0.75); } else { float yy = (d - 0.145) / 0.05; float xx = (seg - 0.5) * 6.2832 * r * R / turns / 0.05; if (xx * xx + yy * yy < 1.0) { m = 0.95; } } }
            else if (d < 0.07 && seg < 0.6) { m = 0.95; }
            if (fill > 0.02 && fill < 0.995 && abs(r - fill) * R < 0.045) { m = 1.0; hot = 0.85; }
        """
        let body: String = switch self {
        case .glow: "float w = max(0.0, 1.0 - length(q)); a *= w * w * (1.0 + 0.6 * w);"
        case .band: "float w = 1.0 - abs(q.y); a *= w * w * (3.0 - 2.0 * w) * smoothstep(0.0, 0.06, uv.x) * (0.75 + 0.5 * \(Self.n("vec2(uv.x * a_k.w * 1.4 - t * 6.0, 3.0 + a_k.x)"))); c = mix(c, white, smoothstep(0.45, 0.95, w));"
        case .streak: "float w = max(0.0, 1.0 - abs(q.y) / max(0.05, uv.x)); a *= uv.x * uv.x * w * (0.6 + 0.6 * \(Self.n("vec2(uv.x * 3.0 - t * 5.0, a_k.x + uv.y * 2.0)"))); c = mix(c, white, smoothstep(0.55, 1.0, uv.x * w));"
        case .circle: """
            float R = max(0.3, a_k.w); vec2 p = floor(q * 26.0) / 26.0 / R; float r = length(p); float an = atan(p.y, p.x);
            \(mark)
            a *= m; c = mix(c, white, hot); if (r > 1.0) { a = 0.0; }
        """
        case .cone: """
            float R = max(0.3, a_k.w); vec2 p = floor(q * 26.0) / 26.0 / R; float r = length(p); float an = atan(p.y, p.x);
            \(mark)
            if ((a_k.y - abs(an)) * r * R < 0.07) { m = 1.0; }
            a *= m; c = mix(c, white, hot); if (r > 1.0 || abs(an) > a_k.y) { a = 0.0; }
        """
        case .rect: """
            float L = a_k.w; float W = a_k.y; float x = floor(q.x * 26.0) / 26.0; float y = floor(q.y * 26.0) / 26.0; float qx = q.x / L;
            float rim = min(min(x, L - x), W * 0.5 - abs(y)); float style = c.b > c.r ? 1.0 : (c.g > 0.45 ? 2.0 : 0.0); float tooth = abs(fract(x * 2.2) - 0.5) * 2.0;
            float m = 0.12; float hot = 0.0;
            if (qx < a_k.x) { m = 0.3 + 0.24 * step(fract((x - abs(y)) * 1.6 - t * 1.2), 0.45); }
            if (style < 0.5 && W * 0.5 - abs(y) < 0.07 + 0.16 * tooth) { m = max(m, 0.85); }
            if (rim < 0.06) { m = 1.0; } if (abs(qx - a_k.x) * L < 0.06) { m = 1.0; hot = 0.8; }
            a *= m; c = mix(c, white, hot); if (q.x < 0.0 || q.x > L || abs(q.y) > W * 0.5) { a = 0.0; }
        """
        case .slash: """
            float r = length(q) / a_k.w; float h = abs(a_k.y); float an = atan(q.y, q.x) * (a_k.y < 0.0 ? -1.0 : 1.0); float p = (an + h) / (2.0 * h);
            float x = max(0.0, 1.0 - (a_k.x - p) / 0.85); float y = (r - 0.42) / 0.58; float fib = \(Self.n("vec2(x * 5.0 + a_s.x, y * 9.0)"));
            float edge = smoothstep(0.6, 0.95, y) * (1.0 - smoothstep(0.98, 1.0, y)); float bd = smoothstep(0.0, 0.95, y) * smoothstep(0.25, 0.85, fib + 0.45 * x);
            a *= smoothstep(0.0, 0.55, x) * min(1.2, bd * 0.7 + edge * 1.2 * (0.5 + 0.5 * fib)); c = mix(c, white, min(1.0, edge * x * 0.55));
            if (r > 1.0 || r < 0.42 || p < 0.0 || p > a_k.x) { a = 0.0; }
        """
        case .shaft: "float w = 1.0 - abs(s.x) * (1.5 - 0.5 * uv.y); a *= smoothstep(0.0, 0.8, w) * (0.55 + 0.45 * \(Self.n("vec2(s.x * 2.0 + a_k.x, t * 0.4 + a_k.x)"))) * smoothstep(0.0, 0.06, uv.y) * (1.0 - smoothstep(0.3, 1.0, uv.y));"
        case .fog: "vec2 p = q / a_k.w; float r2 = dot(p, p); a *= max(0.0, 1.0 - r2) * smoothstep(0.25, 0.8, \(Self.n("vec2(p.x * 2.2 + a_k.x + t * 0.12, p.y * 2.2 - t * 0.08)")) * 0.65 + \(Self.n("vec2(p.x * 5.0 - t * 0.1, p.y * 5.0 + a_k.x)", "g")) * 0.35);"
        case .sigil: """
            vec2 p = floor(q / a_k.w * 24.0) / 24.0; float r = length(p); float x = abs(p.x); float y = abs(p.y); float dm = x + y; float sq = max(x, y); float m = 0.0;
            if (abs(r - 0.93) < 0.04 || abs(r - 0.78) < 0.02) { m = 1.0; }
            if (a_k.x < 0.5) { if (abs(dm - 0.7) < 0.05) { m = 1.0; } }
            else { if (abs(dm - 0.74) < 0.045 || abs(sq - 0.53) < 0.035) { m = 1.0; } if (a_k.x > 1.5 && (abs(r - 0.3) < 0.035 || (min(x, y) < 0.03 && r > 0.3 && r < 0.74))) { m = 1.0; } }
            a *= max(m, (1.0 - r) * 0.3); if (r > 1.0) { a = 0.0; }
        """
        case .flame: """
            float ax = abs(s.x); float v = uv.y; float m = \(Self.n("vec2(s.x * 1.6 + a_k.x, v * 2.2 - t * 3.0)")) * 0.6 + \(Self.n("vec2(s.x * 3.6 + a_k.x, v * 4.0 - t * 5.0)", "g")) * 0.4;
            float w = (1.0 - v) * (0.55 + 0.45 * smoothstep(0.0, 0.15, v)); float z = smoothstep(0.05, 0.4, m + 0.35 - ax / max(0.05, w) * 0.55 - v * 0.55) * smoothstep(0.0, 0.16, v + 0.1 * (1.0 - ax));
            a *= z; c = mix(c, vec3(1.4, 1.05, 0.45), smoothstep(0.55, 1.0, z * (1.0 - v) * (1.25 - ax)));
        """
        case .dome: """
            float r = length(s); float hx = abs(fract(s.x * 3.2 + t * 0.1) - 0.5); float hy = abs(fract(s.y * 3.2 + (fract(s.x * 1.6) > 0.5 ? 0.5 : 0.0)) - 0.5); float ln = max(hx, hy) > 0.44 ? 0.55 : 0.0;
            a *= min(1.0, r * r * r * 0.9 + ln * (0.4 + 0.6 * r)); if (r > 1.0) { a = 0.0; }
        """
        case .ring: """
            float r = length(q) / a_k.w; float w = (r - (1.0 - a_k.x)) / a_k.x; a *= smoothstep(0.0, 0.75, w) * (1.0 - smoothstep(0.88, 1.0, w)); c = mix(c, white, smoothstep(0.6, 0.85, w) * 0.5);
            if (r > 1.0 || w < 0.0 || (a_k.y < 3.2 && abs(atan(q.y, q.x)) > a_k.y)) { a = 0.0; }
        """
        case .bar: """
            float bx = min(uv.x, 1.0 - uv.x) * a_k.y; float by = min(uv.y, 1.0 - uv.y); float f = (uv.x - 0.24 / a_k.y) / (1.0 - 0.48 / a_k.y);
            if (bx < 0.24 || by < 0.24) { c = vec3(0.05, 0.03, 0.06); a *= 0.88; } else if (f < a_k.x) { c += uv.y > 0.55 ? 0.16 : 0.0; } else { c = vec3(0.05, 0.03, 0.06); a *= 0.7; }
        """
        case .veil: """
            float r = sqrt(dot(s, s) * 0.8); float e = smoothstep(0.62, 1.3, r);
            float m = \(Self.n("vec2(s.x * 1.3 + a_k.z + t * 0.16, s.y * 1.3 + a_k.w - t * 0.05)")) * 0.6 + \(Self.n("vec2(s.x * 3.0 + a_k.z * 1.6 - t * 0.1, s.y * 3.0 + a_k.w * 1.6)", "g")) * 0.4;
            float f = smoothstep(0.42, 0.85, m) * smoothstep(0.25, 1.1, r) * a; float d = e * 0.62; float h = smoothstep(0.55, 1.15, r) * a_k.x;
            a = 1.0 - (1.0 - f) * (1.0 - d) * (1.0 - h); c = (c * f + (vec3(0.02, 0.01, 0.03) * d * (1.0 - h) + vec3(0.85, 0.06, 0.05) * h) * (1.0 - f)) / max(a, 0.001);
        """
        }
        return """
        void main() {
            vec2 uv = v_tex_coord; vec2 s = uv * 2.0 - 1.0; vec2 q = s; float t = u_clock; vec3 white = vec3(1.0, 0.97, 0.9);
            vec3 c = a_c.rgb; float a = a_c.a;
        \(flat ? floor : "")
        \(body)
            a = clamp(a, 0.0, 1.0);
            gl_FragColor = vec4(min(c, vec3(1.0)) * a, \(glows ? "1.0" : "a"));
        }
        """
    }
}
