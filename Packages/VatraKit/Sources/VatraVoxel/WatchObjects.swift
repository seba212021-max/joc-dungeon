import Foundation
import VatraCore

/// Obiectele mici ale ceasului, într-o singură foaie: pradă, săgeți, mecanicile zonelor, cifre, cuburi.
public enum WatchObjects {
    /// Numele, câte imagini are și cum se desenează fiecare.
    typealias Entry = (id: String, n: Int, make: @Sendable (Int) -> (Cel, Cel?))
    public static let file = "obiecte"
    private static func turn(_ k: Int, _ n: Int) -> Float { Float(k) / Float(n) * 2 * .pi }
    private static func thing(_ id: String, _ mesh: String, _ n: Int, size: Float = 1, glow: Float = 0.15, rim: (Int, Int, Int) = (24, 16, 26), shadow: Bool = false, _ pose: @escaping @Sendable (Float) -> Affine = { .rotY($0) }) -> Entry {
        (id, n, { k in
            let i = ModelLibrary.shared.mesh(mesh), c = Sprites.cel([Instance(pose(turn(k, n)) * .scale(size), tint: F4(1, 1, 1, glow))], [i], rim: rim, ss: 3); return (c.body, shadow ? c.shadow : nil)
        })
    }
    /// Lungimea la care sunt desenate limbile de ceas.
    static let hand: Float = 3
    static let entries: [Entry] = [
        thing("moneda", "moneda", 8, size: 1.5, rim: (120, 70, 20)), thing("sageti", "sageti", 4, size: 1.3), thing("inima", "inima", 6, size: 1.4, glow: 0.25, rim: (120, 20, 40)), thing("esenta", "esenta", 4, size: 1.4, glow: 0.3, rim: (20, 80, 110)),
        thing("relicva", "relicva", 6, size: 1.6, glow: 0.25, rim: (30, 120, 110)),
        thing("prada_comun", "prada_comun", 6, size: 1.5, rim: (90, 100, 110)), thing("prada_rar", "prada_rar", 6, size: 1.5, rim: (40, 100, 190)), thing("prada_unic", "prada_unic", 6, size: 1.6, rim: (200, 110, 30)), thing("prada_mitic", "prada_mitic", 6, size: 1.6, rim: (190, 50, 140)),
        thing("sageata", "sageata", 16, size: 1.35, glow: 0.35, rim: (90, 80, 70)) { .rotY(yaw(Double($0))) }, thing("carlig", "carlig", 16, size: 1.3, glow: 0.25, rim: (70, 40, 110)) { .rotY(yaw(Double($0))) },
        thing("sfera", "sfera", 3, size: 1.15, glow: 0.7, rim: (255, 255, 255)) { .rotY($0 / 4) * .rotX(0.4) }, thing("licar", "licar", 4, size: 1.25, glow: 0.5, rim: (255, 220, 140)), thing("totem", "r_totem", 1, size: 1.15, glow: 0.2, shadow: true) { _ in .rotY(0.5) },
        thing("basica", "d_basica", 1, size: 1.1, glow: 0.12, rim: (70, 30, 80), shadow: true), thing("gura", "d_gura", 1, glow: 0.2), thing("glifa", "d_glifa", 1, glow: 0.35), thing("butuc", "d_butuc", 1, shadow: true),
        thing("limba", "d_limba", 48, glow: 0.12, rim: (60, 34, 12), shadow: true) { .move(0, 0.42, 0) * .rotY(yaw(Double($0))) * .scale(hand, 1.6, 1.6) },
        thing("capcana", "capcana", 1, glow: 0.1), thing("cristal", "d_cristal", 2, size: 0.55, glow: 0.4, rim: (170, 235, 255)) { .rotY($0 * 0.4 + 0.3) }, thing("piatra", "d_piatra", 2, size: 0.8, rim: (30, 22, 24)) { .rotY($0 * 0.4 + 0.7) * .rotX(0.15) },
        ("cub", 3, { k in (cube(k), nil) }), ("varf", 1, { _ in (arrow, nil) }), ("cifra", 11, { k in (glyph(k == 10 ? "!" : Character("\(k)")), nil) }),
    ]
    private static let index: [String: (Int, Int)] = { var o: [String: (Int, Int)] = [:], at = 0; for e in entries { o[e.id] = (at, e.n); at += e.n }; return o }()
    public static func key(_ id: String, _ k: Int = 0) -> Int { let (a, n) = index[id]!; return a + ((k % n) + n) % n }
    static func count(_ id: String) -> Int { index[id]!.1 }
    public static func sheet() -> Sheet {
        var c: [(key: Int, body: Cel, shadow: Cel)] = []
        for e in entries { for k in 0..<e.n { let (b, s) = e.make(k); c.append((key(e.id, k), b, s ?? Cel(image: Bitmap(1, 1), x: 0, y: 0))) } }
        return Sheet(c)
    }

    /// Cub mic văzut din colț: fața de sus luminată, cele laterale mai închise. Alb, ca să primească orice culoare.
    private static func cube(_ k: Int) -> Cel {
        let n = [7, 10, 14][k]; var b = Bitmap(n, n); let r = Float(n) / 2
        for y in 0..<n { for x in 0..<n {
            let u = (Float(x) + 0.5 - r) / r, v = (r - Float(y) - 0.5) / r; guard abs(u) <= 0.95, abs(v) <= 1.05 - 0.5 * abs(u) else { continue }
            let l: Int = v > 0.5 * abs(u) + 0.02 ? 255 : u < 0 ? 186 : 140, i = (y * n + x) * 4; for e in 0..<3 { b.data[i + e] = UInt8(l) }; b.data[i + 3] = 255
        } }
        return Cel(image: b, x: 0, y: 0)
    }
    /// Săgeata de la marginea ecranului, cu vârful spre dreapta.
    private static let arrow: Cel = {
        var b = Bitmap(30, 30)
        for y in 0..<30 { for x in 0..<30 {
            let h = Double(abs(y * 2 - 29)) / 2, w = 28 - h * 1.75, i = (y * 30 + x) * 4; guard Double(x) >= 3, Double(x) <= w else { continue }
            let edge = Double(x) < 6 || Double(x) > w - 3.5; for q in 0..<3 { b.data[i + q] = edge ? 16 : 255 }; b.data[i + 3] = 255
        } }
        return Cel(image: b, x: 0, y: 0)
    }()
    /// O cifră în relief: față albă, dungă mai închisă jos, contur negru.
    private static func glyph(_ c: Character) -> Cel {
        let z = 4, cells = PixelFont.pixels(String(c)).cells, w = 3 * z + 6, h = 5 * z + 7; var m = [UInt8](repeating: 0, count: w * h)
        for (x, y) in cells { for j in 0..<z { for i in 0..<z { m[((4 - Int(y)) * z + j + 3) * w + Int(x) * z + i + 3] = j == z - 1 ? 2 : 1 } } }
        var b = Bitmap(w, h)
        for y in 0..<h { for x in 0..<w {
            let k = m[y * w + x]; var dark = false; for j in -3...2 { for i in -2...2 where x + i >= 0 && y + j >= 0 && x + i < w && y + j < h && m[(y + j) * w + x + i] > 0 { dark = true } }
            let i = (y * w + x) * 4, l: UInt8 = k == 1 ? 255 : k == 2 ? 214 : 14; if k == 0 && !dark { continue }; for e in 0..<3 { b.data[i + e] = l }; b.data[i + 3] = 255
        } }
        return Cel(image: b, x: 0, y: 0)
    }
}
