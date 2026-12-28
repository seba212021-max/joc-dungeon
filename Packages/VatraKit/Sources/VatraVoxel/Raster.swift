import Foundation
import VatraCore

/// Imagine RGBA pe 8 biți.
public struct Bitmap: Sendable {
    public var width: Int, height: Int, data: [UInt8]
    public init(_ w: Int, _ h: Int) { width = w; height = h; data = Array(repeating: 0, count: w * h * 4) }
}

/// Rasterizor software cu aceleași formule ca shaderul Metal. Folosit pentru iconițe, sprite-urile ceasului și previzualizări.
public struct SoftwareRenderer {
    let w: Int, h: Int
    var color: [F4], depth: [Float]
    static let tex: [[Float]] = Textures.all.map { $0.map { Float($0) / 255 } }
    public init(width: Int, height: Int) { w = width; h = height; color = Array(repeating: .zero, count: w * h); depth = Array(repeating: 1, count: w * h) }

    struct Out { var p: F4, a: (F4, F4, F4) } // poziție clip + 12 atribute
    /// Triunghi cu interpolare corectă în perspectivă; `f` primește atributele și întoarce culoarea.
    private mutating func tri(_ v: (Out, Out, Out), cull: Bool, write: Bool, _ blend: (F4, F4) -> F4, _ f: (F4, F4, F4) -> F4?) {
        if v.0.p.w < 0.05 || v.1.p.w < 0.05 || v.2.p.w < 0.05 { return }
        func s(_ p: F4) -> F3 { F3((p.x / p.w * 0.5 + 0.5) * Float(w), (0.5 - p.y / p.w * 0.5) * Float(h), p.z / p.w) }
        let a = s(v.0.p), b = s(v.1.p), c = s(v.2.p)
        let area = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
        if abs(area) < 1e-6 || (cull && area > 0) { return }
        let x0 = max(0, Int(min(a.x, b.x, c.x))), x1 = min(w - 1, Int(max(a.x, b.x, c.x))), y0 = max(0, Int(min(a.y, b.y, c.y))), y1 = min(h - 1, Int(max(a.y, b.y, c.y)))
        if x0 > x1 || y0 > y1 { return }
        let iw = F3(1 / v.0.p.w, 1 / v.1.p.w, 1 / v.2.p.w)
        for y in y0...y1 { for x in x0...x1 {
            let px = Float(x) + 0.5, py = Float(y) + 0.5
            let e0 = ((b.x - px) * (c.y - py) - (b.y - py) * (c.x - px)) / area, e1 = ((c.x - px) * (a.y - py) - (c.y - py) * (a.x - px)) / area, e2 = 1 - e0 - e1
            if e0 < 0 || e1 < 0 || e2 < 0 { continue }
            let z = a.z * e0 + b.z * e1 + c.z * e2, i = y * w + x
            if z > depth[i] || z < 0 { continue }
            var k = F3(e0, e1, e2) * iw; k /= k.x + k.y + k.z
            func ip(_ p: F4, _ q: F4, _ r: F4) -> F4 { let s = p * k.x + q * k.y; return s + r * k.z }
            guard let o = f(ip(v.0.a.0, v.1.a.0, v.2.a.0), ip(v.0.a.1, v.1.a.1, v.2.a.1), v.0.a.2) else { continue }
            color[i] = blend(color[i], o); if write { depth[i] = z }
        } }
    }

    private mutating func mesh(_ m: Mesh, _ t: Affine, _ inst: Instance, _ u: Uniforms, _ lights: [PointLight], shadow: ShadowMap?) {
        let vp = u.viewProj
        let nn = faceNormals.map { normalize(t.rotate($0)) }
        var out: [Out] = []; out.reserveCapacity(m.vertices.count)
        for v in m.vertices {
            let p = t.apply(F3(v.x, v.y, v.z)), r = Float(v.r) / 255, g = Float(v.g) / 255, b = Float(v.b) / 255
            out.append(Out(p: vp * F4(p.x, p.y, p.z, 1), a: (F4(p.x, p.y, p.z, Float(v.ao) / 255), F4(Float(v.lr) / 127.5, Float(v.lg) / 127.5, Float(v.lb) / 127.5, Float(v.u) / 255 * 16 + Float(Int(v.v)) * 1000), F4(r * r, g * g, b * b, Float(Int(v.normal) + Int(v.layer) * 8) + Float(v.emissive) / 256))))
        }
        // coordonatele de textură se interpolează separat
        for i in stride(from: 0, to: m.indices.count, by: 3) {
            let ids = (Int(m.indices[i]), Int(m.indices[i + 1]), Int(m.indices[i + 2]))
            var a = out[ids.0], b = out[ids.1], c = out[ids.2]
            let va = m.vertices[ids.0], vb = m.vertices[ids.1], vc = m.vertices[ids.2]
            a.a.1.w = Float(va.u) / 255; b.a.1.w = Float(vb.u) / 255; c.a.1.w = Float(vc.u) / 255
            let code = a.a.2.w, ni = Int(code) % 8, layer = Int(code) / 8, em = code - Float(Int(code)), alb = F3(a.a.2.x, a.a.2.y, a.a.2.z), n = nn[ni]
            // v se reconstruiește din geometrie: folosim baricentricele prin AO nu e posibil, deci îl punem în locul alfa al luminii
            let vv = (Float(va.v) / 255, Float(vb.v) / 255, Float(vc.v) / 255)
            let la = F3(a.a.1.x, a.a.1.y, a.a.1.z), lb = F3(b.a.1.x, b.a.1.y, b.a.1.z), lc = F3(c.a.1.x, c.a.1.y, c.a.1.z)
            // împachetăm: a.1 = (u, v, lumR, lumG); lumina albastră merge separat, aproximată din medie
            let ab = (la.z + lb.z + lc.z) / 3
            a.a.1 = F4(a.a.1.w, vv.0, la.x, la.y); b.a.1 = F4(b.a.1.w, vv.1, lb.x, lb.y); c.a.1 = F4(c.a.1.w, vv.2, lc.x, lc.y)
            tri((a, b, c), cull: true, write: true, { $1 }) { p, q, _ in
                let tx = min(15, max(0, Int(q.x * 16))), ty = min(15, max(0, Int(q.y * 16)))
                var texel = Self.tex[layer][ty * 16 + tx]
                let pos = F3(p.x, p.y, p.z)
                if layer == Int(Layer.liquid.rawValue) || layer == Int(Layer.lava.rawValue) { let k = hash(Int(pos.x * 8), Int(pos.z * 8), Int(u.eye.w * 2)); texel = texel * 0.8 + 0.25 * k }
                let c = Self.shade(albedo: alb * (texel * 1.25), n: n, pos: pos, ao: p.w, baked: F3(q.z, q.w, ab), emissive: em, inst: inst, u: u, lights: lights, shadow: shadow)
                return F4(c.x, c.y, c.z, 1)
            }
        }
    }
    @inline(__always) private static func shade(albedo a0: F3, n: F3, pos: F3, ao: Float, baked: F3, emissive em: Float, inst: Instance, u: Uniforms, lights: [PointLight], shadow: ShadowMap?) -> F3 {
        let tint = F3(inst.tint.x, inst.tint.y, inst.tint.z), a = a0 * tint, e = min(1, max(0, em + inst.tint.w))
        let sun = F3(u.sun.x, u.sun.y, u.sun.z), eye = F3(u.eye.x, u.eye.y, u.eye.z)
        let nl = max(0, dot(n, sun)), sh = nl > 0 ? (shadow?.lit(pos + n * 0.04, u) ?? 1) : 1
        var l = mix(F3(u.ground.x, u.ground.y, u.ground.z), F3(u.sky.x, u.sky.y, u.sky.z), n.y * 0.5 + 0.5) * (0.85 * ao)
        l += F3(u.sunColor.x, u.sunColor.y, u.sunColor.z) * (u.sun.w * nl * sh * (0.4 + 0.6 * ao))
        l += baked * (0.5 + 0.5 * ao)
        for q in lights { let d = F3(q.p.x, q.p.y, q.p.z) - pos, len = length(d); if len < q.p.w { let k = 1 - len / q.p.w; l += F3(q.c.x, q.c.y, q.c.z) * (k * k * (0.3 + 0.7 * max(0, dot(n, d / max(len, 0.01))))) } }
        var c = mix(a * l, a * 1.55 + F3(repeating: 0.02), e)
        let v = normalize(eye - pos), rim = pow(1 - max(0, dot(n, v)), 3) * inst.fx.z
        c += (tint * 0.5 + F3(repeating: 0.2)) * rim * 0.45
        c = mix(c, F3(1.3, 1.25, 1.15), inst.fx.x)
        // ceață: adâncime sub podea + distanță față de erou
        let fd = length(F3(pos.x - u.focus.x, 0, pos.z - u.focus.z)), f = min(1, smooth(9, 19, fd) * u.fog.w + smooth(0, -2.6, pos.y))
        return mix(c, F3(u.fog.x, u.fog.y, u.fog.z), f)
    }
    public static func fxShade(_ c: F4, _ uv: F4, kind: Int) -> F4 {
        var a = c.w
        switch kind {
        case 1: let r = (uv.x * uv.x + uv.y * uv.y).squareRoot(); if r > 1 { return .zero }; a *= uv.z > 0 ? min(1, (1 - r) * 8) : (1 - r) * (1 - r) * 1.6 + (1 - r) * 0.3
        case 2: let k = 1 - abs(uv.y); a *= k * k * (3 - 2 * k)
        case 3: let b = max(uv.x, abs(uv.y)); a *= b > 0.94 ? 1 : uv.x < uv.z ? 0.5 : 0.2
        default: break
        }
        return F4(c.x, c.y, c.z, min(1, a))
    }

    struct ShadowMap {
        var size: Int, d: [Float]
        func lit(_ p: F3, _ u: Uniforms) -> Float {
            let q = u.shadow * F4(p.x, p.y, p.z, 1), x = Int((q.x * 0.5 + 0.5) * Float(size)), y = Int((0.5 - q.y * 0.5) * Float(size))
            if x < 1 || y < 1 || x >= size - 1 || y >= size - 1 { return 1 }
            var s: Float = 0; for j in -1...1 { for i in -1...1 { s += d[(y + j) * size + x + i] + 0.0012 < q.z ? 0 : 1 } }
            return s / 9
        }
    }
    /// Cadru complet: umbre, lume, instanțe, efecte, bloom, tonuri.
    public static func render(_ f: RenderFrame, chunks: [WorldChunk], width: Int, height: Int, transparent: Bool = false, lib: ModelLibrary = .shared) -> Bitmap {
        var shadow: ShadowMap?
        if f.uniforms.params.x > 0 {
            var r = SoftwareRenderer(width: 1024, height: 1024); var u = f.uniforms; u.viewProj = u.shadow
            func solid(_ m: Mesh, _ t: Affine) { var o: [Out] = []; for v in m.vertices { let p = t.apply(F3(v.x, v.y, v.z)); o.append(Out(p: u.viewProj * F4(p.x, p.y, p.z, 1), a: (.zero, .zero, .zero))) }; for i in stride(from: 0, to: m.indices.count, by: 3) { r.tri((o[Int(m.indices[i])], o[Int(m.indices[i + 1])], o[Int(m.indices[i + 2])]), cull: false, write: true, { $1 }) { _, _, _ in .zero } } }
            for c in f.chunks { solid(chunks[c].mesh, .identity) }
            for b in f.batches where b.castsShadow { for i in b.instances { solid(lib.meshes[b.mesh], i.m) } }
            shadow = ShadowMap(size: 1024, d: r.depth)
        }
        var r = SoftwareRenderer(width: width, height: height)
        let fog = F4(f.uniforms.fog.x, f.uniforms.fog.y, f.uniforms.fog.z, transparent ? 0 : 1)
        r.color = Array(repeating: fog, count: width * height)
        let none = Instance(.identity)
        for c in f.chunks { r.mesh(chunks[c].mesh, .identity, none, f.uniforms, f.lights, shadow: shadow) }
        for b in f.batches { for i in b.instances { r.mesh(lib.meshes[b.mesh], i.m, i, f.uniforms, f.lights, shadow: shadow) } }
        for (list, additive) in [(f.blended, false), (f.additive, true)] {
            for i in stride(from: 0, to: list.count - 2, by: 3) {
                func o(_ v: FXVertex) -> Out { Out(p: f.uniforms.viewProj * F4(v.p.x, v.p.y, v.p.z, 1), a: (v.c, v.uv, .zero)) }
                let kind = Int(list[i].p.w)
                r.tri((o(list[i]), o(list[i + 1]), o(list[i + 2])), cull: false, write: false, { d, s in additive ? d + F4(s.x * s.w * 1.5, s.y * s.w * 1.5, s.z * s.w * 1.5, 0) : F4(d.x + (s.x - d.x) * s.w, d.y + (s.y - d.y) * s.w, d.z + (s.z - d.z) * s.w, max(d.w, s.w)) }) { c, uv, _ in let q = fxShade(c, uv, kind: kind); return q.w > 0.003 ? q : nil }
            }
        }
        if f.uniforms.params.z > 0 { r.bloom() }
        return r.finish(f.uniforms)
    }
    private mutating func bloom() {
        let s = 4, bw = w / s, bh = h / s
        var b = Array(repeating: F3.zero, count: bw * bh)
        for y in 0..<bh { for x in 0..<bw { var c = F3.zero; for j in 0..<s { for i in 0..<s { let q = color[(y * s + j) * w + x * s + i]; let v = F3(q.x, q.y, q.z), l = max(v.x, v.y, v.z); c += v * (max(0, l - 0.85) / max(l, 0.01)) } }; b[y * bw + x] = c / Float(s * s) } }
        for _ in 0..<2 { for (dx, dy) in [(1, 0), (0, 1)] { var t = b; for y in 0..<bh { for x in 0..<bw { var c = F3.zero; for (k, g) in [(-4, 0.05), (-3, 0.09), (-2, 0.12), (-1, 0.15), (0, 0.18), (1, 0.15), (2, 0.12), (3, 0.09), (4, 0.05)] as [(Int, Float)] { let xx = min(bw - 1, max(0, x + dx * k)), yy = min(bh - 1, max(0, y + dy * k)); c += b[yy * bw + xx] * g }; t[y * bw + x] = c } }; b = t } }
        for y in 0..<h { for x in 0..<w { let c = b[min(bh - 1, y / s) * bw + min(bw - 1, x / s)] * 0.8; color[y * w + x] += F4(c.x, c.y, c.z, 0) } }
    }
    private func finish(_ u: Uniforms) -> Bitmap {
        var o = Bitmap(w, h)
        for i in 0..<(w * h) {
            let q = color[i]; var c = F3(q.x, q.y, q.z) * u.params.y
            c = (c * (c * 2.51 + F3(repeating: 0.03))) / (c * (c * 2.43 + F3(repeating: 0.59)) + F3(repeating: 0.14))
            let l = dot(c, F3(0.3, 0.59, 0.11)); c = mix(F3(repeating: l), c, u.params.w)
            for k in 0..<3 { o.data[i * 4 + k] = byte(max(0, c[k]).squareRoot()) }
            o.data[i * 4 + 3] = byte(q.w)
        }
        return o
    }
}
