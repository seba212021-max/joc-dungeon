import Foundation
import VatraCore

/// Fundalul unei arene de ceas: culoarea luminată, relieful pentru lumina vie și bucățile care pot sta în fața personajelor.
public struct Stage: Sendable {
    /// Pixeli pe unitate de lume. Ecranul ceasului are 2 pixeli pe punct, deci un pixel de imagine = un pixel de ecran.
    public static let scale: Float = 64
    /// Ce știe jocul despre imagini, lângă ele.
    public struct Info: Codable, Sendable {
        public var width: Int, height: Int, x: Double, y: Double // mărimea și punctul din lume din mijlocul imaginii
        public var pieces: [Piece] = [], lamps: [Lamp] = []
        /// Cât de înalt e zidul sau stâlpul de pe fiecare pătrat (0 = se poate trece), pentru umbrele din modul Calitate.
        public var tops: [Float] = [], across = 0
        public init(width: Int, height: Int, x: Double, y: Double) { self.width = width; self.height = height; self.x = x; self.y = y }
    }
    /// Un stâlp sau un zid jos: `x, y` în foaia de decupaje, `bx, by` în fundal, `depth` ca la personaje.
    public struct Piece: Codable, Sendable { public var x: Int, y: Int, w: Int, h: Int, bx: Int, by: Int, depth: Double }
    public struct Lamp: Codable, Sendable { public var x: Double, y: Double, h: Double, r: Double, g: Double, b: Double, radius: Double }
    /// `deep` = înălțimea fiecărui punct, în roșu: (y + 0,5) / 4.
    public var color: Bitmap, relief: Bitmap, cutouts: Bitmap, deep = Bitmap(1, 1), info: Info

    /// Decupajele încap într-o foaie de lățimea asta.
    static let sheet = 1024
    public static func bake(_ s: GameSim, supersample ss: Int = 2, margin: Float = 3) -> Stage {
        let d = s.dungeon, k = scale, c = Vec2(Double(d.width) / 2, Double(d.height) / 2)
        let W = Int((Float(d.width + d.height) * 0.7071 + margin * 2) * k) / 8 * 8, H = Int((Float(d.width + d.height) * abs(Iso.up.x) + margin * 2 + 2) * k) / 8 * 8
        let ctr = F3(Float(c.x), 0, Float(c.y)), eye = ctr + Iso.dir * 40, vp = Mat4.ortho(Float(W) / k, Float(H) / k, near: 1, far: 80) * Mat4.look(from: eye, to: ctr)
        let sun = normalize(F3(0.30, 1, 0.62)), sm = Mat4.ortho(34, 34, near: 1, far: 60) * Mat4.look(from: ctr + sun * 30, to: ctr)
        let comp = SceneComposer(s), f = comp.backdrop(viewProj: vp, shadow: sm, eye: eye, center: ctr)
        let big = SoftwareRenderer.render(f, chunks: comp.chunks, width: W * ss, height: H * ss, shadowSize: 2048)
        let rel = SoftwareRenderer.buffer(f, chunks: comp.chunks, width: W, height: H, pass: .relief), place = SoftwareRenderer.buffer(f, chunks: comp.chunks, width: W, height: H, pass: .place)
        var img = Bitmap(W, H), dat = Bitmap(W, H), deep = Bitmap(W, H), mean = F3.zero, n: Float = 0
        for y in 0..<H { for x in 0..<W {
            var q = F3.zero
            for j in 0..<ss { for i in 0..<ss { let t = ((y * ss + j) * W * ss + x * ss + i) * 4; q += F3(Float(big.data[t]), Float(big.data[t + 1]), Float(big.data[t + 2])) } }
            q /= Float(ss * ss); let i = y * W + x, p = place[i], r = rel[i]
            for e in 0..<3 { img.data[i * 4 + e] = UInt8(min(255, q[e])) }; img.data[i * 4 + 3] = 255
            dat.data[i * 4] = byte(r.x * 0.5 + 0.5); dat.data[i * 4 + 1] = byte(r.y * 0.5 + 0.5); dat.data[i * 4 + 2] = byte(r.z); dat.data[i * 4 + 3] = 255
            let tall = byte(((p.w > 0 ? p.y : 0) + 0.5) / 4); for e in 0..<3 { deep.data[i * 4 + e] = tall }; deep.data[i * 4 + 3] = 255
            if floor(p, r) { mean += q; n += 1 }
        } }
        // podeaua se liniștește, ca personajele să iasă în față; pereții și decorul rămân bogate
        mean /= max(1, n)
        for i in 0..<(W * H) where floor(place[i], rel[i]) { for e in 0..<3 { img.data[i * 4 + e] = UInt8(min(255, (Float(img.data[i * 4 + e]) * 0.72 + mean[e] * 0.28) * 0.9)) } }
        var o = Stage(color: img, relief: dat, cutouts: Bitmap(sheet, 8), deep: deep, info: Info(width: W, height: H, x: c.x, y: c.y))
        o.cut(d, place)
        var high = Array(repeating: [Float](), count: d.width * d.height)
        for p in place where p.w > 0 && p.y > 0.04 { let x = Int((p.x - 0.002).rounded(.down)), y = Int((p.z - 0.002).rounded(.down)); if x >= 0, y >= 0, x < d.width, y < d.height, !d[x, y].walkable, d[x, y] != .liquid { high[y * d.width + x].append(p.y) } }
        o.info.across = d.width; o.info.tops = high.map { l in l.isEmpty ? 0 : (l.sorted()[l.count * 4 / 5] * 100).rounded() / 100 }
        o.info.lamps = comp.lamps.map { Lamp(x: Double($0.p.x), y: Double($0.p.z), h: Double($0.p.y), r: Double($0.c.x), g: Double($0.c.y), b: Double($0.c.z), radius: Double($0.r)) }
        return o
    }
    private static func floor(_ p: F4, _ r: F4) -> Bool { p.w > 0 && abs(p.y) < 0.06 && r.z < 0.4 }

    /// Stâlpii și zidurile joase devin imagini separate, desenate la adâncimea lor.
    private mutating func cut(_ d: Dungeon, _ place: [F4]) {
        var box: [Int: (Int, Int, Int, Int)] = [:], owner = Array(repeating: Int32(-1), count: place.count)
        for i in place.indices where place[i].w > 0 && place[i].y > 0.04 {
            let p = place[i], tx = Int((p.x - 0.002).rounded(.down)), ty = Int((p.z - 0.002).rounded(.down)); guard tx >= 0, ty >= 0, tx < d.width, ty < d.height else { continue }
            let t = d[tx, ty]; guard t == .pillar || ((t == .wall || t == .cracked) && (d[tx - 1, ty].walkable || d[tx, ty - 1].walkable || d[tx - 1, ty - 1].walkable)) else { continue }
            let k = ty * d.width + tx, x = i % color.width, y = i / color.width; owner[i] = Int32(k)
            let b = box[k] ?? (x, y, x, y); box[k] = (min(b.0, x), min(b.1, y), max(b.2, x), max(b.3, y))
        }
        var px = 0, py = 0, row = 0
        for (k, b) in box.sorted(by: { ($0.value.3 - $0.value.1, $0.key) > ($1.value.3 - $1.value.1, $1.key) }) {
            let w = b.2 - b.0 + 1, h = b.3 - b.1 + 1; if px + w > Self.sheet { px = 0; py += row + 2; row = 0 }
            info.pieces.append(Piece(x: px, y: py, w: w, h: h, bx: b.0, by: b.1, depth: Double(k % d.width + k / d.width) + 1)); px += w + 2; row = max(row, h)
        }
        cutouts = Bitmap(Self.sheet, max(8, (py + row + 7) / 8 * 8))
        for (p, k) in zip(info.pieces, box.sorted(by: { ($0.value.3 - $0.value.1, $0.key) > ($1.value.3 - $1.value.1, $1.key) }).map(\.key)) {
            for y in 0..<p.h { for x in 0..<p.w { let i = (p.by + y) * color.width + p.bx + x; if owner[i] == Int32(k) { let o = ((p.y + y) * Self.sheet + p.x + x) * 4; for e in 0..<4 { cutouts.data[o + e] = color.data[i * 4 + e] } } } }
        }
    }
}
