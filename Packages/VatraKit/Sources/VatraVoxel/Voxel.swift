import Foundation

/// Vârf de 28 de octeți, identic pentru lume și personaje.
public struct Vertex: Sendable {
    public var x: Float, y: Float, z: Float
    public var normal: UInt8, layer: UInt8, emissive: UInt8, ao: UInt8
    public var r: UInt8, g: UInt8, b: UInt8, a: UInt8 = 0 // a = cât din al doilea material se vede
    public var lr: UInt8 = 0, lg: UInt8 = 0, lb: UInt8 = 0, la: UInt8 = 0 // lumină statică pre-calculată; la = legănare
    public var u: UInt8, v: UInt8, w: UInt8 = 0, pad: UInt8 = 0 // w = felia celui de-al doilea material, pad = apropierea malului
}
public let faceNormals: [F3] = [F3(1, 0, 0), F3(-1, 0, 0), F3(0, 1, 0), F3(0, -1, 0), F3(0, 0, 1), F3(0, 0, -1)]
func byte(_ f: Float) -> UInt8 { UInt8(min(max(f, 0), 1) * 255) }

public struct Mesh: Sendable {
    public var vertices: [Vertex] = [], indices: [UInt32] = []
    public var lo = F3(repeating: .infinity), hi = F3(repeating: -.infinity)
    public init() {}
    /// Patru colțuri în ordine trigonometrică.
    public mutating func quad(_ p: [F3], normal: Int, color: F3, layer: Layer = .plain, variant: Int = 0, emissive: Float = 0, ao: [Float] = [1, 1, 1, 1], uv: [(Float, Float)] = [(0, 0), (1, 0), (1, 1), (0, 1)], light: [F3]? = nil, second: UInt8 = 0, blend: [Float]? = nil, shore: [Float]? = nil, sway: [Float]? = nil) {
        let slice = layer.slice(variant)
        let b = UInt32(vertices.count)
        for k in 0..<4 {
            let l = light?[k] ?? .zero
            vertices.append(Vertex(x: p[k].x, y: p[k].y, z: p[k].z, normal: UInt8(normal), layer: slice, emissive: byte(emissive), ao: byte(ao[k]), r: byte(color.x.squareRoot()), g: byte(color.y.squareRoot()), b: byte(color.z.squareRoot()), a: byte(blend?[k] ?? 0), lr: byte(l.x / 2), lg: byte(l.y / 2), lb: byte(l.z / 2), la: byte(sway?[k] ?? 0), u: byte(uv[k].0), v: byte(uv[k].1), w: second, pad: byte(shore?[k] ?? 0)))
            lo = pointwiseMin(lo, p[k]); hi = pointwiseMax(hi, p[k])
        }
        // diagonala se alege după AO, ca umbrirea să fie simetrică
        if ao[0] + ao[2] > ao[1] + ao[3] { indices += [b, b + 1, b + 2, b, b + 2, b + 3] } else { indices += [b + 1, b + 2, b + 3, b + 1, b + 3, b] }
    }
    /// Cutie cu fețe opționale (bit pe fiecare normală).
    public mutating func box(_ a: F3, _ c: F3, color: F3, top: F3? = nil, layer: Layer = .plain, topLayer: Layer? = nil, variant: Int = 0, emissive: Float = 0, faces: Int = 63, shade: Float = 1, light: ((F3, F3) -> F3)? = nil, bottomAO: Float = 1, sway: ((F3) -> Float)? = nil) {
        for f in 0..<6 where faces & (1 << f) != 0 {
            let p = Self.corners(a, c, f)
            let ao: [Float] = p.map { ($0.y <= a.y + 0.001 && f != 2 ? bottomAO : 1) * shade }
            quad(p, normal: f, color: f == 2 ? (top ?? color) : color, layer: f == 2 ? (topLayer ?? layer) : layer, variant: variant, emissive: emissive, ao: ao, uv: Self.fit(a, c, f), light: light.map { l in p.map { l($0, faceNormals[f]) } }, sway: sway.map { w in p.map(w) })
        }
    }
    /// Coordonate de textură la scara lumii (32 de pixeli pe unitate), decalate după poziție ca piesele alăturate să nu se repete.
    static func fit(_ a: F3, _ c: F3, _ f: Int) -> [(Float, Float)] {
        let e = c - a, (w, h) = f < 2 ? (e.z, e.y) : f < 4 ? (e.x, e.z) : (e.x, e.y), w1 = min(1, max(w, 1 / 32)), h1 = min(1, max(h, 1 / 32))
        let k = (a.x * 1.7 + a.z * 2.3 + a.y * 0.9) * 32, o = (abs(k).rounded(.down) / 32).truncatingRemainder(dividingBy: 1), u0 = o * (1 - w1), v0 = (o * 7).truncatingRemainder(dividingBy: 1) * (1 - h1)
        return [(u0, v0), (u0 + w1, v0), (u0 + w1, v0 + h1), (u0, v0 + h1)]
    }
    static func corners(_ a: F3, _ c: F3, _ f: Int) -> [F3] {
        switch f {
        case 0: [F3(c.x, a.y, c.z), F3(c.x, a.y, a.z), F3(c.x, c.y, a.z), F3(c.x, c.y, c.z)]
        case 1: [F3(a.x, a.y, a.z), F3(a.x, a.y, c.z), F3(a.x, c.y, c.z), F3(a.x, c.y, a.z)]
        case 2: [F3(a.x, c.y, c.z), F3(c.x, c.y, c.z), F3(c.x, c.y, a.z), F3(a.x, c.y, a.z)]
        case 3: [F3(a.x, a.y, a.z), F3(c.x, a.y, a.z), F3(c.x, a.y, c.z), F3(a.x, a.y, c.z)]
        case 4: [F3(a.x, a.y, c.z), F3(c.x, a.y, c.z), F3(c.x, c.y, c.z), F3(a.x, c.y, c.z)]
        default: [F3(c.x, a.y, a.z), F3(a.x, a.y, a.z), F3(a.x, c.y, a.z), F3(c.x, c.y, a.z)]
        }
    }
}

/// Un voxel: culoare hex + strălucire.
public struct Vox: Sendable, Equatable {
    var c: UInt32, e: Float = 0, m = Layer.plain
    init(_ c: UInt32, _ e: Float = 0, _ m: Layer = .plain) { self.c = c; self.e = e; self.m = e >= 0.8 && m == .plain ? .ember : m }
    static func metal(_ c: UInt32) -> Vox { Vox(c, 0, .metal) }
    static func bronze(_ c: UInt32 = 0xD99A48) -> Vox { Vox(c, 0, .bronze) }
    static func cloth(_ c: UInt32) -> Vox { Vox(c, 0, .cloth) }
    static func leather(_ c: UInt32) -> Vox { Vox(c, 0, .leather) }
    static func skin(_ c: UInt32) -> Vox { Vox(c, 0, .skin) }
    static func bark(_ c: UInt32) -> Vox { Vox(c, 0, .bark) }
}

/// Constructor de modele: forme simple sculptate în voxeli. x = dreapta, y = sus, z = față.
public struct VoxelBuilder {
    let w: Int, h: Int, d: Int
    var v: [Vox?]
    public init(_ w: Int, _ h: Int, _ d: Int) { self.w = w; self.h = h; self.d = d; v = Array(repeating: nil, count: w * h * d) }
    subscript(_ x: Int, _ y: Int, _ z: Int) -> Vox? {
        get { x >= 0 && y >= 0 && z >= 0 && x < w && y < h && z < d ? v[(y * d + z) * w + x] : nil }
        set { if x >= 0 && y >= 0 && z >= 0 && x < w && y < h && z < d { v[(y * d + z) * w + x] = newValue } }
    }
    mutating func box(_ x0: Int, _ y0: Int, _ z0: Int, _ x1: Int, _ y1: Int, _ z1: Int, _ c: Vox?) { for y in y0...max(y0, y1) { for z in z0...max(z0, z1) { for x in x0...max(x0, x1) { self[x, y, z] = c } } } }
    /// Șterge o cutie, mai puțin voxelii păstrați.
    mutating func box(_ x0: Int, _ y0: Int, _ z0: Int, _ x1: Int, _ y1: Int, _ z1: Int, _ c: Vox?, keep: (Int, Int, Int) -> Bool) { for y in y0...y1 { for z in z0...z1 { for x in x0...x1 where !keep(x, y, z) { self[x, y, z] = c } } } }
    mutating func ball(_ cx: Float, _ cy: Float, _ cz: Float, _ rx: Float, _ ry: Float, _ rz: Float, _ c: Vox?) {
        for y in 0..<h { for z in 0..<d { for x in 0..<w {
            let a = (Float(x) + 0.5 - cx) / rx, b = (Float(y) + 0.5 - cy) / ry, e = (Float(z) + 0.5 - cz) / rz
            if a * a + b * b + e * e <= 1 { self[x, y, z] = c }
        } } }
    }
    /// Recolorează voxelii existenți care trec testul.
    mutating func paint(_ c: Vox, where f: (Int, Int, Int) -> Bool) { for y in 0..<h { for z in 0..<d { for x in 0..<w where self[x, y, z] != nil && f(x, y, z) { self[x, y, z] = c } } } }
    /// Variație aleatorie de culoare pe o parte din voxeli.
    mutating func speckle(_ c: Vox, _ p: Float, seed: Int = 0) { paint(c) { x, y, z in hash(x + seed * 31, y, z) < p } }
    mutating func mirror() { for y in 0..<h { for z in 0..<d { for x in 0..<(w / 2) { self[w - 1 - x, y, z] = self[x, y, z] } } } }

    /// Mesh cu fețe ascunse eliminate și ocluzie ambientală; fețele vecine identice se unesc în dreptunghiuri.
    public func mesh(size s: Float, pivot: F3) -> Mesh {
        var m = Mesh()
        func solid(_ x: Int, _ y: Int, _ z: Int) -> Bool { self[x, y, z] != nil }
        for f in 0..<6 {
            let fn = faceNormals[f], n = (Int(fn.x), Int(fn.y), Int(fn.z)), axis = f / 2
            // u, v = axele planului; adâncimea = axa normalei
            let (nu, nv, nd) = axis == 0 ? (d, h, w) : axis == 1 ? (w, d, h) : (w, h, d)
            func at(_ u: Int, _ v: Int, _ q: Int) -> (Int, Int, Int) { axis == 0 ? (q, v, u) : axis == 1 ? (u, q, v) : (u, v, q) }
            for q in 0..<nd {
                var key: [Vox?] = Array(repeating: nil, count: nu * nv), done = Array(repeating: false, count: nu * nv), flatAO = done
                var aos: [Int: [Float]] = [:]
                for v in 0..<nv { for u in 0..<nu {
                    let (x, y, z) = at(u, v, q); guard let c = self[x, y, z], !solid(x + n.0, y + n.1, z + n.2) else { continue }
                    let k = v * nu + u, nx = x + n.0, ny = y + n.1, nz = z + n.2; key[k] = c
                    let p = Mesh.corners(F3(-1, -1, -1), F3(1, 1, 1), f)
                    let ao: [Float] = p.map { o in
                        let sx = o.x > 0 ? 1 : -1, sy = o.y > 0 ? 1 : -1, sz = o.z > 0 ? 1 : -1, s1: Bool, s2: Bool, co: Bool
                        if axis == 0 { s1 = solid(nx, ny + sy, nz); s2 = solid(nx, ny, nz + sz); co = solid(nx, ny + sy, nz + sz) }
                        else if axis == 1 { s1 = solid(nx + sx, ny, nz); s2 = solid(nx, ny, nz + sz); co = solid(nx + sx, ny, nz + sz) }
                        else { s1 = solid(nx + sx, ny, nz); s2 = solid(nx, ny + sy, nz); co = solid(nx + sx, ny + sy, nz) }
                        return [1, 0.8, 0.64, 0.5][s1 && s2 ? 3 : (s1 ? 1 : 0) + (s2 ? 1 : 0) + (co ? 1 : 0)]
                    }
                    if ao == [1, 1, 1, 1] { flatAO[k] = true } else { aos[k] = ao }
                } }
                for v in 0..<nv { for u in 0..<nu {
                    let k = v * nu + u; guard let c = key[k], !done[k] else { continue }
                    var uw = 1, vh = 1
                    if flatAO[k] { // crește dreptunghiul, dar nu peste marginea de 8 voxeli a texturii
                        while (u + uw) % 8 != 0, u + uw < nu, !done[k + uw], flatAO[k + uw], key[k + uw] == c { uw += 1 }
                        grow: while (v + vh) % 8 != 0, v + vh < nv { for i in 0..<uw { let j = k + vh * nu + i; if done[j] || !flatAO[j] || key[j] != c { break grow } }; vh += 1 }
                    }
                    for j in 0..<vh { for i in 0..<uw { done[k + j * nu + i] = true } }
                    let (x0, y0, z0) = at(u, v, q), (x1, y1, z1) = at(u + uw - 1, v + vh - 1, q)
                    let a = (F3(Float(x0), Float(y0), Float(z0)) - pivot) * s, b = (F3(Float(x1 + 1), Float(y1 + 1), Float(z1 + 1)) - pivot) * s
                    // textura se întinde pe 8 voxeli; pe fețele oglindite se citește invers
                    let flipU = f == 0 || f == 5, flipV = f == 2, tu = Float(flipU ? 7 - (u + uw - 1) % 8 : u % 8) / 8, tv = Float(flipV ? 7 - (v + vh - 1) % 8 : v % 8) / 8, du = Float(uw) / 8, dv = Float(vh) / 8
                    m.quad(Mesh.corners(a, b, f), normal: f, color: hex(c.c), layer: c.m, variant: u / 8 + v / 8 * 2 + q / 5, emissive: c.e, ao: aos[k] ?? [1, 1, 1, 1], uv: [(tu, tv), (tu + du, tv), (tu + du, tv + dv), (tu, tv + dv)])
                } }
            }
        }
        return m
    }
}
