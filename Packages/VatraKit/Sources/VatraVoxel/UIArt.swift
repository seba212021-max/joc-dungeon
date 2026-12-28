import Foundation
import VatraCore

/// Piesele interfeței, desenate din cod: rame de bronz peste piatră, discuri de butoane, inele runice.
/// Un pixel de aici = un punct pe ecran, afișat fără netezire, ca să păstreze grila voxelilor.
public enum UIArt {
    public enum Frame: String, CaseIterable, Sendable {
        case panel, inset, card, plate, capsule
        case primary, primaryDown, stone, stoneDown, danger, dangerDown
        case tab, tabOn, common, rare, unique, mythic, empty, selected, track
    }
    public enum DiscState: String, CaseIterable, Sendable { case ready, pressed, cooldown, empty }
    public enum Accent: String, CaseIterable, Sendable {
        case ember, leaf, sky, blood, arcane
        public var rgb: F3 { switch self { case .ember: F3(1, 0.55, 0.16); case .leaf: F3(0.52, 0.86, 0.34); case .sky: F3(0.36, 0.80, 1); case .blood: F3(1, 0.32, 0.36); case .arcane: F3(0.74, 0.50, 1) } }
    }

    // MARK: Unelte
    static func paint(_ w: Int, _ h: Int, _ f: (Int, Int) -> F4) -> Bitmap {
        var b = Bitmap(w, h)
        for y in 0..<h { for x in 0..<w { let c = f(x, y), i = (y * w + x) * 4; b.data[i] = byte(c.x); b.data[i + 1] = byte(c.y); b.data[i + 2] = byte(c.z); b.data[i + 3] = byte(c.w) } }
        return b
    }
    /// Zgomot care se repetă la `p` pixeli, ca mijlocul ramei să se poată multiplica fără cusături.
    static func tiled(_ x: Int, _ y: Int, cell: Int, period p: Int, seed: Int) -> Float {
        let n = p / cell, fx = Float(x % cell) / Float(cell), fy = Float(y % cell) / Float(cell), i = x / cell, j = y / cell
        func g(_ a: Int, _ b: Int) -> Float { hash(((a % n) + n) % n + seed * 57, ((b % n) + n) % n, seed) }
        let u = fx * fx * (3 - 2 * fx), v = fy * fy * (3 - 2 * fy)
        return mix(mix(g(i, j), g(i + 1, j), u), mix(g(i, j + 1), g(i + 1, j + 1), u), v)
    }
    /// Piatră cioplită: blocuri de 32, rosturi, ciobituri, grăunte fin.
    static func stone(_ x: Int, _ y: Int, base: F3, amount: Float = 1) -> F3 {
        let X = ((x % 64) + 64) % 64, Y = ((y % 64) + 64) % 64, row = Y / 32, sx = (X + row * 16) % 64, bx = sx % 32, by = Y % 32
        let n = tiled(X, Y, cell: 16, period: 64, seed: 1) * 0.5 + tiled(X, Y, cell: 4, period: 64, seed: 2) * 0.3 + hash(X, Y, 3) * 0.2
        var k = 0.86 + 0.28 * n + 0.07 * (hash(sx / 32, row, 9) - 0.5)
        if bx == 0 || by == 0 { k *= 0.62 } else if bx == 1 || by == 1 { k *= 1.14 } else if bx == 31 || by == 31 { k *= 0.86 }
        if hash(X / 2, Y / 2, 5) > 0.985 { k *= 0.7 }
        return base * mix(1, k, amount)
    }
    static let night = F3(0.055, 0.04, 0.065), bronze = F3(0.72, 0.46, 0.22), slab = F3(0.185, 0.155, 0.205)

    struct Style { var cap = 12, middle = 64, cut = 4, band = 3; var metal = bronze, fill = slab; var texture: Float = 1, plates = false, inner: F3? = nil, sunk = false, alpha: Float = 1, studs = false, gem: F3? = nil }
    static func style(_ f: Frame) -> Style {
        let iron = F3(0.42, 0.40, 0.47), ember = F3(0.86, 0.42, 0.12)
        return switch f {
        case .panel: Style(cap: 32, cut: 8, band: 5, plates: true, gem: F3(1, 0.55, 0.16))
        case .card: Style(cap: 16, cut: 5, band: 3, fill: F3(0.225, 0.19, 0.245), studs: true)
        case .inset: Style(cap: 12, cut: 3, band: 2, metal: F3(0.34, 0.25, 0.22), fill: F3(0.105, 0.085, 0.125), texture: 0.7, sunk: true)
        case .plate: Style(cap: 12, cut: 5, band: 3, fill: F3(0.13, 0.105, 0.15), texture: 0.8, alpha: 0.9)
        case .capsule: Style(cap: 18, middle: 16, cut: 13, band: 3, fill: F3(0.12, 0.10, 0.14), texture: 0.6, alpha: 0.88)
        case .primary: Style(cap: 14, cut: 5, band: 3, metal: F3(0.98, 0.72, 0.34), fill: ember, texture: 0.6, inner: F3(1, 0.76, 0.32), studs: true)
        case .primaryDown: Style(cap: 14, cut: 5, band: 3, metal: F3(0.80, 0.52, 0.24), fill: ember * 0.72, texture: 0.6, sunk: true, studs: true)
        case .stone: Style(cap: 14, cut: 5, band: 3, fill: F3(0.27, 0.235, 0.30), texture: 0.8, inner: F3(0.40, 0.36, 0.44), studs: true)
        case .stoneDown: Style(cap: 14, cut: 5, band: 3, metal: bronze * 0.8, fill: F3(0.17, 0.145, 0.19), texture: 0.8, sunk: true, studs: true)
        case .danger: Style(cap: 14, cut: 5, band: 3, fill: F3(0.56, 0.12, 0.12), texture: 0.6, inner: F3(0.84, 0.28, 0.22), studs: true)
        case .dangerDown: Style(cap: 14, cut: 5, band: 3, metal: bronze * 0.8, fill: F3(0.36, 0.07, 0.08), texture: 0.6, sunk: true, studs: true)
        case .tab: Style(cap: 12, cut: 4, band: 2, metal: F3(0.40, 0.29, 0.22), fill: F3(0.15, 0.125, 0.17), texture: 0.8)
        case .tabOn: Style(cap: 12, cut: 4, band: 3, metal: F3(0.92, 0.62, 0.28), fill: F3(0.33, 0.21, 0.17), texture: 0.8, inner: F3(0.62, 0.36, 0.20))
        // raritatea se citește și din formă: pătrat simplu, colțuri tăiate cu nituri, colțuri în trepte cu pietre
        case .common: Style(cap: 12, cut: 2, band: 2, metal: iron, fill: F3(0.17, 0.155, 0.19), texture: 0.7)
        case .rare: Style(cap: 14, cut: 8, band: 3, metal: F3(0.36, 0.62, 0.90), fill: F3(0.10, 0.16, 0.26), texture: 0.7, inner: F3(0.20, 0.36, 0.56), studs: true)
        case .unique: Style(cap: 18, cut: 6, band: 4, metal: F3(1, 0.68, 0.24), fill: F3(0.27, 0.13, 0.08), texture: 0.7, plates: true, inner: F3(0.72, 0.34, 0.12), gem: F3(1, 0.50, 0.14))
        case .mythic: Style(cap: 18, cut: 11, band: 4, metal: F3(1, 0.46, 0.80), fill: F3(0.24, 0.07, 0.19), texture: 0.7, plates: true, inner: F3(0.70, 0.20, 0.52), gem: F3(1, 0.86, 0.96))
        case .empty: Style(cap: 12, cut: 3, band: 1, metal: F3(0.28, 0.23, 0.28), fill: F3(0.09, 0.075, 0.11), texture: 0.5, sunk: true)
        case .selected: Style(cap: 14, cut: 5, band: 3, metal: F3(1, 0.93, 0.74), alpha: 0)
        case .track: Style(cap: 8, middle: 16, cut: 3, band: 2, metal: F3(0.62, 0.41, 0.22), fill: F3(0.06, 0.045, 0.07), texture: 0.4, sunk: true)
        }
    }
    /// Marginea care nu se întinde, în puncte.
    public static func cap(_ f: Frame) -> Int { style(f).cap }
    public static func frame(_ f: Frame) -> Bitmap {
        let s = style(f), n = s.cap * 2 + s.middle, band = Float(s.band)
        return paint(n, n) { x, y in
            let a = Float(min(x, n - 1 - x)), b = Float(min(y, n - 1 - y)), left = x < n / 2, top = y < n / 2
            var d = min(a, b); let chamfer = (a + b - Float(s.cut)) * 0.72, onCut = chamfer < d; d = min(d, chamfer)
            if d < 0 { return .zero }
            // lumina vine de sus din stânga: muchiile de sus sunt deschise, cele de jos închise
            var lit: Float = onCut ? (top ? (left ? 1.32 : 1.1) : (left ? 0.86 : 0.62)) : b < a ? (top ? 1.24 : 0.66) : (left ? 1.08 : 0.8)
            let grain = 0.9 + 0.2 * hash(x, y, 7)
            if d < 1 { return F4(night.x, night.y, night.z, 1) }
            let m = (d - 1) / band
            if m < 1 {
                if s.band > 2 { lit *= m < 0.34 ? 1.22 : m > 0.67 ? 0.66 : 1 }
                if f == .panel && !onCut && (b < a ? x : y) % 16 < 1 { lit *= 0.66 }
                let c = s.metal * (lit * grain); return F4(c.x, c.y, c.z, 1)
            }
            // plăci de colț cu piatră prinsă în bronz
            if s.plates {
                let e = Float(s.cap) * 0.62, corner = a < e && b < e && a + b < e * 1.45
                if corner {
                    let gx = a - e * 0.42, gy = b - e * 0.42, g = abs(gx) + abs(gy), r = e * 0.24
                    if g < r { let q = 0.75 + 0.5 * (1 - g / r) + (gx < 0 && gy < 0 ? 0.25 : 0), c = (s.gem ?? s.metal) * q; return F4(min(1, c.x), min(1, c.y), min(1, c.z), 1) }
                    if g < r + 1.2 { return F4(night.x, night.y, night.z, 1) }
                    let rim = a + b > e * 1.45 - 1.6 || a > e - 1.2 || b > e - 1.2, c = s.metal * ((rim ? 0.55 : 0.92) * grain * (top ? 1.08 : 0.9)); return F4(c.x, c.y, c.z, 1)
                }
                if a < e + 1.2 && b < e + 1.2 && a + b < e * 1.45 + 1.4 { return F4(night.x, night.y, night.z, 1) }
            }
            if s.alpha == 0 { return .zero }
            let i = d - 1 - band
            if i < 1 { return F4(night.x * 1.2, night.y * 1.2, night.z * 1.2, 1) }
            if let k = s.inner, i < 2 { let c = k * (top ? 1.1 : 0.7); return F4(min(1, c.x), min(1, c.y), min(1, c.z), 1) }
            if s.studs { let e = Float(s.cut) + band + 2.5, q = abs(a - e) + abs(b - e); if q < 1.6 { let c = s.metal * (q < 0.6 ? 1.3 : 0.85); return F4(min(1, c.x), min(1, c.y), min(1, c.z), 1) } }
            var c = stone(x - s.cap, y - s.cap, base: s.fill, amount: s.texture)
            if s.sunk { c *= 0.66 + 0.34 * smooth(0, 9, i) * (top && b < a ? 0.9 : 1) } else { c *= 1.06 - 0.14 * smooth(2, 16, i) }
            return F4(min(1, c.x), min(1, c.y), min(1, c.z), s.alpha)
        }
    }

    /// Rama la o mărime dată: colțurile rămân întregi, laturile și mijlocul se repetă.
    public static func compose(_ f: Frame, _ w: Int, _ h: Int) -> Bitmap {
        let s = frame(f), c = cap(f), n = s.width, m = n - 2 * c; var o = Bitmap(w, h)
        func from(_ v: Int, _ size: Int) -> Int { v < min(c, size / 2) ? v : v >= size - min(c, size / 2) ? n - (size - v) : c + (v - c) % m }
        for y in 0..<h { for x in 0..<w { let i = (from(y, h) * n + from(x, w)) * 4, j = (y * w + x) * 4; for k in 0..<4 { o.data[j + k] = s.data[i + k] } } }
        return o
    }

    /// Umplutura unei bare: 16×12, cu muchie luminoasă sus și vine de jar.
    public static func fill(_ c: F3) -> Bitmap {
        paint(32, 12) { x, y in
            let n = tiled(x, y * 2, cell: 8, period: 32, seed: 4), t = Float(y) / 11
            var k: F3 = y == 0 ? mix(c, F3(1, 1, 1), 0.55) : c * (1.08 - 0.5 * t); k *= 0.88 + 0.26 * n
            if (x + y) % 16 == 0 && y > 1 { k *= 1.16 }
            return F4(min(1, k.x), min(1, k.y), min(1, k.z), 1)
        }
    }

    // MARK: Butoane rotunde
    /// Disc de piatră în inel de bronz. `facets` = 0 rotund, 8 octogonal (relicvele).
    public static func disc(radius R: Int, _ accent: Accent, _ state: DiscState, facets: Int = 0) -> Bitmap {
        let n = R * 2, r1 = Float(R) - 0.5, band = max(4, r1 * 0.15), glow = accent.rgb
        return paint(n, n) { x, y in
            let dx = Float(x) + 0.5 - Float(R), dy = Float(y) + 0.5 - Float(R)
            let r = facets == 0 ? (dx * dx + dy * dy).squareRoot() : max(max(abs(dx), abs(dy)), (abs(dx) + abs(dy)) * 0.735)
            if r > r1 { return .zero }
            let ang = atan2(dy, dx), light = 0.5 - 0.5 * (dx * 0.5 + dy * 0.87) / max(r, 1), grain = 0.92 + 0.16 * hash(x, y, 11), d = r1 - r
            if d < 1.3 { return F4(night.x, night.y, night.z, 1) }
            let metal: F3 = state == .cooldown ? F3(0.40, 0.34, 0.34) : state == .empty ? F3(0.30, 0.27, 0.30) : state == .pressed ? F3(0.95, 0.66, 0.32) : bronze
            if d < 1.3 + band {
                let m = (d - 1.3) / band, seg = (ang / 6.2832 * 8 + 8.5).truncatingRemainder(dividingBy: 1)
                var k = 0.5 + 0.95 * light; k *= m < 0.3 ? 1.2 : m > 0.72 ? 0.6 : 1
                let off = abs(seg - 0.5) * r * 6.2832 / 8
                if facets == 0 && off < 1.6 && m > 0.22 && m < 0.78 { let c = state == .ready || state == .pressed ? mix(glow, F3(1, 1, 1), off < 0.8 ? 0.4 : 0) : metal * 0.5; return F4(c.x, c.y, c.z, 1) }
                if facets == 0 && off < 3 { k *= 0.55 }
                let c = metal * (k * grain); return F4(min(1, c.x), min(1, c.y), min(1, c.z), 1)
            }
            let i = d - 1.3 - band
            if i < 1.1 { return F4(night.x, night.y, night.z, 1) }
            if i < 2.6 { let c: F3 = state == .ready ? glow : state == .pressed ? mix(glow, F3(1, 1, 1), 0.45) : state == .empty ? F3(0.42, 0.14, 0.14) : F3(0.20, 0.17, 0.21); return F4(c.x, c.y, c.z, 1) }
            // cupa: mai luminoasă jos, ca o scobitură luminată de jar
            let q = r / (r1 - band - 3.9), bowl = 0.62 + 0.55 * q * q * (1 - light)
            var c = stone(x + 7, y + 5, base: F3(0.17, 0.14, 0.19), amount: 0.7) * bowl
            if state == .ready { c += glow * (0.16 * q * q * q) } else if state == .pressed { c = c * 0.8 + glow * (0.30 + 0.25 * q) } else { c *= 0.8 }
            return F4(min(1, c.x), min(1, c.y), min(1, c.z), 0.92)
        }
    }
    /// Halou care se deschide când butonul redevine gata.
    public static func pulse(radius R: Int, _ accent: Accent) -> Bitmap {
        let c = accent.rgb
        return paint(R * 2, R * 2) { x, y in let dx = Float(x) + 0.5 - Float(R), dy = Float(y) + 0.5 - Float(R), r = (dx * dx + dy * dy).squareRoot() / Float(R); return F4(c.x, c.y, c.z, r > 1 ? 0 : smooth(0.62, 0.84, r) * (1 - smooth(0.88, 1, r)) * 0.9) }
    }

    // MARK: Joystick
    /// Inel runic discret; `size` = diametrul.
    public static func stickBase(_ size: Int = 124) -> Bitmap {
        let R = Float(size) / 2, runes = ["#.#.#.###", "###.#.#.#", "#..##.###", ".#.###.#.", "##..#..##", "#.####.#."].map { Array($0) }
        return paint(size, size) { x, y in
            let dx = Float(x) + 0.5 - R, dy = Float(y) + 0.5 - R, r = (dx * dx + dy * dy).squareRoot(); if r > R { return .zero }
            let d = R - r, ang = atan2(dy, dx) / 6.2832 + 0.5, glow = F3(1, 0.80, 0.55)
            if d < 1.2 { return F4(0.05, 0.03, 0.05, 0.55) }
            if d < 2.8 { return F4(glow.x, glow.y, glow.z, 0.62) }
            if abs(d - 14) < 0.7 { return F4(glow.x, glow.y, glow.z, 0.34) }
            if d > 3.6 && d < 13 {
                let s = ang * 24, k = Int(s) % 24, u = Int(((s - Float(Int(s))) - 0.5) * r * 6.2832 / 24 / 2.2 + 1.5), v = Int((d - 4.9) / 2.3)
                if u >= 0 && u < 3 && v >= 0 && v < 3 && d > 4.9 && runes[k % 6][v * 3 + u] == "#" { return F4(glow.x, glow.y, glow.z, 0.5) }
                return F4(0.07, 0.05, 0.08, 0.34)
            }
            return F4(0.07, 0.05, 0.08, 0.16 + 0.12 * r / R)
        }
    }
    /// Arc luminos spre dreapta; se rotește după direcția degetului.
    public static func stickAim(_ size: Int = 124) -> Bitmap {
        let R = Float(size) / 2
        return paint(size, size) { x, y in
            let dx = Float(x) + 0.5 - R, dy = Float(y) + 0.5 - R, r = (dx * dx + dy * dy).squareRoot(), a = abs(atan2(dy, dx)); if r > R || a > 0.62 { return .zero }
            let f = 1 - smooth(0.2, 0.62, a), d = R - r, tip = a < 0.10 && d < 15 && d > 3 ? 0.9 : Float(0)
            return F4(1, 0.72, 0.34, max(tip, d < 3.4 ? f : f * 0.42 * (1 - smooth(3, 26, d))))
        }
    }
    public static func stickThumb(_ size: Int = 54) -> Bitmap {
        let R = Float(size) / 2
        return paint(size, size) { x, y in
            let dx = Float(x) + 0.5 - R, dy = Float(y) + 0.5 - R, r = (dx * dx + dy * dy).squareRoot(), light = 0.5 - 0.5 * (dx * 0.5 + dy * 0.87) / max(r, 1), d = R - 0.5 - r
            if d < 0 { return .zero }; if d < 1.2 { return F4(night.x, night.y, night.z, 0.95) }
            if d < 5.5 { let c = bronze * ((0.5 + 0.95 * light) * (0.92 + 0.16 * hash(x, y, 3)) * (d < 2.6 ? 1.2 : d > 4.4 ? 0.6 : 1)); return F4(c.x, c.y, c.z, 0.95) }
            let g = abs(dx) + abs(dy), s = R * 0.40
            if g < s { let c = F3(1, 0.58, 0.18) * (0.8 + 0.45 * (1 - g / s) + (dx + dy < 0 ? 0.15 : 0)); return F4(min(1, c.x), min(1, c.y), min(1, c.z), 1) }
            if g < s + 1.6 { return F4(night.x, night.y, night.z, 1) }
            let c = stone(x + 3, y + 9, base: F3(0.27, 0.23, 0.29), amount: 0.8) * (0.8 + 0.4 * light); return F4(c.x, c.y, c.z, 0.92)
        }
    }
    /// Separator runic: linie de bronz care se stinge spre capete, cu un romb la mijloc.
    public static func divider(_ w: Int = 160) -> Bitmap {
        paint(w, 11) { x, y in
            let dx = abs(Float(x) + 0.5 - Float(w) / 2), dy = abs(Float(y) - 5), m = dx + dy
            if m < 3.4 { let c = F3(1, 0.62, 0.22) * (y < 5 ? 1.15 : 0.85); return F4(min(1, c.x), c.y, c.z, 1) }
            if m < 5 { return F4(night.x, night.y, night.z, 1) }; if m < 6.4 { return F4(bronze.x, bronze.y, bronze.z, 1) }
            let f = 1 - smooth(0.45, 1, dx * 2 / Float(w))
            if dy < 0.5 && dx > 7 { return F4(bronze.x * 1.15, bronze.y * 1.15, bronze.z * 1.15, f) }; if y == 6 && dx > 7 { return F4(night.x, night.y, night.z, f * 0.8) }
            if (Int(dx) == 14 || Int(dx) == 22) && dy < 2.5 { return F4(bronze.x * 1.3, bronze.y * 1.3, bronze.z * 1.3, f) }
            return .zero
        }
    }
}

/// Așezarea controalelor de luptă, în puncte. O folosesc și aplicația, și previzualizarea.
public enum HUDLayout {
    public enum Key: Hashable, Sendable { case attack, bow, roll, potion, relic(Int) }
    public struct Spot: Sendable { public var key: Key, x: Double, y: Double, r: Double }
    /// `right` și `bottom` = marginile sigure ale ecranului. Totul stă în două arcuri strânse în jurul atacului.
    public static func buttons(width: Double, height: Double, right: Double, bottom: Double) -> [Spot] {
        let small = height < 360, k = small ? 0.92 : 1.0, ax = width - max(right, 14) - 46 * k, ay = height - max(bottom, 12) - 46 * k
        func at(_ key: Key, _ r: Double, _ dist: Double, _ deg: Double) -> Spot { let a = deg * .pi / 180; return Spot(key: key, x: ax + cos(a) * dist * k, y: ay - sin(a) * dist * k, r: max(22, r * k)) }
        return [Spot(key: .attack, x: ax, y: ay, r: 44 * k), at(.roll, 30, 82, 178), at(.bow, 30, 82, 131), at(.potion, 26, 80, 86), at(.relic(0), 24, 140, 171), at(.relic(1), 24, 140, 148), at(.relic(2), 24, 140, 125)]
    }
}
