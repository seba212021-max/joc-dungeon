import Foundation
import VatraCore

/// Harta adâncurilor: o secțiune prin pământ, cu câte un strat pentru fiecare zonă și un drum săpat prin toate.
public enum DepthMap {
    public static let zones = Theme.zones
    /// Centrul camerei fiecărei zone, ca fracțiuni din imagine. Drumul șerpuiește de la un perete la altul.
    public static let nodes: [SIMD2<Float>] = zones.indices.map { SIMD2($0 % 2 == 0 ? 0.36 : 0.64, (Float($0) + 0.5) / Float(zones.count)) }

    private static func bez(_ a: SIMD2<Float>, _ b: SIMD2<Float>, _ t: Float) -> SIMD2<Float> { let c = SIMD2(b.x, a.y), u = 1 - t; let p: SIMD2<Float> = a * (u * u), q: SIMD2<Float> = c * (2 * u * t), r: SIMD2<Float> = b * (t * t); return p + q + r }
    /// Punctele drumului dintre intrare și ultima zonă, în pixeli.
    static func road(_ w: Int, _ h: Int) -> [SIMD2<Float>] {
        let s = SIMD2<Float>(Float(w), Float(h)); var out: [SIMD2<Float>] = []
        for (a, b) in zip([SIMD2<Float>(0.04, -0.02)] + nodes, nodes) { for k in 0..<40 { out.append(bez(a, b, Float(k) / 40) * s) } }
        return out + [nodes[nodes.count - 1] * s]
    }
    public static func image(_ w: Int, _ h: Int) -> Bitmap {
        let path = road(w, h), themes = zones.map(Theme.of), band = Float(h) / Float(zones.count)
        // motive mici pentru fiecare strat
        let motifs = ["..###.. .#####. ####### .#.#.#. ...#... ...#... ..###..", "...#... ...#... ..###.. ..###.. .#####. .#####. ..###..", "...#... ..##... ..###.. .####.. .#####. #.###.# #.###.#", "..#.#.. .#####. ##...## .#.#.#. ##...## .#####. ..#.#..", "...#... ..#.#.. .#...#. #..#..# .#...#. ..#.#.. ...#...",
                      "...#... .#.#.#. ..###.. ####### ..###.. .#.#.#. ...#...", "..###.. .#...#. #.....# #.....# .#...#. ..###.. .......", "##...## #.#.#.# #..#..# #..#..# #..#..# ##.#.## ..###..", "..###.. .#.#.#. #..#..# #..##.# #.....# .#...#. ..###..", ".##.##. #..#..# #.....# .#.#.#. ..#.#.. ...#... ......."].map { $0.split(separator: " ").map(Array.init) }
        var spots: [(x: Int, y: Int, z: Int)] = []
        for z in zones.indices { for k in 0..<max(3, w / 42) { let x = Int((Float(k) + 0.2 + 0.6 * hash(k, z, 3)) * Float(w) / Float(max(3, w / 42))), y = Int(band * (Float(z) + 0.22 + 0.56 * hash(k, z, 8))); let p = SIMD2<Float>(Float(x), Float(y)); if !path.contains(where: { let d = $0 - p; return d.x * d.x + d.y * d.y < 700 }), !(z % 2 == 0 ? Float(x) < Float(w) * nodes[z].x : Float(x) > Float(w) * nodes[z].x) { spots.append((x, y, z)) } } }
        // distanța până la drum se caută doar printre punctele apropiate pe înălțime
        let reach: Float = 34; var rows = [[Int]](repeating: [], count: h)
        for (i, p) in path.enumerated() { for y in max(0, Int(p.y - reach))...max(0, min(h - 1, Int(p.y + reach))) where y < h { rows[y].append(i) } }
        return UIArt.paint(w, h) { x, y in
            let fx = Float(x), fy = Float(y), wave = 9 * (Shade.vn(fx * 0.035, 3) - 0.5) + 4 * (Shade.vn(fx * 0.12, 7) - 0.5), zf = max(0, min(Float(zones.count) - 0.001, (fy + wave) / band)), z = Int(zf), t = themes[z], inside = zf - Float(z)
            // roca stratului: benzi, blocuri și fire de minereu
            let n = Shade.vn(fx * 0.045 + Float(z) * 9, fy * 0.11), g = hash(x, y, 2), cell = hash(x / 9 + (y / 7 % 2) * 40, y / 7, z), seam = (y % 7 == 0 || (x + (y / 7 % 2) * 4) % 9 == 0)
            var c = mix(t.wall, t.floor, n) * (0.20 + 0.13 * cell + 0.05 * g) * (seam ? 0.72 : 1)
            if inside < 0.045 { c = t.accent * 0.10 } else if inside < 0.09 { c *= 1.5 }
            for s in spots where s.z == z && abs(x - s.x) < 8 && abs(y - s.y) < 8 { let i = (x - s.x + 7) / 2, j = (y - s.y + 7) / 2; if i >= 0, j >= 0, i < 7, j < 7, motifs[z][j][i] == "#" { c = mix(c, t.accent, 0.42 + 0.12 * Float(6 - j) / 6) } }
            // drumul: tunel luminat, camere mari la fiecare oprire
            var d: Float = 999, at = 0
            for i in rows[min(h - 1, max(0, y))] { let p = path[i], v = p - SIMD2<Float>(fx, fy), q = (v.x * v.x + v.y * v.y).squareRoot(); if q < d { d = q; at = i } }
            var room: Float = 999; for q in nodes { let v = SIMD2<Float>((q.x * Float(w) - fx) * 0.62, q.y * Float(h) - fy); room = min(room, (v.x * v.x + v.y * v.y).squareRoot()) }
            let rough = 5 * (Shade.vn(fx * 0.16, fy * 0.16) - 0.5), e = min(d + rough - 7.5, room + rough - band * 0.40)
            if e < 0 { let k = smooth(0, -9, e); c = mix(t.fog * 0.55, t.mist * 0.34 + t.light * 0.05, k); if hash(x / 2, y / 2, 5) > 0.97 { c *= 1.4 } }
            else if e < 1.6 { c = t.floor * 0.9 } else if e < 3 { c = t.wall * 0.12 } else { c += t.light * (0.05 * smooth(22, 0, e)) }
            // urme de pași în lumina jarului
            if d < 1.5, room > band * 0.42, at % 7 < 3 { c = F3(1, 0.62, 0.22) }
            let edge = min(min(fx, Float(w) - fx), min(fy, Float(h) - fy)); c *= 0.6 + 0.4 * smooth(0, 14, edge)
            return F4(min(1, max(0, c.x)).squareRoot(), min(1, max(0, c.y)).squareRoot(), min(1, max(0, c.z)).squareRoot(), 1)
        }
    }
}
