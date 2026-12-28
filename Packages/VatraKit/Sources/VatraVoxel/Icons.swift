import Foundation
import VatraCore

/// Iconițe randate din aceleași modele voxel ca în joc.
public enum Icons {
    static func render(_ list: [Instance], meshes ids: [Int], size: Int, center: F3, span: Float, dir: F3 = F3(0.5, 0.55, 1), width: Int? = nil, supersample ss: Int = 2) -> Bitmap {
        let h = size * ss, w = (width ?? size) * ss, d = normalize(dir)
        let vp = Mat4.ortho(span * Float(w) / Float(h), span, near: 0.1, far: 20) * Mat4.look(from: center + d * 8, to: center)
        let u = Uniforms(viewProj: vp, shadow: vp, eye: F4(center.x + d.x * 8, center.y + d.y * 8, center.z + d.z * 8, 0), sun: F4(0.35, 0.75, 0.6, 1.15), sunColor: F4(1, 0.95, 0.86, 0), sky: F4(0.5, 0.55, 0.7, 0), ground: F4(0.32, 0.24, 0.24, 0), fog: F4(0, 0, 0, 0), focus: F4(center.x, 0, center.z, 0), params: F4(0, 1.05, 0, 1.08))
        var f = RenderFrame(uniforms: u)
        f.batches = zip(ids, list).map { var i = $1; i.fx.z = 0.7; return Batch(mesh: $0, instances: [i], castsShadow: false) }
        let big = SoftwareRenderer.render(f, chunks: [], width: w, height: h, transparent: true)
        // micșorare 2×, cu alfa premultiplicat
        var o = Bitmap(w / ss, h / ss)
        for y in 0..<o.height { for x in 0..<o.width {
            var s = [0, 0, 0, 0]
            for j in 0..<ss { for i in 0..<ss { let k = ((y * ss + j) * w + x * ss + i) * 4, a = Int(big.data[k + 3]); for c in 0..<3 { s[c] += Int(big.data[k + c]) * a }; s[3] += a } }
            let k = (y * o.width + x) * 4
            for c in 0..<3 { o.data[k + c] = s[3] > 0 ? UInt8(s[c] / s[3]) : 0 }
            o.data[k + 3] = UInt8(s[3] / (ss * ss))
        } }
        return o
    }
    static func model(_ m: Model, root: Affine, pose: Pose = Pose()) -> ([Int], [Instance]) { (m.parts.map(\.mesh), Animator.solve(m, root: root, pose).parts.map { Instance($0) }) }

    public static func item(_ d: ItemDef, unic: Bool = false, size: Int = 96) -> Bitmap {
        let lib = ModelLibrary.shared
        if d.slot == .armor {
            var (ids, l) = model(lib.model("hero_" + d.style), root: .identity)
            ids.removeLast(2); l.removeLast(2) // fără picioare
            return render(l, meshes: ids, size: size, center: F3(0, 0.88, 0), span: 1.45)
        }
        let id = lib.mesh("w_" + d.style), m = lib.meshes[id], c = (m.lo + m.hi) / 2, e = m.hi - m.lo
        let r = Affine.rotZ(d.slot == .melee ? -0.75 : -0.35) * .rotY(d.slot == .ranged && e.x < 0.3 ? 1.25 : 0.25) * .move(-c)
        return render([Instance(r, tint: F4(1, 1, 1, unic ? 0.12 : 0))], meshes: [id], size: size, center: .zero, span: max(e.x, e.y, e.z) * 1.02 + 0.1, dir: F3(0.1, 0.25, 1))
    }
    public static func relic(_ id: String, size: Int = 96) -> Bitmap {
        let lib = ModelLibrary.shared, k = lib.mesh("r_" + id), m = lib.meshes[k], e = m.hi - m.lo
        return render([Instance(.move(-(m.lo + m.hi) / 2))], meshes: [k], size: size, center: .zero, span: max(e.x, e.y) * 1.32)
    }
    /// Eroul echipat, pentru inventar.
    public static func hero(_ l: Loadout, size: Int = 320) -> Bitmap {
        let lib = ModelLibrary.shared, m = lib.model("hero_" + l.armor.definition().style)
        var p = Pose(); p.time = 0.4
        let pose = Animator.solve(m, root: .rotY(0.35), p)
        var ids = m.parts.map(\.mesh), li = pose.parts.map { Instance($0) }
        ids.append(lib.mesh("w_" + l.melee.definition().style)); li.append(Instance(pose.hand * .rotX(1.0) * .rotZ(-0.3)))
        return render(li, meshes: ids, size: size, center: F3(0, 0.82, 0.1), span: 2.15, dir: F3(0.15, 0.35, 1))
    }
    public static func boss(_ id: String, size: Int = 256) -> Bitmap {
        let lib = ModelLibrary.shared, m = lib.model(id), (ids, l) = model(m, root: .rotY(0.3))
        return render(l, meshes: ids, size: size, center: F3(0, m.height * 0.5, 0), span: m.height * 1.25, dir: F3(0.2, 0.3, 1))
    }

    /// Simboluri 7×7 pentru rune, un rând = un cuvânt.
    static let glyphs: [String: (String, UInt32)] = [
        "arsura": ("...#... ..##... ..###.. .##.##. ##...## ##...## .#####.", 0xFF7A2A), "venin": ("...#... ..###.. ..#.#.. .#...#. #..#..# #.....# .#####.", 0x8CE04A),
        "fulger": ("....##. ...##.. ..##... .#####. ...##.. ..##... .##....", 0x9CB4FF), "ger": ("#..#..# .#.#.#. ..###.. ####### ..###.. .#.#.#. #..#..#", 0x7FE8FF),
        "sete": (".##.##. ####### ####### ####### .#####. ..###.. ...#...", 0xFF4A62), "precizie": ("..###.. .#...#. #..#..# #.###.# #..#..# .#...#. ..###..", 0xFFD25A),
        "calau": ("######. ######. .#####. ...##.. ...##.. ...##.. ...##..", 0xD0D8E0), "unda": ("....... ..###.. .#...#. #.###.# ..#.#.. ...#... .......", 0xFFE6A0),
        "ecou": ("#..#..# ##..##. .##..## ..##..# .##..## ##..##. #..#..#", 0xC79AFF), "graba": ("#..#... ##.##.. .##.##. ..##.## .##.##. ##.##.. #..#...", 0xFFF07A),
        "slabire": ("#.....# ##...## .##.##. ..###.. ...#... .#.#.#. ..###..", 0xB080D0), "detunare": ("#..#..# .#####. .#...#. ##.#.## .#...#. .#####. #..#..#", 0xFF9A3C),
        "intoarcere": ("..####. .#....# ###...# .#....# .....#. ..###.. .......", 0x9CD87A), "strapungere": ("...#... ..###.. .#.#.#. ...#... ####### ...#... ...#...", 0xE0E8F0),
        "manunchi": ("#..#..# ##.#.## .#.#.#. ..###.. ..###.. ...#... ...#...", 0xF2C46A), "scoarta": ("####### #.....# #.###.# #.###.# #..#..# .#...#. ..###..", 0x8CC06A),
        "ghimpi": ("...#... .#.#.#. ..###.. ##.#.## ..###.. .#.#.#. ...#...", 0xD8A070), "aura": ("..###.. .#...#. #..#..# #.###.# #.###.# .#...#. ..###..", 0xFF8A3C),
        "avant": ("..####. .#...## #...### #...... #.....# .#...#. ..###..", 0x9AF0E0), "cale": ("...#... ..#.... ...##.. .##.... ..##.## ##....# .#####.", 0xFF6A2A),
        "alchimie": ("..###.. ...#... ..#.#.. .#...#. #.###.# ####### .#####.", 0xFF6A9A), "suflu": ("..#.... .#.###. ..#...# .....#. ####... ....#.. ..##...", 0x7FF0FF),
        "noroc": (".##.##. ####### .##.##. ...#... .##.##. ####### .##.##.", 0x7AE07A), "pas": ("..##... ..##... ..##... ..###.. ..#####  .###### .#....#", 0xE8D8B0),
    ]
    public static func rune(_ id: String) -> Bitmap {
        let g = glyphs[id] ?? glyphs["precizie"]!, rows = g.0.split(separator: " ").map(Array.init)
        var b = Bitmap(9, 9)
        func set(_ x: Int, _ y: Int, _ c: UInt32, _ m: Float) { let i = (y * 9 + x) * 4; b.data[i] = UInt8(Float((c >> 16) & 255) * m); b.data[i + 1] = UInt8(Float((c >> 8) & 255) * m); b.data[i + 2] = UInt8(Float(c & 255) * m); b.data[i + 3] = 255 }
        for (y, r) in rows.enumerated() where y < 7 { for (x, c) in r.enumerated() where c == "#" && x < 7 { for (dx, dy) in [(0, 0), (2, 0), (0, 2), (2, 2), (1, 0), (0, 1), (2, 1), (1, 2)] { set(x + dx, y + dy, g.1, 0.16) } } }
        for (y, r) in rows.enumerated() where y < 7 { for (x, c) in r.enumerated() where c == "#" && x < 7 { set(x + 1, y + 1, g.1, 1 - Float(y) * 0.045) } }
        return b
    }
}
