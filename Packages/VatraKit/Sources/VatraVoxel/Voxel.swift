import Foundation

/// Vârf de 28 de octeți, identic pentru lume și personaje.
public struct Vertex: Sendable {
    public var x: Float, y: Float, z: Float
    public var normal: UInt8, layer: UInt8, emissive: UInt8, ao: UInt8
    public var r: UInt8, g: UInt8, b: UInt8, a: UInt8 = 255
    public var lr: UInt8 = 0, lg: UInt8 = 0, lb: UInt8 = 0, la: UInt8 = 0 // lumină statică pre-calculată
    public var u: UInt8, v: UInt8, w: UInt8 = 0, pad: UInt8 = 0 // w: liniștea vântului etc., nefolosit
}
public let faceNormals: [F3] = [F3(1, 0, 0), F3(-1, 0, 0), F3(0, 1, 0), F3(0, -1, 0), F3(0, 0, 1), F3(0, 0, -1)]
func byte(_ f: Float) -> UInt8 { UInt8(min(max(f, 0), 1) * 255) }

public struct Mesh: Sendable {
    public var vertices: [Vertex] = [], indices: [UInt32] = []
    public var lo = F3(repeating: .infinity), hi = F3(repeating: -.infinity)
    public init() {}
    /// Patru colțuri în ordine trigonometrică.
    public mutating func quad(_ p: [F3], normal: Int, color: F3, layer: Layer = .plain, emissive: Float = 0, ao: [Float] = [1, 1, 1, 1], uv: [(Float, Float)] = [(0, 0), (1, 0), (1, 1), (0, 1)], light: [F3]? = nil) {
        let b = UInt32(vertices.count)
        for k in 0..<4 {
            let l = light?[k] ?? .zero
            vertices.append(Vertex(x: p[k].x, y: p[k].y, z: p[k].z, normal: UInt8(normal), layer: layer.rawValue, emissive: byte(emissive), ao: byte(ao[k]), r: byte(color.x.squareRoot()), g: byte(color.y.squareRoot()), b: byte(color.z.squareRoot()), lr: byte(l.x / 2), lg: byte(l.y / 2), lb: byte(l.z / 2), u: byte(uv[k].0), v: byte(uv[k].1)))
            lo = pointwiseMin(lo, p[k]); hi = pointwiseMax(hi, p[k])
        }
        // diagonala se alege după AO, ca umbrirea să fie simetrică
        if ao[0] + ao[2] > ao[1] + ao[3] { indices += [b, b + 1, b + 2, b, b + 2, b + 3] } else { indices += [b + 1, b + 2, b + 3, b + 1, b + 3, b] }
    }
    /// Cutie cu fețe opționale (bit pe fiecare normală).
    public mutating func box(_ a: F3, _ c: F3, color: F3, top: F3? = nil, layer: Layer = .plain, topLayer: Layer? = nil, emissive: Float = 0, faces: Int = 63, shade: Float = 1, light: ((F3, F3) -> F3)? = nil, bottomAO: Float = 1) {
        for f in 0..<6 where faces & (1 << f) != 0 {
            let p = Self.corners(a, c, f)
            let ao: [Float] = p.map { ($0.y <= a.y + 0.001 && f != 2 ? bottomAO : 1) * shade }
            quad(p, normal: f, color: f == 2 ? (top ?? color) : color, layer: f == 2 ? (topLayer ?? layer) : layer, emissive: emissive, ao: ao, light: light.map { l in p.map { l($0, faceNormals[f]) } })
        }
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
public struct Vox: Sendable, Equatable { var c: UInt32; var e: Float = 0; init(_ c: UInt32, _ e: Float = 0) { self.c = c; self.e = e } }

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

    /// Mesh cu fețe ascunse eliminate și ocluzie ambientală. `pivot` e în voxeli, `size` = latura voxelului.
    public func mesh(size s: Float, pivot: F3) -> Mesh {
        var m = Mesh()
        func solid(_ x: Int, _ y: Int, _ z: Int) -> Bool { self[x, y, z] != nil }
        for y in 0..<h { for z in 0..<d { for x in 0..<w {
            guard let c = self[x, y, z] else { continue }
            let n = 0.92 + 0.13 * hash(x, y, z)
            let col = hex(c.c) * n
            for f in 0..<6 {
                let fn = faceNormals[f], nx = x + Int(fn.x), ny = y + Int(fn.y), nz = z + Int(fn.z)
                if solid(nx, ny, nz) { continue }
                let a = (F3(Float(x), Float(y), Float(z)) - pivot) * s, b = (F3(Float(x + 1), Float(y + 1), Float(z + 1)) - pivot) * s
                let p = Mesh.corners(a, b, f), mid = (a + b) / 2
                let ao: [Float] = p.map { q in
                    let o = q - mid
                    let sx = o.x > 0 ? 1 : -1, sy = o.y > 0 ? 1 : -1, sz = o.z > 0 ? 1 : -1
                    let s1: Bool, s2: Bool, co: Bool
                    if fn.x != 0 { s1 = solid(nx, ny + sy, nz); s2 = solid(nx, ny, nz + sz); co = solid(nx, ny + sy, nz + sz) }
                    else if fn.y != 0 { s1 = solid(nx + sx, ny, nz); s2 = solid(nx, ny, nz + sz); co = solid(nx + sx, ny, nz + sz) }
                    else { s1 = solid(nx + sx, ny, nz); s2 = solid(nx, ny + sy, nz); co = solid(nx + sx, ny + sy, nz) }
                    let k = s1 && s2 ? 3 : (s1 ? 1 : 0) + (s2 ? 1 : 0) + (co ? 1 : 0)
                    return [1, 0.8, 0.64, 0.5][k]
                }
                m.quad(p, normal: f, color: col, emissive: c.e, ao: ao)
            }
        } } }
        return m
    }
}

/// Straturile atlasului de texturi pixelate.
public enum Layer: UInt8, CaseIterable, Sendable { case plain, stone, brick, moss, planks, salt, basalt, crystal, tiles, dirt, cracked, liquid, lava, metal, grass, rune }

public enum Textures {
    public static let size = 16
    /// Detaliu în tonuri de gri: 200 = neutru. Generat din cod.
    public static func make(_ l: Layer) -> [UInt8] {
        let n = size, k = Int(l.rawValue) * 97
        var t = Array(repeating: Float(0.8), count: n * n)
        func r(_ x: Int, _ y: Int, _ s: Int = 0) -> Float { hash(((x % n) + n) % n + k, ((y % n) + n) % n, s) }
        func blob(_ x: Int, _ y: Int, _ c: Int, _ s: Int) -> Float { // zgomot de valoare, continuu la margini
            let g = n / c, fx = Float(x % c) / Float(c), fy = Float(y % c) / Float(c), ix = x / c, iy = y / c
            func q(_ a: Int, _ b: Int) -> Float { hash(((a % g) + g) % g + k + s * 13, ((b % g) + g) % g, s) }
            return mix(mix(q(ix, iy), q(ix + 1, iy), fx), mix(q(ix, iy + 1), q(ix + 1, iy + 1), fx), fy)
        }
        for y in 0..<n { for x in 0..<n {
            var v: Float = 0.8
            switch l {
            case .plain: v = 0.8
            case .stone: v = 0.66 + 0.2 * blob(x, y, 4, 1) + 0.08 * r(x, y); if r(x / 2, y / 3, 4) > 0.93 { v -= 0.14 }
            case .brick:
                let row = y / 4, o = row % 2 == 0 ? 0 : 4
                v = 0.74 + 0.12 * hash((x + o) / 8 % 2 + k, row) + 0.05 * r(x, y)
                if y % 4 == 3 || (x + o) % 8 == 7 { v = 0.5 } else if y % 4 == 0 { v += 0.08 }
            case .moss: v = 0.6 + 0.26 * blob(x, y, 4, 2) + 0.1 * r(x, y); if r(x, y, 7) > 0.9 { v += 0.14 }
            case .planks: v = 0.72 + 0.08 * r(x / 5, y) + 0.06 * hash(k, y / 4); if y % 4 == 3 { v = 0.45 }; if (x + (y / 4) * 7) % 16 == 0 { v = 0.52 }
            case .salt: v = 0.74 + 0.16 * blob(x, y, 8, 1) + 0.05 * r(x, y); if (x + y * 2 + Int(blob(x, y, 4, 3) * 6)) % 11 == 0 { v += 0.09 }
            case .basalt: v = 0.62 + 0.18 * blob(x, y, 4, 5) + 0.07 * r(x, y); if blob(x, y, 4, 9) > 0.47 && blob(x, y, 4, 9) < 0.53 { v = 0.42 }
            case .crystal: v = 0.7 + 0.25 * Float((x + y) % 8 < 3 ? 1 : 0) + 0.05 * r(x, y)
            case .tiles: v = 0.76 + 0.06 * r(x, y) + 0.07 * hash(x / 8 + k, y / 8); if x % 8 == 7 || y % 8 == 7 { v = 0.52 } else if x % 8 == 0 || y % 8 == 0 { v += 0.07 }
            case .dirt: v = 0.64 + 0.2 * blob(x, y, 4, 3) + 0.1 * r(x, y); if r(x / 2, y / 2, 5) > 0.92 { v += 0.12 }
            case .cracked:
                v = 0.7 + 0.12 * blob(x, y, 4, 1) + 0.05 * r(x, y)
                let c = 8 + Int(3 * sin(Float(y) * 0.9)); if abs(x - c) < 1 || (y > 5 && y < 9 && x > c && (x - c) / 2 == y - 5) || (y > 9 && x < c && (c - x) / 2 == y - 10) { v = 0.15 }
            case .liquid, .lava: v = 0.55 + 0.35 * blob(x, y, 4, 6) + 0.15 * blob(x, y, 8, 8)
            case .metal: v = 0.74 + 0.04 * r(x, y); if x == 0 || y == 0 { v = 0.92 }; if x == 15 || y == 15 { v = 0.5 }; if (x == 3 || x == 12) && (y == 3 || y == 12) { v = 0.5 }
            case .grass: v = 0.6 + 0.2 * r(x, y / 2) + 0.14 * blob(x, y, 4, 4)
            case .rune: v = 0.62 + 0.05 * r(x, y); let a = abs(x - 8), b = abs(y - 8); if a + b == 6 || (a == 0 && b < 4) || (b == 0 && a < 4) { v = 1 }
            }
            t[y * n + x] = v
        } }
        return t.map { byte($0) }
    }
    public static let all: [[UInt8]] = Layer.allCases.map(make)
}
