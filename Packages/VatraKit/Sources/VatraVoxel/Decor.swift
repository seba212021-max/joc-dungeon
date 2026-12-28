import Foundation

/// Decor mare: elementele unice ale zonelor.
extension ModelLibrary {
    mutating func scenery() {
        // ciupercă uriașă, cu lamele luminoase dedesubt
        single("d_ciuperca", 34, 40, 34, 0.085, pivot: F3(17, 0, 17)) { b in
            for y in 0..<30 { let t = Float(y) / 29, r = 3.6 - 1.7 * t + (y < 4 ? Float(4 - y) * 0.7 : 0), o = 2.2 * sin(t * 2.6); b.ball(17 + o, Float(y) + 0.5, 17, r, 0.8, r, Vox(0xDCCFA8, 0, .bark)) }
            let cx: Float = 18.1
            b.ball(cx, 27, 17, 15.5, 12, 15.5, Vox(0x3E9C86, 0, .leather)); b.box(0, 0, 0, 33, 25, 33, nil, keep: { x, y, z in (Float(x) - 17).magnitude < 6 && (Float(z) - 17).magnitude < 6 })
            for y in 26...27 { for z in 0..<34 { for x in 0..<34 where b[x, y, z] != nil { let dx = Float(x) + 0.5 - cx, dz = Float(z) + 0.5 - 17, r = (dx * dx + dz * dz).squareRoot(); if r < 14.2 { let a = atan2(dz, dx); b[x, y, z] = y == 26 && Int((a + 4) * 9) % 2 == 0 ? nil : Vox(0xA8FFE4, 0.8) } } } }
            for (a, e, r) in [(0.4, 0.55, 2.6), (1.7, 0.75, 2.0), (2.9, 0.5, 3.0), (4.1, 0.8, 1.7), (5.3, 0.55, 2.4), (0.0, 0.05, 2.8)] as [(Float, Float, Float)] { let q = 15 * e, px = cx + cos(a) * q, pz = 17 + sin(a) * q, py = 27 + 12 * (1 - e * e).squareRoot(); b.paint(Vox(0xE8FFF0, 0.55)) { x, y, z in let dx = Float(x) + 0.5 - px, dy = Float(y) + 0.5 - py, dz = Float(z) + 0.5 - pz; return dx * dx + dy * dy + dz * dz < r * r && y > 27 } }
        }
        single("d_roata", 34, 34, 5, 0.052, pivot: F3(17, 17, 2.5)) { b in
            for y in 0..<34 { for x in 0..<34 { let dx = Float(x) - 16.5, dy = Float(y) - 16.5, r = (dx * dx + dy * dy).squareRoot(), a = atan2(dy, dx), tooth = Shade.fract(a / 6.2832 * 12 + 0.5) < 0.5
                if r < (tooth ? 16.8 : 13.8) && r > 10.2 { b.box(x, y, 1, x, y, 3, Vox(r > 12.8 ? 0xA07848 : 0x7C6A60, 0, .metal)) }
                else if r <= 10.2 && r > 4.6 { let s = Shade.fract(a / 6.2832 * 6); if s < 0.2 { b.box(x, y, 1, x, y, 3, Vox(0x6A5C5A, 0, .metal)) } }
                else if r <= 4.6 { b.box(x, y, 0, x, y, 4, r < 2 ? Vox(0xFF8A2A, 0.9) : .bronze()) }
                if r > 10.8, r < 12 { b[x, y, 4] = .bronze() } } }
            for k in 0..<6 { let a = Float(k) * 1.0472 + 0.3; b.ball(16.5 + 12.6 * cos(a), 16.5 + 12.6 * sin(a), 3.5, 0.9, 0.9, 1, .bronze(0xF0B860)) }
        }
        single("d_cristal", 22, 30, 22, 0.08, pivot: F3(11, 1, 11)) { b in
            func spike(_ x0: Float, _ z0: Float, _ dx: Float, _ dz: Float, _ h: Int, _ w: Float, _ c: UInt32) { for y in 0..<h { let t = Float(y) / Float(h), r = w * (t < 0.7 ? 1 - 0.15 * t : (1 - t) / 0.3 * 0.9), cx = x0 + dx * Float(y), cz = z0 + dz * Float(y); for z in 0..<22 { for x in 0..<22 { let ex = abs(Float(x) + 0.5 - cx), ez = abs(Float(z) + 0.5 - cz); if max(ex, ez) <= r && ex + ez < r * 1.55 { b[x, y, z] = Vox(c, 0.16 + 0.22 * (1 - t), .crystal) } } } } }
            spike(11, 11, 0, 0, 29, 3.4, 0xF0A0B4); spike(8, 12, -0.22, 0.1, 20, 2.6, 0xE07C98); spike(14, 9, 0.28, -0.12, 17, 2.4, 0xF4B8B4); spike(12, 15, 0.08, 0.3, 14, 2.2, 0xE48CA8); spike(6, 7, -0.2, -0.25, 11, 1.8, 0xEEA4B8); spike(15, 14, 0.3, 0.2, 9, 1.6, 0xD87094)
        }
        // colț de piatră care țâșnește din podea
        single("d_piatra", 13, 22, 13, 0.05, pivot: F3(6.5, 1, 6.5)) { b in b.tube(F3(6.5, 0, 6.5), F3(7.5, 20, 6), 4.4, 0.8, Vox(0x8A828E, 0, .plain)); b.tube(F3(3.5, 0, 8), F3(2, 11, 9), 2.8, 0.7, Vox(0x746C78, 0, .plain)); b.tube(F3(9.5, 0, 9), F3(11.5, 9, 10), 2.4, 0.7, Vox(0x9A929E, 0, .plain)); b.paint(Vox(0xFFB04A, 0.8)) { x, y, z in y < 12 && hash(x / 2, y / 3, z / 2) > 0.95 } }
        // ciob de lespede care plutește, cu dedesubtul rupt
        single("d_ciob", 20, 14, 20, 0.08, pivot: F3(10, 7, 10)) { b in
            for y in 0..<14 { let t = Float(y) / 13, r = 1.5 + 8 * t * t.squareRoot(); for z in 0..<20 { for x in 0..<20 { let dx = abs(Float(x) - 9.5), dz = abs(Float(z) - 9.5); if max(dx, dz) < r - 2.2 * hash(x / 2, z / 2, y / 3) { b[x, y, z] = Vox(y > 11 ? 0x8E84C8 : hash(x, y, z) > 0.5 ? 0x5A5088 : 0x4A4276, 0, .plain) } } } }
            b.paint(Vox(0xD08AFF, 0.9)) { x, y, z in y == 13 && (abs(x - 10) + abs(z - 10) == 5 || (x == 10 && abs(z - 10) < 3) || (z == 10 && abs(x - 10) < 3)) }
            b.paint(Vox(0xB070FF, 0.7)) { x, y, z in y < 11 && hash(x / 2, y / 3, z / 2) > 0.93 }
        }
        for (i, rows) in ["..###.. .#...#. #..#..# #.###.# #..#..# .#...#. ..###..", "#.....# ##...## .#.#.#. ..###.. .#.#.#. ##...## #.....#", "...#... ..#.#.. .#.#.#. #.#.#.# .#.#.#. ..#.#.. ...#...", "####### ......# .####.# .#..#.# .#.##.# .#....# .######"].enumerated() {
            single("d_runa\(i)", 9, 9, 2, 0.075, pivot: F3(4.5, 4.5, 1)) { b in for (y, r) in rows.split(separator: " ").enumerated() { for (x, c) in r.enumerated() where c == "#" { b.box(x + 1, 7 - y, 0, x + 1, 7 - y, 1, Vox(0xE2B4FF, 0.95)) } } }
        }
    }
}
