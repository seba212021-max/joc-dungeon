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
    public init(width: Int, height: Int) { w = width; h = height; color = Array(repeating: .zero, count: w * h); depth = Array(repeating: 1, count: w * h) }

    enum Cull { case none, back, front }
    /// Triunghi cu interpolare corectă în perspectivă; `f` primește ponderile celor trei vârfuri.
    @inline(__always) private mutating func tri(_ v0: F4, _ v1: F4, _ v2: F4, cull: Cull, write: Bool, _ f: (Float, Float, Float, F4) -> F4?) {
        if v0.w < 0.05 || v1.w < 0.05 || v2.w < 0.05 { return }
        func s(_ p: F4) -> F3 { F3((p.x / p.w * 0.5 + 0.5) * Float(w), (0.5 - p.y / p.w * 0.5) * Float(h), p.z / p.w) }
        let a = s(v0), b = s(v1), c = s(v2), area = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
        if abs(area) < 1e-6 || (cull == .back && area > 0) || (cull == .front && area < 0) { return }
        let x0 = max(0, Int(min(a.x, b.x, c.x))), x1 = min(w - 1, Int(max(a.x, b.x, c.x))), y0 = max(0, Int(min(a.y, b.y, c.y))), y1 = min(h - 1, Int(max(a.y, b.y, c.y)))
        if x0 > x1 || y0 > y1 || max(a.x, b.x, c.x) < 0 || max(a.y, b.y, c.y) < 0 { return }
        let iw = F3(1 / v0.w, 1 / v1.w, 1 / v2.w), ia = 1 / area
        for y in y0...y1 { for x in x0...x1 {
            let px = Float(x) + 0.5, py = Float(y) + 0.5
            let e0 = ((b.x - px) * (c.y - py) - (b.y - py) * (c.x - px)) * ia, e1 = ((c.x - px) * (a.y - py) - (c.y - py) * (a.x - px)) * ia, e2 = 1 - e0 - e1
            if e0 < 0 || e1 < 0 || e2 < 0 { continue }
            let z = a.z * e0 + b.z * e1 + c.z * e2, i = y * w + x
            if z > depth[i] || z < 0 { continue }
            var k = F3(e0, e1, e2) * iw; k /= k.x + k.y + k.z
            guard let o = f(k.x, k.y, k.z, color[i]) else { continue }
            color[i] = o; if write { depth[i] = z }
        } }
    }

    /// Ce se scrie pentru fiecare pixel: culoarea luminată sau, pentru lumina vie a ceasului, relieful și locul din lume.
    enum Pass { case color, relief, place }
    private mutating func mesh(_ m: Mesh, _ inst: Instance, _ u: Uniforms, _ lights: [PointLight], shadow: ShadowMap?, pass: Pass = .color) {
        let t = inst.m, nn = faceNormals.map { normalize(t.rotate($0)) }, tx = Shade.tangent.map { normalize(t.rotate($0)) }, ty = Shade.bitangent.map { normalize(t.rotate($0)) }
        var pos: [F3] = [], clip: [F4] = []; pos.reserveCapacity(m.vertices.count); clip.reserveCapacity(m.vertices.count)
        for v in m.vertices { var p = t.apply(F3(v.x, v.y, v.z)); if v.la > 0 { p.x += sin(u.eye.w * 1.7 + p.x + p.z) * Float(v.la) / 255 * 0.09 }; pos.append(p); clip.append(u.viewProj * F4(p.x, p.y, p.z, 1)) }
        let sun: (F3) -> Float = { p in shadow?.lit(p, u) ?? 1 }
        for i in stride(from: 0, to: m.indices.count, by: 3) {
            let ia = Int(m.indices[i]), ib = Int(m.indices[i + 1]), ic = Int(m.indices[i + 2]), a = m.vertices[ia], b = m.vertices[ib], c = m.vertices[ic]
            let r = Float(a.r) / 255, g = Float(a.g) / 255, bl = Float(a.b) / 255, ni = Int(a.normal)
            var s = Shade.In(pos: .zero, normal: ni, n: nn[ni], tx: tx[ni], ty: ty[ni], albedo: F3(r * r, g * g, bl * bl), baked: .zero, uv: (0, 0), ao: 1, emissive: Float(a.emissive) / 255, layer: Int(a.layer), second: Int(a.w), blend: 0, shore: 0, local: .zero)
            let la = F3(a.x, a.y, a.z), lb = F3(b.x, b.y, b.z), lc = F3(c.x, c.y, c.z)
            let ba = F3(Float(a.lr), Float(a.lg), Float(a.lb)) / 127.5, bb = F3(Float(b.lr), Float(b.lg), Float(b.lb)) / 127.5, bc = F3(Float(c.lr), Float(c.lg), Float(c.lb)) / 127.5
            tri(clip[ia], clip[ib], clip[ic], cull: .back, write: true) { x, y, z, _ in
                func l(_ p: UInt8, _ q: UInt8, _ r: UInt8) -> Float { (Float(p) * x + Float(q) * y + Float(r) * z) / 255 }
                s.local = la * x + lb * y + lc * z
                if Shade.dissolved(s.local, inst.fx.y) { return nil }
                s.pos = pos[ia] * x + pos[ib] * y + pos[ic] * z; s.baked = ba * x + bb * y + bc * z
                s.uv = (min(0.9999, l(a.u, b.u, c.u)), min(0.9999, l(a.v, b.v, c.v))); s.ao = l(a.ao, b.ao, c.ao); s.blend = l(a.a, b.a, c.a); s.shore = l(a.pad, b.pad, c.pad)
                if pass == .place { return F4(s.pos.x, s.pos.y, s.pos.z, 1) }
                if pass == .relief { return Shade.relief(s, inst: inst) }
                let o = Shade.surface(s, inst: inst, u: u, lights: lights, sun: sun)
                return F4(o.x, o.y, o.z, 1)
            }
        }
    }
    /// Conturul: fețele din spate, împinse în afară.
    private mutating func outline(_ m: Mesh, _ inst: Instance, _ u: Uniforms, width k: Float) {
        let nn = faceNormals.map { normalize(inst.m.rotate($0)) }, c = F4(inst.tint.x, inst.tint.y, inst.tint.z, 1)
        let clip = m.vertices.map { v -> F4 in let p = inst.m.apply(F3(v.x, v.y, v.z)) + nn[Int(v.normal)] * k; return u.viewProj * F4(p.x, p.y, p.z, 1) }
        for i in stride(from: 0, to: m.indices.count, by: 3) { tri(clip[Int(m.indices[i])], clip[Int(m.indices[i + 1])], clip[Int(m.indices[i + 2])], cull: .front, write: true) { _, _, _, _ in c } }
    }

    struct ShadowMap {
        var size: Int, d: [Float]
        func lit(_ p: F3, _ u: Uniforms) -> Float {
            let q = u.shadow * F4(p.x, p.y, p.z, 1), x = Int((q.x * 0.5 + 0.5) * Float(size)), y = Int((0.5 - q.y * 0.5) * Float(size))
            if x < 2 || y < 2 || x >= size - 2 || y >= size - 2 { return 1 }
            var s: Float = 0; for j in -2...2 { for i in -2...2 { s += d[(y + j) * size + x + i] + 0.0012 < q.z ? 0 : 1 } }
            return s / 25
        }
    }
    /// Cadru complet: umbre, lume, instanțe, efecte, bloom, tonuri.
    public static func render(_ f: RenderFrame, chunks: [WorldChunk], width: Int, height: Int, transparent: Bool = false, outline: Float = 0.022, shadowSize: Int = 1024, lib: ModelLibrary = .shared) -> Bitmap {
        var shadow: ShadowMap?
        if f.uniforms.params.x > 0 {
            let S = shadowSize; var r = SoftwareRenderer(width: S, height: S); let vp = f.uniforms.shadow
            func solid(_ m: Mesh, _ t: Affine) { let o = m.vertices.map { v -> F4 in let p = t.apply(F3(v.x, v.y, v.z)); return vp * F4(p.x, p.y, p.z, 1) }; for i in stride(from: 0, to: m.indices.count, by: 3) { r.tri(o[Int(m.indices[i])], o[Int(m.indices[i + 1])], o[Int(m.indices[i + 2])], cull: .none, write: true) { _, _, _, _ in .zero } } }
            for c in f.chunks { solid(chunks[c].mesh, .identity) }
            for b in f.batches where b.castsShadow { for i in b.instances { solid(lib.meshes[b.mesh], i.m) } }
            shadow = ShadowMap(size: S, d: r.depth)
        }
        var r = SoftwareRenderer(width: width, height: height)
        let bg = F4(f.uniforms.abyss.x, f.uniforms.abyss.y, f.uniforms.abyss.z, transparent ? 0 : 1)
        r.color = Array(repeating: transparent ? .zero : bg, count: width * height)
        let none = Instance(.identity)
        for c in f.chunks { r.mesh(chunks[c].mesh, none, f.uniforms, f.lights, shadow: shadow) }
        for b in f.outlines { for i in b.instances { r.outline(lib.meshes[b.mesh], i, f.uniforms, width: outline * max(0.5, i.fx.x)) } }
        for b in f.batches { for i in b.instances { r.mesh(lib.meshes[b.mesh], i, f.uniforms, f.lights, shadow: shadow) } }
        let time = f.uniforms.eye.w
        for (list, additive) in [(f.blended, false), (f.additive, true)] where list.count > 2 {
            for i in stride(from: 0, to: list.count - 2, by: 3) {
                let a = list[i], b = list[i + 1], c = list[i + 2], kind = Int(a.p.w)
                func o(_ v: FXVertex) -> F4 { f.uniforms.viewProj * F4(v.p.x, v.p.y, v.p.z, 1) }
                r.tri(o(a), o(b), o(c), cull: .none, write: false) { x, y, z, d in
                    let k1 = a.c * x + b.c * y, k2 = a.uv * x + b.uv * y, s = Shade.fx(k1 + c.c * z, k2 + c.uv * z, kind: kind, time: time)
                    if s.w <= 0.003 { return nil }
                    return additive ? d + F4(s.x * s.w * 1.5, s.y * s.w * 1.5, s.z * s.w * 1.5, 0) : F4(d.x + (s.x - d.x) * s.w, d.y + (s.y - d.y) * s.w, d.z + (s.z - d.z) * s.w, max(d.w, s.w))
                }
            }
        }
        if f.uniforms.params.z > 0 { r.bloom() }
        return r.finish(f.uniforms)
    }
    /// Aceleași triunghiuri, dar cu relieful sau locul din lume în loc de culoare.
    static func buffer(_ f: RenderFrame, chunks: [WorldChunk], width: Int, height: Int, pass: Pass, lib: ModelLibrary = .shared) -> [F4] {
        var r = SoftwareRenderer(width: width, height: height)
        for c in f.chunks { r.mesh(chunks[c].mesh, Instance(.identity), f.uniforms, [], shadow: nil, pass: pass) }
        for b in f.batches { for i in b.instances { r.mesh(lib.meshes[b.mesh], i, f.uniforms, [], shadow: nil, pass: pass) } }
        return r.color
    }
    /// Cât din fiecare pixel e acoperit de umbra instanțelor pe podea, cu soarele în direcția `sun`.
    static func cast(_ l: [Instance], _ ids: [Int], _ vp: Mat4, sun: F3, width: Int, height: Int, lib: ModelLibrary = .shared) -> [Float] {
        var r = SoftwareRenderer(width: width, height: height)
        for (i, id) in zip(l, ids) {
            let m = lib.meshes[id], o = m.vertices.map { v -> F4 in var p = i.m.apply(F3(v.x, v.y, v.z)); let h = max(0, p.y); p -= sun * (h / sun.y); return vp * F4(p.x, 0, p.z, 1) }
            for k in stride(from: 0, to: m.indices.count, by: 3) { r.tri(o[Int(m.indices[k])], o[Int(m.indices[k + 1])], o[Int(m.indices[k + 2])], cull: .none, write: false) { _, _, _, _ in F4(1, 1, 1, 1) } }
        }
        return r.color.map(\.x)
    }
    private mutating func bloom() {
        let s = 4, bw = w / s, bh = h / s
        var b = Array(repeating: F3.zero, count: bw * bh)
        for y in 0..<bh { for x in 0..<bw { var c = F3.zero; for j in 0..<s { for i in 0..<s { let q = color[(y * s + j) * w + x * s + i]; let v = pointwiseMin(F3(q.x, q.y, q.z), F3(repeating: 3)), l = max(v.x, v.y, v.z); c += v * (max(0, l - 1) / max(l, 0.01)) } }; b[y * bw + x] = c / Float(s * s) } }
        for _ in 0..<2 { for (dx, dy) in [(1, 0), (0, 1)] { var t = b; for y in 0..<bh { for x in 0..<bw { var c = F3.zero; for (k, g) in [(-4, 0.05), (-3, 0.09), (-2, 0.12), (-1, 0.15), (0, 0.18), (1, 0.15), (2, 0.12), (3, 0.09), (4, 0.05)] as [(Int, Float)] { let xx = min(bw - 1, max(0, x + dx * k)), yy = min(bh - 1, max(0, y + dy * k)); c += b[yy * bw + xx] * g }; t[y * bw + x] = c } }; b = t } }
        for y in 0..<h { for x in 0..<w { let c = b[min(bh - 1, y / s) * bw + min(bw - 1, x / s)] * 0.55; color[y * w + x] += F4(c.x, c.y, c.z, 0) } }
    }
    /// Tonuri și gradare: umbrele trag spre culoarea zonei, luminile spre soare.
    private func finish(_ u: Uniforms) -> Bitmap {
        var o = Bitmap(w, h)
        for i in 0..<(w * h) {
            let q = color[i]; var c = F3(q.x, q.y, q.z) * u.params.y
            c = (c * (c * 2.51 + F3(repeating: 0.03))) / (c * (c * 2.43 + F3(repeating: 0.59)) + F3(repeating: 0.14))
            let l = dot(c, F3(0.3, 0.59, 0.11)); c = mix(F3(repeating: l), c, u.params.w)
            c *= mix(Shade.xyz(u.shade), Shade.xyz(u.glow), smooth(0.03, 0.5, l))
            for k in 0..<3 { o.data[i * 4 + k] = byte(max(0, c[k]).squareRoot()) }
            o.data[i * 4 + 3] = byte(q.w)
        }
        return o
    }
}
