import Foundation
import VatraCore

public typealias F3 = SIMD3<Float>
public typealias F4 = SIMD4<Float>

public func dot(_ a: F3, _ b: F3) -> Float { a.x * b.x + a.y * b.y + a.z * b.z }
public func cross(_ a: F3, _ b: F3) -> F3 { F3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) }
public func length(_ a: F3) -> Float { dot(a, a).squareRoot() }
public func normalize(_ a: F3) -> F3 { let l = length(a); return l > 1e-8 ? a / l : a }
public func mix(_ a: F3, _ b: F3, _ t: Float) -> F3 { a + (b - a) * t }
public func mix(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
public func smooth(_ a: Float, _ b: Float, _ x: Float) -> Float { let t = min(max((x - a) / (b - a), 0), 1); return t * t * (3 - 2 * t) }

/// Culoare din hex sRGB, convertită aproximativ în spațiu liniar.
public func hex(_ h: UInt32) -> F3 {
    let c = F3(Float((h >> 16) & 255), Float((h >> 8) & 255), Float(h & 255)) / 255
    return c * c
}

/// Transformare afină 3×4, pe rânduri. Ocupă exact cât datele trimise la GPU.
public struct Affine: Sendable {
    public var r0: F4, r1: F4, r2: F4
    public init(_ a: F4, _ b: F4, _ c: F4) { r0 = a; r1 = b; r2 = c }
    public static let identity = Affine(F4(1, 0, 0, 0), F4(0, 1, 0, 0), F4(0, 0, 1, 0))
    public static func move(_ p: F3) -> Affine { Affine(F4(1, 0, 0, p.x), F4(0, 1, 0, p.y), F4(0, 0, 1, p.z)) }
    public static func move(_ x: Float, _ y: Float, _ z: Float) -> Affine { move(F3(x, y, z)) }
    public static func scale(_ x: Float, _ y: Float, _ z: Float) -> Affine { Affine(F4(x, 0, 0, 0), F4(0, y, 0, 0), F4(0, 0, z, 0)) }
    public static func scale(_ s: Float) -> Affine { scale(s, s, s) }
    public static func rotX(_ a: Float) -> Affine { let c = cos(a), s = sin(a); return Affine(F4(1, 0, 0, 0), F4(0, c, -s, 0), F4(0, s, c, 0)) }
    public static func rotY(_ a: Float) -> Affine { let c = cos(a), s = sin(a); return Affine(F4(c, 0, s, 0), F4(0, 1, 0, 0), F4(-s, 0, c, 0)) }
    public static func rotZ(_ a: Float) -> Affine { let c = cos(a), s = sin(a); return Affine(F4(c, -s, 0, 0), F4(s, c, 0, 0), F4(0, 0, 1, 0)) }
    public static func * (a: Affine, b: Affine) -> Affine {
        func row(_ r: F4) -> F4 { b.r0 * r.x + b.r1 * r.y + b.r2 * r.z + F4(0, 0, 0, r.w) }
        return Affine(row(a.r0), row(a.r1), row(a.r2))
    }
    public func apply(_ p: F3) -> F3 { let q = F4(p.x, p.y, p.z, 1); return F3((r0 * q).sum(), (r1 * q).sum(), (r2 * q).sum()) }
    public func rotate(_ p: F3) -> F3 { let q = F4(p.x, p.y, p.z, 0); return F3((r0 * q).sum(), (r1 * q).sum(), (r2 * q).sum()) }
}

/// Matrice 4×4 pe coloane, ca în Metal.
public struct Mat4: Sendable, Equatable {
    public var c0: F4, c1: F4, c2: F4, c3: F4
    public init(_ a: F4, _ b: F4, _ c: F4, _ d: F4) { c0 = a; c1 = b; c2 = c; c3 = d }
    public static func * (a: Mat4, v: F4) -> F4 { let p = a.c0 * v.x + a.c1 * v.y, q = a.c2 * v.z + a.c3 * v.w; return p + q }
    public static func * (a: Mat4, b: Mat4) -> Mat4 { Mat4(a * b.c0, a * b.c1, a * b.c2, a * b.c3) }
    public static func perspective(fovY: Float, aspect: Float, near: Float, far: Float) -> Mat4 {
        let f = 1 / tan(fovY / 2)
        return Mat4(F4(f / aspect, 0, 0, 0), F4(0, f, 0, 0), F4(0, 0, far / (near - far), -1), F4(0, 0, near * far / (near - far), 0))
    }
    public static func ortho(_ w: Float, _ h: Float, near: Float, far: Float) -> Mat4 {
        Mat4(F4(2 / w, 0, 0, 0), F4(0, 2 / h, 0, 0), F4(0, 0, 1 / (near - far), 0), F4(0, 0, near / (near - far), 1))
    }
    public static func look(from e: F3, to c: F3, up: F3 = F3(0, 1, 0)) -> Mat4 {
        let f = normalize(c - e), s = normalize(cross(f, up)), u = cross(s, f)
        return Mat4(F4(s.x, u.x, -f.x, 0), F4(s.y, u.y, -f.y, 0), F4(s.z, u.z, -f.z, 0), F4(-dot(s, e), -dot(u, e), dot(f, e), 1))
    }
}

/// Hash rapid pentru variații vizuale stabile.
public func hash(_ x: Int, _ y: Int, _ z: Int = 0) -> Float {
    var h = UInt32(truncatingIfNeeded: x &* 374_761_393 &+ y &* 668_265_263 &+ z &* 2_147_483_647 &+ 12345)
    h = (h ^ (h >> 13)) &* 1_274_126_177
    h ^= h >> 16
    return Float(h & 0xFFFF) / 65535
}
