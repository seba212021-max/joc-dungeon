import Foundation

/// Materialele jocului. Fiecare are 32×32 pixeli, culoare proprie, relief, luciu și strălucire, în trei variante.
public enum Layer: UInt8, CaseIterable, Sendable {
    case plain, stone, brick, moss, planks, salt, basalt, crystal, tiles, dirt, cracked, liquid, lava, metal, grass, rune
    case flagstone, ivy, wetBrick, algae, saltBrick, slag, iron, nightSlab, nightBrick, cobble, carpet, cloth, leather, bronze, skin, bark, scale, fur, ember
    public static let variants = 3
    /// Indexul feliei din textură; varianta se alege după un număr oarecare.
    public func slice(_ v: Int = 0) -> UInt8 { rawValue * UInt8(Self.variants) + UInt8(((v % Self.variants) + Self.variants) % Self.variants) }
}

/// Un pixel de material: culoare (0,8 = neutru), strălucire, înălțime, luciu.
struct Texel { var c = F3(repeating: 0.8), glow: Float = 0, h: Float = 0.5, gloss: Float = 0.1 }

public enum Textures {
    public static let size = 32
    public static let count = Layer.allCases.count * Layer.variants

    /// Zgomot de valoare neted, continuu la margini; `c` = celule pe latură.
    static func noise(_ x: Float, _ y: Float, _ c: Int, _ s: Int) -> Float {
        let fx = x / Float(size) * Float(c), fy = y / Float(size) * Float(c), ix = Int(fx.rounded(.down)), iy = Int(fy.rounded(.down))
        func q(_ a: Int, _ b: Int) -> Float { hash(((a % c) + c) % c, ((b % c) + c) % c, s) }
        let u = fx - Float(ix), v = fy - Float(iy), us = u * u * (3 - 2 * u), vs = v * v * (3 - 2 * v)
        return mix(mix(q(ix, iy), q(ix + 1, iy), us), mix(q(ix, iy + 1), q(ix + 1, iy + 1), us), vs)
    }
    /// Celule Voronoi continue la margini: distanța până la muchie și numărul celulei.
    static func cells(_ x: Float, _ y: Float, _ c: Int, _ s: Int, jitter: Float = 0.8) -> (edge: Float, id: Int, center: Float) {
        let fx = x / Float(size) * Float(c), fy = y / Float(size) * Float(c), ix = Int(fx.rounded(.down)), iy = Int(fy.rounded(.down))
        var d1: Float = 9, d2: Float = 9, id = 0
        for j in -1...1 { for i in -1...1 {
            let a = ix + i, b = iy + j, wa = ((a % c) + c) % c, wb = ((b % c) + c) % c
            let px = Float(a) + 0.5 + (hash(wa, wb, s) - 0.5) * jitter, py = Float(b) + 0.5 + (hash(wa, wb, s + 1) - 0.5) * jitter
            let d = ((px - fx) * (px - fx) + (py - fy) * (py - fy)).squareRoot()
            if d < d1 { d2 = d1; d1 = d; id = wb * c + wa } else if d < d2 { d2 = d }
        } }
        return (d2 - d1, id, d1)
    }

    /// Un material, pixel cu pixel. Rândul 0 e jos (pereți) sau spre cameră (podele).
    static func texel(_ l: Layer, _ x: Int, _ y: Int, _ v: Int) -> Texel {
        let s = Int(l.rawValue) * 131 + v * 17, n = size, X = Float(x) + 0.5, Y = Float(y) + 0.5
        let grain = hash(x + s, y, 1), n4 = noise(X, Y, 4, s), n8 = noise(X, Y, 8, s + 3)
        var t = Texel()
        func set(_ h: UInt32, _ k: Float = 1) { t.c = hex(h) * k }
        /// Blocuri zidite: rosturi, muchii luminate, ciobituri.
        func masonry(_ rows: Int, _ cols: Int, _ base: UInt32, _ alt: UInt32, _ joint: UInt32, gloss: Float, bevel: Float = 0.25) {
            let rh = n / rows, cw = n / cols, row = y / rh, off = row % 2 == 0 ? 0 : cw / 2, xx = (x + off + (v * 5)) % n, col = xx / cw
            let ly = y % rh, lx = xx % cw, id = hash(col + s, row, 7), wob = hash(col * 7 + lx / 3, row * 5 + ly / 3, s) > 0.86 ? 1 : 0
            let e = min(min(lx, cw - 1 - lx), min(ly, rh - 1 - ly))
            if e <= 0 + wob - (hash(col, row, s + 5) > 0.75 ? 1 : 0) && e < 2 && (lx == 0 || ly == 0 || wob == 1) { set(joint, 0.8 + 0.4 * grain); t.h = 0.05; t.gloss = 0.02; return }
            t.c = mix(hex(base), hex(alt), id) * (0.84 + 0.22 * n8 + 0.12 * grain)
            if ly >= rh - 2 { t.c *= 1 + bevel }; if ly <= 1 { t.c *= 1 - bevel }
            t.h = 0.62 + 0.25 * id + 0.12 * n8 - (e < 2 ? 0.15 : 0); t.gloss = gloss * (0.6 + 0.8 * n4)
        }
        func crack(_ p: Float, _ w: Float = 0.05) -> Bool { let k = cells(X + 3 * n8, Y + 3 * n4, 2, s + 11); return k.edge < w && noise(X, Y, 4, s + 21) < p }
        switch l {
        case .plain: t.c = F3(repeating: 0.8 * (0.955 + 0.09 * grain)); t.h = 0.5 + 0.1 * grain; t.gloss = 0.12
        case .stone: // blocuri cioplite de galerie
            masonry(2, v == 2 ? 1 : 2, 0x7C8A80, 0x66756E, 0x2E3B35, gloss: 0.12)
            if crack(0.5) { t.c *= 0.5; t.h -= 0.35 }
            if n4 > 0.66, n8 > 0.4 { t.c = mix(t.c, hex(0x5E8A50), 0.55); t.gloss = 0.03 }
        case .brick: masonry(4, 2, 0x6C8496, 0x56707F, 0x263844, gloss: 0.3)
        case .wetBrick:
            masonry(4, 2, 0x55788C, 0x44657C, 0x18303E, gloss: 0.75)
            if noise(X, Y * 0.3, 8, s + 2) > 0.66 { t.c = mix(t.c, hex(0x2E6E62), 0.5); t.gloss = 0.9 }
        case .nightBrick:
            masonry(4, 2, 0x655C94, 0x504880, 0x1E1838, gloss: 0.3)
            if v == 2, abs(X - 16) < 4, abs(Y - 20) < 4, abs(X - 16) + abs(Y - 20) > 3 { t.c = hex(0xC070FF); t.glow = 0.55 }
        case .saltBrick: // straturi de sare, linii ondulate
            let w = Y + 2.5 * sin(X * 0.39 + Float(v) * 2) + 3 * n4, band = Int(w / 4), id = hash(band + 40, s)
            t.c = mix(hex(0x6E4960), hex(0x87697C), id) * (0.80 + 0.16 * n8 + 0.08 * grain); t.h = 0.4 + 0.4 * id
            if w.truncatingRemainder(dividingBy: 4) < 0.9 { t.c *= 0.8; t.h -= 0.2 }
            if grain > 0.985 { t.c = F3(0.86, 0.72, 0.78); t.gloss = 1 } else { t.gloss = 0.35 }
            if crack(0.4, 0.035) { t.c *= 0.62 }
        case .moss, .algae:
            let k = n8 * 0.55 + n4 * 0.45, a: UInt32 = l == .moss ? 0x2C4A2C : 0x1B4C48, b: UInt32 = l == .moss ? 0x5F8A42 : 0x3F8C7A
            t.c = mix(hex(a), hex(b), k * k * 1.3 + 0.2 * grain); t.h = 0.35 + 0.5 * k; t.gloss = l == .moss ? 0.03 : 0.6
            if grain > 0.95 { t.c *= 1.28 }; if grain < 0.07 { t.c *= 0.7 }
            if l == .moss, v == 1, hash(x / 2 + s, y / 2, 5) > 0.99 { set(0xB8B060) }
        case .ivy: // blocuri acoperite de frunze
            masonry(2, 2, 0x73837A, 0x5F6F66, 0x2A3832, gloss: 0.1)
            let k = cells(X, Y, 8, s + 4)
            if noise(X, Y, 4, s + 9) + 0.25 * noise(X, Y, 2, s + 1) > 0.58 { t.c = mix(hex(0x2C5230), hex(0x5F9446), hash(k.id, s)) * (k.edge < 0.12 ? 0.55 : 0.95 + 0.2 * grain); t.h = 0.9; t.gloss = 0.12 }
        case .planks:
            let r = y / 8, off = (r * 13 + v * 7) % n, id = hash(r + s, (x + off) / 26, 2)
            t.c = mix(hex(0x7A5230), hex(0xA87648), id) * (0.82 + 0.14 * noise(X * 0.3, Y * 4, 8, s) + 0.12 * hash(x / 6, y, s)); t.h = 0.6 + 0.2 * id; t.gloss = 0.1
            if y % 8 == 7 { t.c *= 1.18 }; if y % 8 == 0 { t.c *= 0.38; t.h = 0.05 }
            if (x + off) % 26 == 0 { t.c *= 0.4; t.h = 0.1 }; if (x + off) % 26 == 3 && (y % 8 == 2 || y % 8 == 5) { t.c = hex(0x3A3038); t.gloss = 0.7 }
        case .salt: // sare bătătorită
            let k = cells(X, Y, 3, s)
            t.c = mix(hex(0x583D52), hex(0x755A6C), 0.5 * hash(k.id, s) + 0.4 * n8 + 0.1 * grain); t.h = 0.45 + 0.3 * n8; t.gloss = 0.3
            if k.edge < 0.06 { t.c *= 0.72; t.h = 0.1 }; if grain > 0.988 { t.c = F3(0.86, 0.72, 0.78); t.gloss = 1 }
        case .basalt: // lespezi neregulate
            let k = cells(X, Y, 3, s)
            t.c = mix(hex(0x4E464E), hex(0x6E6168), hash(k.id, s) * 0.8 + 0.25 * n8) * (0.9 + 0.16 * grain); t.h = 0.5 + 0.25 * hash(k.id, s) + 0.1 * n8; t.gloss = 0.28
            if k.edge < 0.09 { t.c = hex(0x221B20); t.h = 0.03; t.gloss = 0 } else if k.edge < 0.2 { t.c *= 1.14 }
        case .slag:
            masonry(2, 2, 0x5A4E58, 0x463C46, 0x1B1418, gloss: 0.3, bevel: 0.18)
            if v == 1, crack(0.6, 0.07) { t.c = hex(0xFF7A22); t.glow = 0.8; t.h = 0.1 }
        case .iron: // plăci de fontă nituite
            let e = min(min(x, n - 1 - x), min(y, n - 1 - y))
            t.c = hex(0x5E5862) * (0.86 + 0.12 * n8 + 0.08 * hash(x, y / 6, s)); t.h = 0.6; t.gloss = 0.75
            if e == 0 { t.c *= 0.4; t.h = 0.1 } else if y == n - 2 || x == 1 { t.c *= 1.35 }
            let rx = min(abs(x - 5), abs(x - 26)), ry = min(abs(y - 5), abs(y - 26)); if rx <= 1 && ry <= 1 { t.c = hex(rx + ry == 0 ? 0xA69AA0 : 0x7C7278); t.h = 0.95 }
            if n4 > 0.7 { t.c = mix(t.c, hex(0x8A4A2A), 0.45); t.gloss = 0.2 }
            if v == 1, y > 11, y < 20, (x + y) % 8 < 4 { t.c = mix(t.c, hex(0xD9922E), 0.5) }
        case .crystal:
            let f = (Int(X + Y * 0.5) / 5 + Int(Y * 0.25)) % 3
            t.c = F3(repeating: [0.50, 0.70, 0.92][f] + 0.06 * grain); t.h = 0.3 + 0.25 * Float(f); t.gloss = 1; t.glow = f == 2 ? 0.25 : 0.05
        case .tiles: // dale ude
            let half = v == 1 ? 32 : 16, lx = x % half, ly = y % half, id = hash(x / half + s, y / half), e = min(min(lx, half - 1 - lx), min(ly, half - 1 - ly))
            t.c = mix(hex(0x5F8494), hex(0x7DA3AE), id * 0.7 + 0.3 * n4) * (0.88 + 0.14 * n8 + 0.08 * grain); t.h = 0.6 + 0.15 * id; t.gloss = 0.55 + 0.35 * n4
            if lx == 0 || ly == 0 { t.c = hex(0x1D3A48); t.h = 0.02; t.gloss = 0.9 } else if e == 1 { t.c *= ly == half - 2 ? 1.22 : 1.05 }
            if crack(0.45) { t.c *= 0.55; t.h = 0.15 }
        case .flagstone: // dale mari de galerie, sparte
            let k = cells(X, Y, v == 1 ? 2 : 3, s, jitter: 0.62), id = hash(k.id, s, 3)
            t.c = mix(hex(0x83775F), hex(0xA2967A), id) * (0.86 + 0.18 * n8 + 0.1 * grain); t.h = 0.6 + 0.25 * id; t.gloss = 0.14
            if k.edge < 0.1 { t.c = hex(0x3C3A2A) * (0.8 + 0.5 * grain); t.h = 0.02 } else if k.edge < 0.2 { t.c *= 1.12 }
            if crack(0.42, 0.04) { t.c *= 0.6; t.h -= 0.3 }
        case .nightSlab:
            let e = min(min(x, n - 1 - x), min(y, n - 1 - y)), a = abs(X - 16), b = abs(Y - 16)
            t.c = mix(hex(0x5A5486), hex(0x6E67A0), n4) * (0.88 + 0.16 * n8 + 0.08 * grain); t.h = 0.65; t.gloss = 0.4
            if x == 0 || y == 0 { t.c = hex(0x1C1636); t.h = 0.02 } else if e == 1 { t.c *= 1.2 }
            if v == 1 { let r = (a * a + b * b).squareRoot(); if abs(r - 10) < 0.9 || (a + b < 5 && a + b > 3) || (min(a, b) < 0.9 && r > 5 && r < 10) { t.c = hex(0xB478FF); t.glow = 0.42; t.h = 0.3 } }
            if v != 1, crack(0.5) { t.c *= 0.5; t.h = 0.2 }
        case .cobble: // cărare de pietre rotunde
            let k = cells(X, Y, 5, s, jitter: 0.7), id = hash(k.id, s)
            t.c = mix(F3(0.3, 0.27, 0.24), F3(0.56, 0.5, 0.43), id) * (1.12 - 0.5 * k.center) * (0.92 + 0.14 * grain); t.h = 0.9 - 0.6 * k.center; t.gloss = 0.2
            if k.edge < 0.13 { t.c = F3(0.1, 0.085, 0.07); t.h = 0 }
        case .carpet: // variante: vișiniu, indigo, verde
            let w = abs(x % 16 - 8) + abs(y % 16 - 8), m = [hex(0x8E2F2A), hex(0x4B2E94), hex(0x3F6A48)][v], g = [hex(0xE8B050), hex(0xC79AF4), hex(0xE2CE84)][v]
            t.c = m * (0.85 + 0.2 * hash(x, y / 2, s)); if w == 6 { t.c = g * 0.9 } else if w < 2 { t.c = g } else if w == 3 { t.c = m * 0.65 }
            t.h = 0.75 + 0.2 * Float((x + y) % 2); t.gloss = 0.02
        case .dirt:
            t.c = mix(hex(0x4A3E30), hex(0x7C694C), 0.55 * n8 + 0.3 * n4 + 0.15 * grain); t.h = 0.25 + 0.35 * n8; t.gloss = 0.04
            let k = cells(X, Y, 6, s + 5); if hash(k.id, s) > 0.88, k.center < 0.25 { t.c = hex(0x8E8470) * (1.1 - k.center); t.h = 0.85 }
        case .cracked: // zid slăbit: fisuri adânci cu licăr
            masonry(2, 2, 0x9A948A, 0x827A70, 0x2A241E, gloss: 0.1)
            let k = cells(X, Y, 3, s + 2, jitter: 1); if k.edge < 0.1 { t.c = hex(0xFFB04A); t.glow = 0.35; t.h = 0 } else if k.edge < 0.2 { t.c *= 0.5; t.h = 0.2 }
        case .liquid: t.c = F3(repeating: 0.6 + 0.4 * n8); t.h = n8 * 0.5 + n4 * 0.5; t.gloss = 1
        case .lava: // crustă cu fisuri: strălucirea e în `glow`
            let k = cells(X + 2 * n8, Y + 2 * n4, 3, s, jitter: 0.95), id = hash(k.id, s)
            t.c = mix(hex(0x2A1614), hex(0x54302A), id * 0.6 + 0.4 * grain * n8 + 0.1); t.h = 0.7; t.gloss = 0.35
            let g = 1 - smooth(0.04, 0.26, k.edge); t.glow = g; if g > 0.05 { t.c = mix(t.c, hex(0xFF5A12), g); t.h = 0.7 - 0.6 * g }
        case .metal:
            t.c = F3(repeating: 0.78 + 0.1 * hash(x / 7, y, s) + 0.06 * n8); t.h = 0.5 + 0.12 * hash(x / 7, y, s); t.gloss = 0.95
            if hash(x / 2, y / 2, s + 4) > 0.965 { t.c *= 0.7 }
        case .bronze:
            let k = cells(X, Y, 6, s); t.c = F3(0.82, 0.8, 0.76) * (0.9 + 0.22 * k.center + 0.06 * grain); t.h = 0.4 + 0.5 * k.center; t.gloss = 0.85; if n4 > 0.74 { t.c = mix(t.c, F3(0.35, 0.72, 0.6), 0.35) }
        case .cloth: t.c = F3(repeating: (x + y) % 2 == 0 ? 0.76 : 0.85) * (0.92 + 0.12 * n4); t.h = (x + y) % 2 == 0 ? 0.4 : 0.6; t.gloss = 0.02
        case .leather: t.c = F3(repeating: 0.7 + 0.18 * n8 + 0.06 * grain); t.h = 0.4 + 0.4 * n8; t.gloss = 0.3; if cells(X, Y, 5, s).edge < 0.08 { t.c *= 0.82 }
        case .skin: t.c = F3(repeating: 0.8 + 0.05 * n4 - 0.03 * grain); t.h = 0.5; t.gloss = 0.16
        case .bark: let k = noise(X * 1.5, Y * 0.35, 8, s); t.c = F3(repeating: 0.58 + 0.42 * k); t.h = k; t.gloss = 0.05; if k < 0.24 { t.c *= 0.55 }
        case .scale: let ry = y / 4, lx = (x + (ry % 2) * 3) % 6, ly = y % 4; t.c = F3(repeating: ly == 0 || lx == 0 ? 0.55 : ly == 3 ? 0.98 : 0.8); t.h = ly == 0 ? 0.2 : 0.7; t.gloss = 0.7
        case .fur: let k = hash(x + s, y / 3); t.c = F3(repeating: 0.66 + 0.28 * k); t.h = k; t.gloss = 0.05
        case .ember: t.c = F3(repeating: 0.75 + 0.3 * n8); t.h = 0.5; t.gloss = 0.1
        case .grass:
            t.c = mix(hex(0x3F6236), hex(0x7FA452), 0.4 * n4 + 0.35 * n8 + 0.25 * hash(x + s, y / 3)); t.h = 0.35 + 0.4 * n8; t.gloss = 0.03
            if hash(x + s, y / 4, 2) > 0.93 { t.c *= 1.4 }; if v == 2, hash(x / 2 + s, y / 2, 9) > 0.98 { set(0xF0E4B8) }
        case .rune:
            t.c = hex(0x8A84A8) * (0.8 + 0.2 * n8); let a = abs(X - 16), b = abs(Y - 16); if abs(a + b - 12) < 1.2 || (a < 1 && b < 8) || (b < 1 && a < 8) { t.c = F3(1, 1, 1); t.glow = 0.8 }
        }
        return t
    }

    /// Culoarea (rgb, strălucire) și suprafața (normală x/y, luciu, înălțime) pentru fiecare felie.
    public struct Slice: Sendable { public var color: [UInt8], surface: [UInt8] }
    static func make(_ l: Layer, _ v: Int) -> Slice {
        let n = size
        var t: [Texel] = []; t.reserveCapacity(n * n)
        for y in 0..<n { for x in 0..<n { t.append(texel(l, x, y, v)) } }
        var c = [UInt8](repeating: 0, count: n * n * 4), q = c
        for y in 0..<n { for x in 0..<n {
            let i = y * n + x, e = t[i]
            func h(_ a: Int, _ b: Int) -> Float { t[((b + n) % n) * n + (a + n) % n].h }
            let dx = (h(x - 1, y) - h(x + 1, y)) * 0.9, dy = (h(x, y - 1) - h(x, y + 1)) * 0.9, k = 1 / (1 + dx * dx + dy * dy).squareRoot()
            // rădăcină pătrată: păstrează tonurile închise pe 8 biți; 1,5 = plafon
            for m in 0..<3 { c[i * 4 + m] = byte((min(1.5, max(0, e.c[m])) / 1.5).squareRoot()) }
            c[i * 4 + 3] = byte(e.glow)
            q[i * 4] = byte(dx * k * 0.5 + 0.5); q[i * 4 + 1] = byte(dy * k * 0.5 + 0.5); q[i * 4 + 2] = byte(e.gloss); q[i * 4 + 3] = byte(e.h)
        } }
        return Slice(color: c, surface: q)
    }
    /// Toate feliile, în ordinea din `Layer.slice`.
    public static let all: [Slice] = {
        var out = [Slice?](repeating: nil, count: count)
        let lock = NSLock()
        #if os(watchOS)
        for k in 0..<count { out[k] = make(Layer(rawValue: UInt8(k / Layer.variants))!, k % Layer.variants) }
        #else
        DispatchQueue.concurrentPerform(iterations: count) { k in let s = make(Layer(rawValue: UInt8(k / Layer.variants))!, k % Layer.variants); lock.lock(); out[k] = s; lock.unlock() }
        #endif
        return out.map { $0! }
    }()
}
