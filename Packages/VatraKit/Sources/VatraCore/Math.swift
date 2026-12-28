import Foundation

/// Vector 2D în planul podelei (x, z).
public struct Vec2: Equatable, Hashable, Codable, Sendable {
    public var x: Double, y: Double
    public init(_ x: Double = 0, _ y: Double = 0) { self.x = x; self.y = y }
    public static let zero = Vec2()
    public static func + (a: Vec2, b: Vec2) -> Vec2 { Vec2(a.x + b.x, a.y + b.y) }
    public static func - (a: Vec2, b: Vec2) -> Vec2 { Vec2(a.x - b.x, a.y - b.y) }
    public static func * (a: Vec2, s: Double) -> Vec2 { Vec2(a.x * s, a.y * s) }
    public static prefix func - (a: Vec2) -> Vec2 { Vec2(-a.x, -a.y) }
    public static func += (a: inout Vec2, b: Vec2) { a = a + b }
    public static func -= (a: inout Vec2, b: Vec2) { a = a - b }
    public var length: Double { (x * x + y * y).squareRoot() }
    public var lengthSquared: Double { x * x + y * y }
    public func dot(_ b: Vec2) -> Double { x * b.x + y * b.y }
    public func distance(_ b: Vec2) -> Double { (self - b).length }
    public var normalized: Vec2 { let l = length; return l > 1e-9 ? Vec2(x / l, y / l) : Vec2(0, 1) }
    public var perpendicular: Vec2 { Vec2(-y, x) }
    public var angle: Double { atan2(y, x) }
    public static func fromAngle(_ a: Double) -> Vec2 { Vec2(cos(a), sin(a)) }
    public func rotated(_ a: Double) -> Vec2 { let c = cos(a), s = sin(a); return Vec2(x * c - y * s, x * s + y * c) }
    public func lerp(_ b: Vec2, _ t: Double) -> Vec2 { self + (b - self) * t }
    public func limited(_ m: Double) -> Vec2 { let l = length; return l > m ? self * (m / l) : self }
}

public func angleDelta(_ a: Double, _ b: Double) -> Double {
    var d = (b - a).truncatingRemainder(dividingBy: 2 * .pi)
    if d > .pi { d -= 2 * .pi }
    if d < -.pi { d += 2 * .pi }
    return d
}

public func clamp<T: Comparable>(_ v: T, _ lo: T, _ hi: T) -> T { min(max(v, lo), hi) }

/// SplitMix64: rapid, determinist și identic pe toate platformele.
public struct SeededRNG: RandomNumberGenerator, Codable, Sendable {
    private var state: UInt64
    public init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    public mutating func next() -> UInt64 {
        state = state &+ 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    public mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
    public mutating func range(_ a: Double, _ b: Double) -> Double { a + (b - a) * unit() }
    public mutating func int(_ n: Int) -> Int { n <= 1 ? 0 : Int(next() % UInt64(n)) }
    public mutating func chance(_ p: Double) -> Bool { unit() < p }
    public mutating func pick<T>(_ a: [T]) -> T { a[int(a.count)] }
    public mutating func shuffled<T>(_ a: [T]) -> [T] {
        var r = a
        if r.count > 1 { for i in stride(from: r.count - 1, to: 0, by: -1) { r.swapAt(i, int(i + 1)) } }
        return r
    }
    /// Alege un index proporțional cu greutățile.
    public mutating func weighted(_ w: [Double]) -> Int {
        let total = w.reduce(0, +)
        var r = unit() * total
        for (i, v) in w.enumerated() { r -= v; if r < 0 { return i } }
        return max(0, w.count - 1)
    }
    public mutating func pick<K: Comparable>(weighted d: [K: Double]) -> K {
        let keys = d.keys.sorted()
        return keys[weighted(keys.map { d[$0]! })]
    }
}
