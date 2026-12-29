import Foundation
import VatraCore

/// Iconițe randate din aceleași modele voxel ca în joc.
public enum Icons {
    static func render(_ list: [Instance], meshes ids: [Int], size: Int, center: F3, span: Float, dir: F3 = F3(0.5, 0.55, 1), width: Int? = nil, supersample ss: Int = 2) -> Bitmap {
        let h = size * ss, w = (width ?? size) * ss, d = normalize(dir)
        let vp = Mat4.ortho(span * Float(w) / Float(h), span, near: 0.1, far: 20) * Mat4.look(from: center + d * 8, to: center)
        let u = Uniforms(viewProj: vp, shadow: vp, eye: F4(center.x + d.x * 8, center.y + d.y * 8, center.z + d.z * 8, 0), sun: F4(0.35, 0.75, 0.6, 1.0), sunColor: F4(1, 0.93, 0.82, 0), sky: F4(0.36, 0.40, 0.56, 0), ground: F4(0.26, 0.19, 0.20, 0), fog: F4(0, 0, 0, 0), focus: F4(center.x, 0, center.z, 0), params: F4(0, 1.05, 0, 1.08))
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
    static func model(_ m: Model, root: Affine, pose: Pose = Pose()) -> ([Int], [Instance]) { let s = Animator.solve(m, root: root, pose).parts, k = m.parts.indices.filter { m.parts[$0].from <= pose.phase && pose.phase <= m.parts[$0].to }; return (k.map { m.parts[$0].mesh }, k.map { Instance(s[$0]) }) }

    /// Planșa de verificare: modelul întreg, la aceeași scară cu vecinii lui.
    public static func gallery(_ k: String) -> [(String, Int)] {
        let lib = ModelLibrary.shared
        switch k {
        case "eroi": return lib.models.keys.filter { $0.hasPrefix("hero_") }.sorted().map { ($0, 0) } + [("fierar", 0), ("negustor", 0), ("manechin", 0)]
        case "inamici": return GameData.shared.enemies.map { ($0.id, 0) }
        case "bosi": return GameData.shared.bosses.flatMap { b in (0..<3).map { (b.id, $0) } }
        case "arme": return lib.models.keys.filter { $0.hasPrefix("w_") }.sorted().map { ($0, 0) }
        case "obiecte": return lib.models.keys.filter { !$0.hasPrefix("w_") && !$0.hasPrefix("hero_") && lib.models[$0]!.gait == .still }.sorted().map { ($0, 0) }
        default: return [(k, 0)]
        }
    }
    public static func sheet(_ id: String, phase: Int = 0, size: Int) -> Bitmap {
        let lib = ModelLibrary.shared, m = lib.model(id); var p = Pose(); p.time = 0.4; p.speed = 0.3; p.walk = 0.1; p.phase = phase
        let (ids, l) = model(m, root: .rotY(m.gait == .still ? 0.5 : 0.35), pose: p); var lo = F3(repeating: 99), hi = -lo
        for (i, t) in zip(ids, l) { for k in 0..<8 { let q = lib.meshes[i], c = t.m.apply(F3(k & 1 == 0 ? q.lo.x : q.hi.x, k & 2 == 0 ? q.lo.y : q.hi.y, k & 4 == 0 ? q.lo.z : q.hi.z)); lo = pointwiseMin(lo, c); hi = pointwiseMax(hi, c) } }
        return render(l, meshes: ids, size: size, center: (lo + hi) / 2, span: max(hi.x - lo.x, hi.y - lo.y) * 1.18, dir: F3(0.1, 0.42, 1))
    }

    /// Contur închis și umbră moale, aceleași pentru toate iconițele, ca silueta să iasă din orice fundal.
    static func outlined(_ b: Bitmap, width thick: Int? = nil, color: (Int, Int, Int) = (18, 12, 20)) -> Bitmap {
        let r = thick ?? max(1, b.width / 32), w = b.width, h = b.height; var o = b
        func a(_ x: Int, _ y: Int) -> Int { x >= 0 && y >= 0 && x < w && y < h ? Int(b.data[(y * w + x) * 4 + 3]) : 0 }
        for y in 0..<h { for x in 0..<w {
            let i = (y * w + x) * 4, own = Int(b.data[i + 3]); if own == 255 { continue }
            var m = 0; for j in -r...r { for k in -r...r where j * j + k * k <= r * r + 1 { m = max(m, a(x + k, y + j)) } }
            m = max(m, a(x, y - 2 * r) / 2)
            let out = own + m * (255 - own) / 255; guard out > 0 else { continue }
            for (c, dark) in [(0, color.0), (1, color.1), (2, color.2)] { o.data[i + c] = UInt8((Int(b.data[i + c]) * own + dark * (out - own)) / out) }
            o.data[i + 3] = UInt8(out)
        } }
        return o
    }
    /// Simbol de interfață: `Symbols.swift`.
    public static func symbol(_ id: String, size: Int = 96) -> Bitmap {
        let lib = ModelLibrary.shared, k = lib.mesh(lib.models["s_" + id] == nil ? "s_stea" : "s_" + id) /* un nume greșit nu are voie să închidă jocul; îl prinde scripts/check-icons.py */, m = lib.meshes[k]
        return outlined(render([Instance(.move(-(m.lo + m.hi) / 2))], meshes: [k], size: size, center: .zero, span: 1.18, dir: F3(0.22, 0.34, 1)))
    }
    public static var symbolIDs: [String] { ModelLibrary.symbolArt.map(\.0) + ["rostogol"] }

    public static func item(_ d: ItemDef, unic: Bool = false, size: Int = 96) -> Bitmap { outlined(rawItem(d, unic: unic, size: size)) }
    private static func rawItem(_ d: ItemDef, unic: Bool, size: Int) -> Bitmap {
        let lib = ModelLibrary.shared
        if d.slot == .armor {
            var (ids, l) = model(lib.model(d.model), root: .identity)
            ids.removeLast(2); l.removeLast(2) // fără picioare
            return render(l, meshes: ids, size: size, center: F3(0, 0.9, 0), span: ["shell", "bear", "captain", "plate", "salt"].contains(d.style) ? 1.72 : 1.5)
        }
        let id = lib.mesh(d.model), m = lib.meshes[id], c = (m.lo + m.hi) / 2, e = m.hi - m.lo
        // armele cu brațe late se văd de sus, ca un T; arcurile, din profil
        let flat = d.slot == .ranged && e.x > 0.5, r = flat ? Affine.rotZ(.pi * 0.77) * .rotX(1.15) * .move(-c) : Affine.rotZ(d.slot == .melee ? -0.75 : -0.35) * .rotY(d.slot == .ranged ? 1.25 : 0.25) * .move(-c)
        return render([Instance(r, tint: F4(1, 1, 1, unic ? 0.12 : 0))], meshes: [id], size: size, center: .zero, span: max(e.x, e.y, e.z) * 1.02 + 0.1, dir: F3(0.1, 0.25, 1))
    }
    public static func relic(_ id: String, size: Int = 96) -> Bitmap {
        let lib = ModelLibrary.shared, k = lib.mesh("r_" + id), m = lib.meshes[k], e = m.hi - m.lo
        return outlined(render([Instance(.move(-(m.lo + m.hi) / 2))], meshes: [k], size: size, center: .zero, span: max(e.x, e.y) * 1.32))
    }
    /// Semnul de pe o piatră, văzut din față.
    public static func sign(_ k: Int, size: Int = 96) -> Bitmap { let lib = ModelLibrary.shared, m = lib.mesh("semn\(k % 4)"); return render([Instance(.identity, tint: F4(1, 1, 1, 0.1))], meshes: [m], size: size, center: .zero, span: 0.42, dir: F3(0, 0, 1)) }
    /// Eroul echipat, pentru inventar.
    public static func hero(_ l: Loadout, size: Int = 320) -> Bitmap {
        let lib = ModelLibrary.shared, m = lib.model("hero_" + l.armor.definition().style)
        var p = Pose(); p.time = 0.4
        let pose = Animator.solve(m, root: .rotY(0.35), p)
        var ids = m.parts.map(\.mesh), li = pose.parts.map { Instance($0) }
        for (id, t, c) in lib.honors(l.rebirths, pose.parts, 0) { ids.append(lib.mesh(id)); li.append(Instance(t, tint: c)) }
        ids.append(lib.mesh(l.melee.definition().model)); li.append(Instance(pose.hand * .rotX(1.0) * .rotZ(-0.3)))
        return render(li, meshes: ids, size: size, center: F3(0, 0.82, 0.1), span: 2.15, dir: F3(0.15, 0.35, 1))
    }
    public static func boss(_ id: String, size: Int = 256) -> Bitmap {
        let lib = ModelLibrary.shared, m = lib.model(id), (ids, l) = model(m, root: .rotY(0.3))
        return render(l, meshes: ids, size: size, center: F3(0, m.height * 0.5, 0), span: m.height * 1.25, dir: F3(0.2, 0.3, 1))
    }
    /// Capul bossului, pentru bara lui de viață.
    public static func portrait(_ id: String, size: Int = 96) -> Bitmap {
        let lib = ModelLibrary.shared, m = lib.model(id), (ids, l) = model(m, root: .rotY(0.25))
        // cei cu fața pe trup, nu pe cap, se privesc mai jos
        let (at, wide): (Float, Float) = switch id { case "garbovul": (0.42, 0.78); case "matca": (0.40, 0.70); default: (0.74, 0.62) }
        return outlined(render(l, meshes: ids, size: size, center: F3(0, m.height * at, 0), span: m.height * wide, dir: F3(0.15, 0.25, 1)))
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
        "furie": ("#.....# ##...## #.#.#.# ...#... ..###.. .#####. ..###..", 0xFF5A3A),
        "platosa": ("##...## ####### #.###.# .#####. .#####. ..###.. ...#...", 0xA8B8C8),
        "vanat": ("#.....# ##...## .#####. .#.#.#. .#####. ..###.. ...#...", 0xE0A05A),
        "salt": ("...##.. ..###.. ....#.. ...##.. ..#.... .#..... #######", 0xFFE08A),
        "tais": ("......# .....## ....##. #..##.. .###... .##.... #..#...", 0xE8F0FF),
        "vraja": ("...#... ...#... .#.#.#. ..###.. ####### ..###.. .#.#.#.", 0x8AF0E0),
        "clepsidra": ("####### .#...#. ..#.#.. ...#... ..###.. .#####. #######", 0xF0D080),
        "hrana": ("..###.. .#...#. ####### .#####. .#####. ..###.. .#####.", 0xFF8A8A),
        "coarda": ("##..... #.#.... #..#... #...### #..#... #.#.... ##.....", 0xD8C08A),
        "tolba": ("#.#.#.. #.#.#.. ######. .####.. .####.. .####.. .####..", 0xC89A60),
        "elixir": ("..###.. ...#... ..###.. .#####. .##.##. .#####. ..###..", 0xFF7AB0),
        "radacina": ("...#... ...#... ..###.. .#.#.#. #..#..# ..#.#.. .#...#.", 0x7AC05A),
        "banut": ("..###.. .#...#. #..#..# #..##.# #..#..# .#...#. ..###..", 0xFFD040),
        "invatatura": ("##...## #.#.#.# #..#..# #..#..# #..#..# ##.#.## ..###..", 0x9AC8FF),
        "nimb": (".#####. #.....# .#####. ....... ..###.. ..###.. .#####.", 0xFFF0B0),
        "praf": ("....#.# ...#... ..#.#.. .###... #####.. #####.. .###...", 0xFFA060),
        "magnet": ("##...## ##...## ....... ##...## ##...## .#####. ..###..", 0xD070FF),
        "licurici": ("#..#..# .#...#. ..###.. #.###.# ..###.. .#...#. #..#..#", 0xFFF07A),
        "frenezie": ("#.#.#.# #.#.#.# .#.#.#. ..###.. ..###.. .#...#. #.....#", 0xFF5A9A),
        "bolid": ("....### ...#### ..####. .#.##.. #.#.... .#..... #......", 0xFFB04A),
        "stavila": ("####### #..#..# #..#..# ####### #..#..# .#.#.#. ..###..", 0x7AB0FF),
        "soim": ("....... ..####. .#.##.# #..##.# .#....# ..####. .......", 0xFFD890),
        "stanca": ("....... ...##.. ..####. .#####. .###### ####### #######", 0xB8A898),
        "jertfa": ("...#... ...#... ####### ...#... ..###.. ..###.. ...#...", 0xFF2A3A),
        "os_sticla": ("##...## ###.### ..#.#.. ...#... ..#.#.. ###.### ##...##", 0xD8F4FF),
        "lacomie": ("#.###.# ####### #.....# #.#.#.# ####### .#####. ..###..", 0xFFC020),
        "foame": ("#.#.#.# #.#.#.# ####### ....... ####### #.#.#.# #.#.#.#", 0xE04060),
        "povara": ("..###.. ..#.#.. .#####. ####### ####### ####### .#####.", 0x909CB0),
        "navala": ("#...#.. .#...#. ..#...# ...#... ..#...# .#...#. #...#..", 0xFF7A4A),
        "noroc": (".##.##. ####### .##.##. ...#... .##.##. ####### .##.##.", 0x7AE07A), "pas": ("..##... ..##... ..##... ..###.. ..#####  .###### .#....#", 0xE8D8B0),
    ]
    /// Tăbliță de piatră cu semnul săpat și aprins, 34×34.
    public static func rune(_ id: String) -> Bitmap {
        let g = glyphs[id] ?? glyphs["precizie"]!, rows = g.0.split(separator: " ").map(Array.init), k = g.1
        let c = F3(Float((k >> 16) & 255), Float((k >> 8) & 255), Float(k & 255)) / 255
        func on(_ x: Int, _ y: Int) -> Bool { x >= 0 && y >= 0 && y < rows.count && x < rows[y].count && rows[y][x] == "#" }
        return UIArt.paint(34, 34) { x, y in
            let e = min(min(x, 33 - x), min(y, 33 - y)), cut = min(x, 33 - x) + min(y, 33 - y); if cut < 4 { return .zero }
            if e == 0 || cut == 4 { return F4(0.05, 0.035, 0.06, 1) }
            let px = x - 3, py = y - 3, inGlyph = px >= 0 && py >= 0 && on(px / 4, py / 4)
            if inGlyph { let top = !on(px / 4, py / 4 - 1) && py % 4 == 0, q = c * (top ? 1.0 : 1.12 - 0.012 * Float(y)) + F3(repeating: top ? 0.22 : 0); return F4(min(1, q.x), min(1, q.y), min(1, q.z), 1) }
            var near = false; for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] where px + dx >= 0 && py + dy >= 0 && on((px + dx) / 4, (py + dy) / 4) { near = true }
            if near { return F4(c.x * 0.22, c.y * 0.22, c.z * 0.22, 1) }
            let bevel: Float = e == 1 ? (y < 17 ? 1.5 : 0.7) : 1, s = UIArt.stone(x + 9, y + 5, base: F3(0.25, 0.22, 0.28), amount: 0.8) * bevel + c * 0.05
            return F4(s.x, s.y, s.z, 1)
        }
    }
}
