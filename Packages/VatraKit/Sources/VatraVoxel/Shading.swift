import Foundation

/// Formulele de lumină și de efecte, identice cu cele din `Shaders.swift` (Metal). Orice schimbare se face în amândouă.
enum Shade {
    // axele texturii pentru fiecare față
    static let tangent: [F3] = [F3(0, 0, -1), F3(0, 0, 1), F3(1, 0, 0), F3(1, 0, 0), F3(1, 0, 0), F3(-1, 0, 0)]
    static let bitangent: [F3] = [F3(0, 1, 0), F3(0, 1, 0), F3(0, 0, -1), F3(0, 0, 1), F3(0, 1, 0), F3(0, 1, 0)]

    @inline(__always) static func fract(_ x: Float) -> Float { x - x.rounded(.down) }
    @inline(__always) static func h21(_ x: Float, _ y: Float) -> Float {
        var a = fract(x * 0.1031), b = fract(y * 0.1137); let c = fract((x + y) * 0.0973 + 0.31)
        let d = a * (b + 19.19) + b * (c + 23.71) + c * (a + 17.13); a += d; b += d
        return fract((a + b) * (c + d))
    }
    @inline(__always) static func vn(_ x: Float, _ y: Float) -> Float {
        let i = x.rounded(.down), j = y.rounded(.down), u = x - i, v = y - j, us = u * u * (3 - 2 * u), vs = v * v * (3 - 2 * v)
        return mix(mix(h21(i, j), h21(i + 1, j), us), mix(h21(i, j + 1), h21(i + 1, j + 1), us), vs)
    }
    @inline(__always) static func ss(_ a: Float, _ b: Float, _ x: Float) -> Float { let t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t) }

    struct Material { var c: F3, glow: Float, nx: Float, ny: Float, gloss: Float, h: Float }
    struct Tex { let c: [F4], s: [F4] } // culoare liniară + strălucire; suprafață
    static let slices: [Tex] = Textures.all.map { q in
        let n = Textures.size * Textures.size
        return Tex(c: (0..<n).map { i in let r = Float(q.color[i * 4]) / 255, g = Float(q.color[i * 4 + 1]) / 255, b = Float(q.color[i * 4 + 2]) / 255; return F4(r * r * 1.5, g * g * 1.5, b * b * 1.5, Float(q.color[i * 4 + 3]) / 255) },
                   s: (0..<n).map { i in F4(Float(q.surface[i * 4]) / 127.5 - 1, Float(q.surface[i * 4 + 1]) / 127.5 - 1, Float(q.surface[i * 4 + 2]) / 255, Float(q.surface[i * 4 + 3]) / 255) })
    }
    @inline(__always) static func sample(_ layer: Int, _ u: Float, _ v: Float) -> Material {
        let n = Textures.size, x = Int((fract(u) * Float(n))), y = Int((fract(v) * Float(n))), i = min(n - 1, y) * n + min(n - 1, x), t = slices[layer], c = t.c[i], s = t.s[i]
        return Material(c: F3(c.x, c.y, c.z), glow: c.w, nx: s.x, ny: s.y, gloss: s.z, h: s.w)
    }
    @inline(__always) static func xyz(_ q: F4) -> F3 { F3(q.x, q.y, q.z) }

    struct In { var pos: F3, normal: Int, n: F3, tx: F3, ty: F3, albedo: F3, baked: F3, uv: (Float, Float), ao: Float, emissive: Float, layer: Int, second: Int, blend: Float, shore: Float, local: F3 }

    /// Lumina primită de un punct.
    @inline(__always) static func light(_ p: F3, _ n: F3, _ v: F3, gloss: Float, ao: Float, baked: F3, u: Uniforms, lights: [PointLight], sun sh: Float) -> (diffuse: F3, spec: F3) {
        let sun = xyz(u.sun), nl = max(0, dot(n, sun))
        var l: F3 = mix(xyz(u.ground), xyz(u.sky), n.y * 0.5 + 0.5) * (0.85 * ao), s = F3.zero
        l += xyz(u.sunColor) * (u.sun.w * nl * sh * (0.45 + 0.55 * ao)); l += baked * (0.45 + 0.55 * ao)
        let power = 6 + 58 * gloss * gloss, k = gloss * gloss * 1.3
        if k > 0.05 { let h = max(0, dot(n, normalize(sun + v))); s += xyz(u.sunColor) * (pow(h, power) * k * sh * u.sun.w); let g: Float = pow(max(0, dot(n, normalize(F3(0.2, 0.7, 0.2) + v))), power * 0.5); s += baked * (g * k * 0.6) }
        for q in lights {
            let d: F3 = xyz(q.p) - p, len: Float = length(d); if len >= q.p.w { continue }
            let f: Float = 1 - len / q.p.w, dir: F3 = d / max(len, 0.01), ff: Float = f * f, c: F3 = F3(q.c.x, q.c.y, q.c.z) * ff
            l += c * ((0.25 + 0.75 * max(0, dot(n, dir))) * (0.5 + 0.5 * ao))
            if k > 0.05 { s += c * (pow(max(0, dot(n, normalize(dir + v))), power) * k) }
        }
        return (l, s)
    }
    static func surface(_ i: In, inst: Instance, u: Uniforms, lights: [PointLight], sun: (F3) -> Float) -> F3 {
        let time = u.eye.w, kind = i.layer / Layer.variants, eye = xyz(u.eye), v = normalize(eye - i.pos)
        var c: F3
        if kind == Int(Layer.liquid.rawValue) { c = water(i, v, u, lights, time) }
        else if kind == Int(Layer.lava.rawValue) { c = lava(i, v, u, lights, time) }
        else {
            var m = sample(i.layer, i.uv.0, i.uv.1), ao = i.ao
            if i.blend > 0.02 { // al doilea material intră întâi în rosturi
                let px = (i.pos.x * 32).rounded(.down) / 32, pz = ((i.pos.z + i.pos.y) * 32).rounded(.down) / 32
                let e = i.blend * 1.25 + (vn(px * 2.6, pz * 2.6) - 0.5) * 0.75 + (vn(px * 9, pz * 9) - 0.5) * 0.25 - (0.3 + 0.4 * m.h)
                if e > 0 { m = sample(i.second, i.uv.0, i.uv.1); if e < 0.05 { m.c *= 1.12 } } else if e > -0.1 { ao *= 0.72 }
            }
            let n = normalize(i.n + i.tx * (m.nx * 0.8) + i.ty * (m.ny * 0.8))
            let tint = F3(inst.tint.x, inst.tint.y, inst.tint.z), a = i.albedo * tint * m.c * 1.25
            let nl = dot(i.n, xyz(u.sun)), l = light(i.pos, n, v, gloss: m.gloss, ao: ao, baked: i.baked, u: u, lights: lights, sun: nl > 0 ? sun(i.pos + i.n * 0.05) : 0)
            let pulse = 0.8 + 0.2 * sin(time * 2.2 + i.pos.x * 0.7 + i.pos.z * 0.9)
            let e = min(1, max(0, max(i.emissive, m.glow * pulse) + inst.tint.w))
            c = mix(a * l.diffuse, a * 1.22 + F3(repeating: 0.01), e)
            c += l.spec * (kind == Int(Layer.metal.rawValue) || kind == Int(Layer.bronze.rawValue) ? mix(F3(1, 1, 1), a * 1.6, 0.6) : F3(repeating: 0.7))
            if kind == Int(Layer.crystal.rawValue) { let f = 1 - max(0, dot(n, v)); c += a * (0.10 + 0.6 * f * f) }
            if u.shade.w > 0, i.n.y > -0.5 { // caustice acolo unde ajunge lumina apei
                let q = i.pos.x + i.pos.y * 0.6, z = i.pos.z + i.pos.y * 0.6, w = 1 - abs(vn(q * 1.7 + time * 0.35, z * 1.7) - vn(q * 1.7, z * 1.7 - time * 0.3)) * 5
                c += a * F3(0.5, 0.95, 1) * (max(0, w) * u.shade.w * min(1, i.baked.z * 1.4))
            }
        }
        let fx = inst.fx
        if fx.w != 0 { // obiect fermecat: vene care urcă de-a lungul armei
            let k = min(1, abs(fx.w)), w = vn(i.local.y * 9 - time * 2.4, (i.local.x + i.local.z) * 14), r = 1 - abs(w - 0.5) * 7, g = max(0, r) * k * (0.6 + 0.4 * sin(time * 3 + i.local.y * 6))
            c += (fx.w > 1.5 ? F3(1, 0.16, 0.62) : fx.w > 0 ? F3(1, 0.45, 0.08) : F3(0.2, 0.6, 1)) * (g * 1.5) + c * (0.15 * k)
        }
        let rim = pow(1 - max(0, dot(i.n, v)), 2) * abs(fx.z)
        c += (fx.z >= 0 ? F3(1, 0.72, 0.42) : F3(0.45, 0.75, 1)) * (rim * 0.32)
        if fx.x > 0 { c = c * (1 + 1.1 * fx.x) + F3(0.34, 0.29, 0.24) * fx.x }
        if fx.y > 0 { let e = h21((i.local.x * 16).rounded(.down) + (i.local.z * 16).rounded(.down) * 7, (i.local.y * 16).rounded(.down)) - fx.y; if e < 0.14 { c += F3(1.4, 0.6, 0.15) * (1 - e / 0.14) } }
        return fog(c, i.pos, u, time)
    }
    /// Relieful unui punct, văzut din camera ceasului: x, y = normala pe ecran, z = strălucirea proprie (sub 0,5) sau apropierea malului (peste 0,5, doar lichide).
    static func relief(_ i: In, inst: Instance) -> F4 {
        let kind = i.layer / Layer.variants, r = Iso.right, u = Iso.up
        if kind == Int(Layer.liquid.rawValue) || kind == Int(Layer.lava.rawValue) { return F4(dot(i.n, r), dot(i.n, u), i.normal == 2 ? 0.55 + 0.45 * min(1, i.shore) : 0.5, 1) }
        let m = sample(i.layer, i.uv.0, i.uv.1), n = normalize(i.n + i.tx * (m.nx * 1.1) + i.ty * (m.ny * 1.1))
        return F4(dot(n, r), dot(n, u), 0.45 * min(1, max(i.emissive, m.glow) + inst.tint.w), 1)
    }
    /// Pixelii dizolvați nu se desenează.
    @inline(__always) static func dissolved(_ l: F3, _ k: Float) -> Bool { k > 0 && h21((l.x * 16).rounded(.down) + (l.z * 16).rounded(.down) * 7, (l.y * 16).rounded(.down)) < k }

    static func fog(_ c0: F3, _ p: F3, _ u: Uniforms, _ time: Float) -> F3 {
        var c = c0
        let fd = length(F3(p.x - u.focus.x, 0, p.z - u.focus.z)), far = xyz(u.fog)
        let mist = u.mist.w * (1 - ss(-0.3, 1.1, p.y)) * (0.25 + 0.75 * vn(p.x * 0.33 + time * 0.10, p.z * 0.33 - time * 0.07)) * ss(2.5, 9, fd)
        c = mix(c, xyz(u.mist), min(0.75, mist))
        let deep = ss(-0.3, -8, p.y); c = mix(c, mix(xyz(u.mist) * 0.8, xyz(u.abyss), ss(0.1, 1, deep)), min(1, ss(0, 0.8, deep) * 1.05))
        return mix(c, far, ss(9.5, 21, fd) * u.fog.w)
    }
    private static func water(_ i: In, _ v: F3, _ u: Uniforms, _ lights: [PointLight], _ t: Float) -> F3 {
        let up = i.normal == 2, x = ((up ? i.pos.x : i.pos.x + i.pos.z) * 32).rounded(.down) / 32, y = ((up ? i.pos.z : i.pos.y + t * 2.6) * 32).rounded(.down) / 32
        if !up { // cascadă
            let a = vn(x * 7, y * 0.9), b = vn(x * 15 + 3, y * 1.7), k = a * 0.6 + b * 0.4, foam = ss(0.55, 0.75, k + 0.35 * i.shore)
            return fog(mix(i.albedo * (0.35 + 0.6 * k), mix(i.albedo * 1.7, F3(0.62, 0.78, 0.82), 0.5), foam * 0.75) * (F3(repeating: 0.45) + i.baked * 0.45), i.pos, u, t)
        }
        let a = vn(x * 1.3 + t * 0.22, y * 1.3 + t * 0.1), b = vn(x * 2.9 - t * 0.2, y * 2.9 + t * 0.26), s = i.shore
        var c = mix(i.albedo * 0.16, i.albedo * 0.9, ss(0, 1.1, s * 0.85 + (a - 0.5) * 0.5))
        let n = normalize(F3((a - 0.5) * 0.7, 1, (b - 0.5) * 0.7)), l = light(i.pos, n, v, gloss: 0.95, ao: 1, baked: i.baked, u: u, lights: lights, sun: 0.7)
        c = c * (l.diffuse + F3(repeating: 0.35)) + l.spec * 0.8 + xyz(u.sky) * (0.22 * pow(1 - max(0, dot(n, v)), 2))
        let line = 1 - abs(a - b) * 9; if line > 0.35 { c += i.albedo * (0.35 * line) }
        if s + (b - 0.5) * 0.45 + 0.05 * sin(t * 1.4 + x) > 0.86 { c = mix(c, mix(i.albedo * 1.6, F3(0.6, 0.72, 0.75), 0.55) * (0.3 + 0.5 * min(1.2, dot(l.diffuse, F3(0.33, 0.33, 0.33)))), 0.7) }
        return fog(c, i.pos, u, t)
    }
    private static func lava(_ i: In, _ v: F3, _ u: Uniforms, _ lights: [PointLight], _ t: Float) -> F3 {
        let up = i.normal == 2, x = ((up ? i.pos.x : i.pos.x + i.pos.z) * 32).rounded(.down) / 32, y = ((up ? i.pos.z : i.pos.y + t * 0.9) * 32).rounded(.down) / 32
        let w = vn(x * 0.9 + t * 0.12, y * 0.9 - t * 0.09)
        let m = sample(Int(Layer.lava.slice(i.layer % 3)), (x + t * 0.045 + w * 0.22) * 0.5, (up ? y + t * 0.03 + w * 0.22 : y) * 0.5)
        var g = m.glow * (0.55 + 0.75 * w) + ss(0.62, 1.05, i.shore + (w - 0.5) * 0.3) * 0.8 + (up ? 0 : 0.35)
        if up { // bule care cresc și plesnesc
            let cx = (i.pos.x * 0.9).rounded(.down), cy = (i.pos.z * 0.9).rounded(.down), h = h21(cx, cy), ph = fract(t * (0.25 + 0.2 * h) + h * 7), dx = fract(i.pos.x * 0.9) - 0.3 - 0.4 * h, dy = fract(i.pos.z * 0.9) - 0.3 - 0.4 * fract(h * 9), r = (dx * dx + dy * dy).squareRoot(), rad = 0.24 * ph
            if h > 0.45 { g += (r < rad ? 0.35 * ph : 0) + max(0, 1 - abs(r - rad) * 26) * (1 - ph) }
        }
        g = min(1.25, g)
        let l = light(i.pos, i.n, v, gloss: 0.3, ao: 1, baked: i.baked, u: u, lights: lights, sun: 0.6)
        let hot = mix(F3(0.75, 0.07, 0.01), mix(F3(1.25, 0.34, 0.03), F3(1.7, 1.05, 0.28), ss(0.6, 1.2, g)), ss(0.1, 0.7, g))
        return fog(mix(m.c * 1.25 * (l.diffuse * 0.7 + F3(0.25, 0.07, 0.03)), hot, ss(0.04, 0.4, g)), i.pos, u, t)
    }

    // MARK: Efecte plate
    /// Culoarea unui efect: `c` culoarea vârfului, `q` = uv + parametri.
    static func fx(_ c: F4, _ q: F4, kind: Int, time t: Float) -> F4 {
        var a = c.w, col = F3(c.x, c.y, c.z)
        let white = F3(1, 0.97, 0.9)
        switch kind {
        case 1: let r = (q.x * q.x + q.y * q.y).squareRoot(); if r > 1 { return .zero }; a *= q.z > 0 ? min(1, (1 - r) * 8) : (1 - r) * (1 - r) * 1.6 + (1 - r) * 0.3
        case 2: let k = 1 - abs(q.y); a *= k * k * (3 - 2 * k)
        case 3: // dâră cu fire
            let k = 1 - abs(q.y), s = vn(q.x * 3 - t * 5, q.y * 5 + q.z); a *= k * (0.35 + 0.9 * s) * q.x
        case 4: // cerc runic; w = raza
            let R = max(0.3, q.w), px = (q.x * R * 26).rounded(.down) / 26 / R, py = (q.y * R * 26).rounded(.down) / 26 / R, r = (px * px + py * py).squareRoot(); if r > 1 { return .zero }
            let s = ring(r, atan2(py, px), R, q.z, F2style(c), t); a *= s.a; col = mix(col, white, s.hot)
        case 5: // con; w = 32·(unghi·100) + raza
            let ha = (q.w / 32).rounded(.down) / 100, R = max(0.3, q.w.truncatingRemainder(dividingBy: 32)), px = (q.x * R * 26).rounded(.down) / 26 / R, py = (q.y * R * 26).rounded(.down) / 26 / R
            let r = (px * px + py * py).squareRoot(), an = atan2(py, px); if r > 1 || abs(an) > ha { return .zero }
            let side = (ha - abs(an)) * r * R; var s = ring(r, an, R, q.z, F2style(c), t); if side < 0.07 { s = (1, s.hot) }
            a *= s.a; col = mix(col, white, s.hot)
        case 6: // dreptunghi; w = 64·(lungime·10) + lățime·10
            let L = (q.w / 64).rounded(.down) / 10, W = q.w.truncatingRemainder(dividingBy: 64) / 10, x = (q.x * L * 26).rounded(.down) / 26, y = (q.y * W / 2 * 26).rounded(.down) / 26
            let edge = min(min(x, L - x), W / 2 - abs(y)), style = F2style(c), tooth = abs(fract(x * 2.2) - 0.5) * 2
            var k: Float = 0.12, hot: Float = 0
            if q.x < q.z { k = 0.3 + 0.24 * (fract((x - abs(y)) * 1.6 - t * 1.2) < 0.45 ? 1 : 0) }
            if style == 0, W / 2 - abs(y) < 0.07 + 0.16 * tooth { k = max(k, 0.85) }
            if edge < 0.06 { k = 1 }; if abs(q.x - q.z) * L < 0.06 { k = 1; hot = 0.8 }
            a *= k; col = mix(col, white, hot)
        case 7: // tăietură: x = de-a lungul arcului (1 = vârf), y = spre margine, z = semințe
            let fib = vn(q.x * 5 + q.z, q.y * 16), edge = ss(0.6, 0.97, q.y) * (1 - ss(0.985, 1, q.y)), body = ss(0, 0.95, q.y) * ss(0.25, 0.85, fib + 0.45 * q.x)
            let tail = ss(0, 0.5, q.x) * (1 - 0.0 * q.y); a *= tail * min(1.2, body * 0.75 + edge * 1.3 * (0.6 + 0.4 * fib)); col = mix(col, white, min(1, edge * q.x * 0.8))
        case 8: // rază de lumină: x lateral, y de-a lungul
            let k = 1 - abs(q.x), s = 0.55 + 0.45 * vn(q.x * 4 + q.z, t * 0.25 + q.z); a *= ss(0, 0.7, k) * s * ss(0, 0.12, q.y) * (1 - ss(0.45, 1, q.y))
        case 9: let r = (q.x * q.x + q.y * q.y).squareRoot(); if r > 1 { return .zero }; a *= (1 - r * r) * ss(0.25, 0.8, vn(q.x * 2.2 + q.z + t * 0.12, q.y * 2.2 - t * 0.08) * 0.65 + vn(q.x * 5 - t * 0.1, q.y * 5 + q.z) * 0.35)
        case 10: // semn runic: z = desenul (0 romb, 1 stea, 2 coroană), w = rotație
            let cs = cos(q.w), sn = sin(q.w), x = ((q.x * cs - q.y * sn) * 24).rounded(.down) / 24, y = ((q.x * sn + q.y * cs) * 24).rounded(.down) / 24, r = (x * x + y * y).squareRoot(); if r > 1 { return .zero }
            let m = abs(x) + abs(y), sq = max(abs(x), abs(y)); var k: Float = 0
            if abs(r - 0.93) < 0.04 || abs(r - 0.78) < 0.02 { k = 1 }
            if q.z < 0.5 { if abs(m - 0.7) < 0.05 { k = 1 } } else { if abs(m - 0.74) < 0.045 || abs(sq - 0.53) < 0.035 { k = 1 }; if q.z > 1.5, abs(r - 0.3) < 0.035 || (min(abs(x), abs(y)) < 0.03 && r > 0.3 && r < 0.74) { k = 1 } }
            a *= max(k, (1 - r) * 0.3)
        case 11: // limbă de foc: x lateral, y în sus
            let s = vn(q.x * 3 + q.z, q.y * 2.4 - t * 3.4) * 0.6 + vn(q.x * 7 + q.z, q.y * 5 - t * 6) * 0.4, w = (1 - q.y) * (0.55 + 0.45 * ss(0, 0.15, q.y)), k = ss(0.05, 0.4, s + 0.35 - abs(q.x) / max(0.05, w) * 0.55 - q.y * 0.55) * ss(0, 0.16, q.y + 0.10 * (1 - abs(q.x)))
            a *= k; col = mix(col, F3(1.4, 1.05, 0.45), ss(0.55, 1, k * (1 - q.y) * (1.25 - abs(q.x))))
        case 12: // scut: hexagoane pe o cupolă, x lateral, y în sus
            let r = (q.x * q.x + q.y * q.y).squareRoot(); if r > 1 { return .zero }
            let hx = abs(fract(q.x * 3.2 + t * 0.1) - 0.5), hy = abs(fract(q.y * 3.2 + (fract(q.x * 1.6) > 0.5 ? 0.5 : 0)) - 0.5), line: Float = max(hx, hy) > 0.44 ? 0.55 : 0
            a *= min(1, r * r * r * 0.9 + line * (0.4 + 0.6 * r))
        default: break
        }
        return F4(col.x, col.y, col.z, min(1, a))
    }
    /// 0 = pericol (roșu), 1 = efectul eroului (albastru), 2 = inofensiv sau de mediu (galben).
    @inline(__always) static func F2style(_ c: F4) -> Int { c.z > c.x ? 1 : c.y > 0.45 ? 2 : 0 }
    /// Inelul comun cercurilor și conurilor. Pericolul are colți spre interior și hașură; prietenul are puncte și linii netede.
    static func ring(_ r: Float, _ an: Float, _ R: Float, _ k: Float, _ style: Int, _ t: Float) -> (a: Float, hot: Float) {
        let d = (1 - r) * R, turns = max(6, (R * 7).rounded())
        var a: Float = 0.10, hot: Float = 0
        if r < k { a = style == 0 ? 0.3 + 0.24 * (fract(r * R * 1.6 - t * 1.1 + an * turns / 6.2832 / 2) < 0.4 ? 1 : 0) : 0.2 + 0.08 * r }
        let seg = fract((an + (style == 1 ? t * 0.35 : 0)) / 6.2832 * turns)
        switch style {
        case 0: // colți spre centru
            let tooth = 1 - abs(seg - 0.5) * 2; if d < 0.09 + 0.24 * tooth, d > 0.09 { a = max(a, 0.8) }; if d < 0.075 { a = 1 }
        case 1: // inel dublu cu puncte
            if d < 0.05 { a = 1 } else if d > 0.24, d < 0.275 { a = max(a, 0.75) } else { let y = (d - 0.145) / 0.05, x = (seg - 0.5) * 6.2832 * r * R / turns / 0.05; if x * x + y * y < 1 { a = 0.95 } }
        default: if d < 0.07, seg < 0.6 { a = 0.95 }
        }
        if k > 0.02, k < 0.995, abs(r - k) * R < 0.045 { a = 1; hot = 0.85 }
        return (a, hot)
    }
}
