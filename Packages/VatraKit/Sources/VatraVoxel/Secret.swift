import Foundation

/// Modelele secretelor: stele, pietre cu semne, armele și armurile ascunse, grădina și păzitorul ei.
extension ModelLibrary {
    mutating func secretPieces() {
        let s: Float = 0.045, steel = Vox.metal(0xC4D0DC), edge = Vox.metal(0xF4FAFF), dark = Vox.metal(0x565A68), wood = Vox.bark(0x7A5232), wrap = Vox.leather(0x6A3A2A), gold = Vox.bronze(0xE8B050), black = Vox(0x1A1216)
        stones()
        // Lama Cântătoare: lamă cu goluri, ca un fluier; fiecare gol are nota lui
        single("w_cantatoarea", 11, 30, 3, s, pivot: F3(5.5, 3.5, 1.5)) { b in b.box(5, 0, 1, 5, 6, 1, wrap); b.ball(5.5, 0.6, 1.5, 1.4, 1.2, 1.2, gold); for x in 0..<11 { let y = 7 + abs(x - 5) * abs(x - 5) / 8; b.box(x, y, 0, x, y + 1, 2, gold) }; for y in 9..<29 { let c = Int((1.6 * sin(Float(y) * 0.32)).rounded()), w = y > 26 ? 0 : y > 23 ? 1 : 2; b.box(5 + c - w, y, 1, 5 + c + w, y, 1, steel); b[5 + c - w, y, 1] = edge; b[5 + c + w, y, 1] = edge }; for (k, y) in [11, 15, 19, 23].enumerated() { let c = Int((1.6 * sin(Float(y) * 0.32)).rounded()); let q = Vox([0x7AF0C8, 0xFFD25A, 0xFF7A9A, 0x8AB8FF][k], 1); b.box(5 + c, y, 0, 5 + c, y + 1, 2, q) } }
        // Ciocanul Clipei: cap de clepsidră între două cadrane
        single("w_clipa", 21, 29, 11, s, pivot: F3(10.5, 5, 5.5)) { b in b.box(10, 0, 5, 10, 18, 5, dark); b.box(9, 0, 4, 11, 1, 6, gold); b.box(10, 3, 4, 10, 8, 6, wrap); for x in 1..<20 { let r = 1.4 + abs(Float(x) - 10) * 0.42; b.ball(Float(x) + 0.5, 22.5, 5.5, 0.7, r, r * 0.8, x < 8 ? Vox(0xFFD25A, 0.9) : Vox(0xBFE8F4, 0.35, .crystal)) }; for x in [0, 1, 19, 20] { b.box(x, 18, 1, x, 27, 9, gold); b.box(x, 17, 3, x, 28, 7, gold) }; for x in [0, 20] { b.box(x, 20, 3, x, 25, 7, Vox(0xF8F0DC, 0.2)); b.box(x, 22, 5, x, 25, 5, black); b.box(x, 22, 5, x, 22, 7, black) }; for z in [1, 9] { b.box(2, 18, z, 18, 18, z, dark); b.box(2, 27, z, 18, 27, z, dark) } }
        // Briciul Aburit: jumătate jar, jumătate gheață
        single("w_brici", 9, 19, 3, s, pivot: F3(4.5, 3, 1.5)) { b in b.box(4, 0, 1, 4, 5, 1, wrap); b.box(3, 6, 0, 5, 6, 2, gold); for y in 7..<19 { let w = y > 16 ? 1 : 3; b.box(4 - w, y, 1, 3, y, 1, Vox(0xFF7A2A, y % 3 == 0 ? 1 : 0.6)); b.box(4, y, 1, 4, y, 1, edge); b.box(5, y, 1, 4 + w, y, 1, Vox(0x9CE8FF, y % 3 == 1 ? 0.9 : 0.4, .crystal)) }; b.box(1, 7, 1, 1, 7, 1, nil); b.box(7, 7, 1, 7, 7, 1, nil) }
        // Mâna Dezordinii: lanț cu o ladă spartă în capăt
        single("w_maldar", 15, 32, 13, s, pivot: F3(7.5, 3, 6.5)) { b in b.box(7, 0, 6, 7, 7, 6, wood); b.box(6, 7, 5, 8, 8, 7, gold); for k in 0..<6 { let y = 9 + k * 2; b.ring(7.5, Float(y) + 1, 6, 1.1, 0.5, k % 2 == 0 ? dark : steel) }; b.box(2, 20, 1, 12, 30, 11, wood); b.box(3, 21, 2, 11, 30, 10, nil); for (x, z) in [(2, 1), (12, 1), (2, 11), (12, 11)] { b.box(x, 19, z, x, 31, z, dark) }; b.box(2, 25, 11, 12, 25, 11, wood.dim(0.7)); b.box(4, 22, 3, 10, 26, 9, Vox(0xFFC23A, 0.6, .crystal)); for (x, y, z) in [(5, 31, 2), (9, 30, 1), (13, 27, 6), (1, 23, 5), (13, 22, 9)] { b[x, y, z] = steel }; b.box(5, 26, 11, 9, 30, 11, nil) }
        // Tăcerea: coasă neagră, cu lama ca o semilună stinsă
        single("w_tacerea", 24, 36, 3, s, pivot: F3(18, 12, 1.5)) { b in let ash = Vox(0x2A262E, 0, .leather); b.box(18, 0, 1, 18, 33, 1, ash); b.box(18, 10, 0, 18, 14, 2, Vox(0x8A848E)); for k in 0..<19 { let y = 33 - k * k / 24, h = max(1, 6 - k / 3); b.box(17 - k, max(0, y - h), 1, 17 - k, y, 1, Vox(0x4A4452, 0, .metal)); b[17 - k, max(0, y - h), 1] = Vox(0xF4F0FF, 0.55) }; b.box(17, 29, 0, 19, 34, 2, Vox(0x8A848E)); b.box(18, 31, 2, 18, 32, 2, Vox(0xF4F0FF, 0.9)); b.box(19, 24, 1, 21, 30, 1, .cloth(0x3A3242)) }
        // Ultima Suflare: spadă crăpată, cu jarul adunat la vârf
        single("w_suflarea", 13, 40, 5, s * 0.93, pivot: F3(6.5, 5, 2.5)) { b in b.box(6, 1, 2, 6, 8, 2, wrap); b.box(5, 0, 1, 7, 1, 3, dark); b.box(1, 9, 1, 11, 10, 3, dark); b.box(0, 7, 1, 1, 9, 3, dark); b.box(11, 7, 1, 12, 9, 3, dark); for y in 11..<39 { let w = y > 36 ? 1 : y > 33 ? 2 : 3 + (y % 7 == 0 ? 1 : 0); b.box(6 - w, y, 2, 6 + w, y, 2, .metal(0x5A4E54)); let hot = Float(y - 10) / 28; if hash(y, 3) < hot { b[6 + Int(3 * sin(Float(y) * 0.9)), y, 2] = Vox(0xFF6A1E, 1) }; b.box(6, y, 1, 6, y, 3, Vox(y > 24 ? 0xFFC04A : 0xB0441E, 0.3 + 0.7 * hot)) }; b.box(6, 38, 1, 6, 39, 3, Vox(0xFFF0B0, 1)) }
        // Ochiul Ocnei: arbaletă de sare cu un ochi adevărat în loc de cătare
        single("w_ochiul", 23, 12, 26, s, pivot: F3(11.5, 3.5, 6)) { b in let salt = Vox(0xF4C8CC, 0.1, .crystal); b.box(10, 3, 0, 12, 5, 24, wood.dim(0.8)); b.box(10, 0, 3, 12, 3, 5, wrap); for x in 0..<23 { let k = abs(x - 11), z = 22 - k * k / 11; b.box(x, 4, max(0, z), x, 5, max(0, z) + 1, k > 8 ? salt : .metal(0x8A6068)) }; for k in 0..<11 { b[k, 5, 11 - k / 3] = Vox(0xF4ECD8); b[22 - k, 5, 11 - k / 3] = Vox(0xF4ECD8) }; b.ball(11.5, 8, 13, 3, 2.8, 3.2, Vox(0xFFF4F0)); b.ball(11.5, 8.2, 15.6, 1.9, 1.9, 1.2, Vox(0xFF6A8A, 0.8)); b.box(11, 7, 16, 12, 8, 16, black); b.box(9, 10, 10, 14, 11, 15, .metal(0x8A6068)); b.box(11, 5, 16, 11, 5, 25, edge) }
        // Suspinul Ghețarului: arc lung din gheață suflată
        single("w_suspinul", 5, 39, 11, s, pivot: F3(2.5, 19.5, 8)) { b in b.bow(5, Vox(0xBFEFFF, 0.3, .crystal), Vox(0x6FC4F0, 0.2, .crystal), wrap); for y in stride(from: 2, to: 37, by: 5) { let t = Float(y) / 38 * 2 - 1, z = 1 + Int((1 - t * t) * 6); b.box(2, y, max(0, z), 2, y + 2, max(0, z), Vox(0xF4FDFF, 0.9)) }; for y in [0, 38] { b.box(1, y, 0, 3, y, 2, Vox(0xD8FBFF, 1)) } }
        // Condeiul: pană uriașă care scrie cu foc
        single("w_condeiul", 11, 34, 5, s, pivot: F3(5.5, 8, 2.5)) { b in b.tube(F3(5.5, 1, 2.5), F3(4, 33, 2.5), 0.9, 0.6, Vox(0xF4ECD8)); for y in 11..<33 { let t = Float(y - 11) / 21, w = Int(4 * sin(t * 2.7 + 0.3)), c = 5 - y / 22; b.box(max(0, c - w), y, 2, c - 1, y, 2, y % 5 == 0 ? Vox(0x59E8C4, 0.4) : .cloth(0x2F7A82)); b.box(c + 1, y, 2, min(10, c + w), y, 2, y % 5 == 2 ? Vox(0x59E8C4, 0.4) : .cloth(0x24606A)) }; b.box(4, 5, 1, 6, 9, 3, wrap); b.box(4, 3, 1, 6, 4, 3, gold); b.box(5, 0, 2, 5, 2, 2, Vox(0xFF8A2A, 1)) }
        // Limba Minutarului: o limbă de ceas cu mâner
        single("w_minutarul", 13, 33, 3, s, pivot: F3(6.5, 5, 1.5)) { b in b.ring(6.5, 4.5, 1, 3.6, 1.2, gold); b.box(6, 4, 0, 6, 4, 2, Vox(0x8AD0FF, 1)); b.box(6, 8, 1, 6, 28, 1, .metal(0x3A4668)); b.box(5, 8, 1, 7, 12, 1, .metal(0x3A4668)); b.ring(6.5, 19, 1, 3.6, 1.2, .metal(0x5A6A98)); b.box(5, 23, 1, 7, 27, 1, .metal(0x5A6A98)); for y in 28..<33 { let r = (32 - y) / 2; b.box(6 - r, y, 1, 6 + r, y, 1, edge) }; b.box(5, 18, 0, 7, 20, 2, gold) }
        // Pumnul de Paie: mână de manechin care strânge trei arcuri de sârmă
        single("w_paiele", 13, 31, 11, s, pivot: F3(6.5, 15.5, 8)) { b in let straw = Vox(0xE8C46A, 0, .bark), cord = Vox.cloth(0xB8322E); for (o, c) in [(2, straw.dim(0.8)), (6, straw), (10, straw.dim(0.9))] { for y in 0..<31 { let t = Float(y) / 30 * 2 - 1, z = 1 + Int((1 - t * t) * 6); b.box(o, y, z, o, y, z + 1, y % 6 == 0 ? cord : c) }; b.box(o, 0, 0, o, 30, 0, Vox(0xF4ECD8)) }; b.box(1, 12, 6, 11, 18, 9, straw); b.box(1, 13, 5, 11, 13, 10, cord); b.box(1, 17, 5, 11, 17, 10, cord); for x in stride(from: 1, to: 12, by: 2) { b[x, 19, 7] = straw; b[x, 11, 8] = straw }; b.box(5, 15, 10, 7, 15, 10, black) }
        // Sâmburele de Lumină: miez alb, deschis ca un boboc între petale de aur
        single("w_samburele", 17, 41, 5, s * 0.93, pivot: F3(8.5, 5, 2.5)) { b in let pet = Vox(0xFFE0A0, 0.35), lil = Vox(0xD8B8FF, 0.4); b.box(8, 0, 2, 8, 9, 2, .bark(0x6E5A48)); b.ball(8.5, 1, 2.5, 1.8, 1.6, 1.8, gold); for m in [-1, 1] { for k in 0..<8 { let y = 9 + k + k * k / 14; b.box(8 + m * k, y, 1, 8 + m * k, y + 2 + (7 - k) / 2, 3, k % 3 == 2 ? lil : pet) } }; for y in 11..<40 { let t = Float(y - 11) / 28, w = Int(3.6 * (t < 0.7 ? 0.7 + 0.3 * sin(t * 4.4) : (1 - t) / 0.3)); b.box(8 - w, y, 2, 8 + w, y, 2, Vox(0xFFE9B8, 0.85)); b[8 - w, y, 2] = Vox(0xFFB84A, 1); b[8 + w, y, 2] = Vox(0xFFB84A, 1); b.box(8, y, 1, 8, y, 3, Vox(0xFFFFFF, 1)) }; b.box(8, 40, 2, 8, 40, 2, Vox(0xFFFFFF, 1)) }
    }

    private mutating func stones() {
        // stela: lespede înaltă cu un semn deasupra și rânduri de litere tocite
        single("stela", 19, 32, 9, 0.05, pivot: F3(9.5, 0, 4.5)) { b in
            let rock = Vox(0x8E8AA0, 0, .plain), deep = Vox(0x5E5A70, 0, .plain), glow = Vox(0x9CF0E4, 0.95)
            b.box(0, 0, 0, 18, 2, 8, deep); b.box(1, 3, 1, 17, 4, 7, rock.dim(0.85))
            for y in 5..<31 { let w = y > 25 ? 7 - (y - 25) * (y - 25) / 6 : 7; b.box(9 - w, y, 2, 9 + w, y, 6, hash(y, 2) > 0.86 ? rock.dim(0.88) : rock); if w == 7 { b[2, y, 6] = deep; b[16, y, 6] = deep } }
            b.paint(rock.dim(1.14)) { x, y, z in hash(x / 3, y / 2, z) > 0.8 && y > 4 }
            for (r, cells) in [(20, "1101101110"), (17, "1011011011"), (14, "1110110100"), (11, "0110111010"), (8, "1010110000")] { for (k, c) in cells.enumerated() where c == "1" { b[4 + k + k / 4, r, 6] = glow.dim(0.75); if k % 3 == 0 { b[4 + k + k / 4, r + 1, 6] = glow.dim(0.6) } } }
            for k in 0..<18 { let a = Float(k) * 0.349; b[Int(9.5 + 3.3 * cos(a)), Int(25.5 + 3.1 * sin(a)), 6] = glow }; b.box(9, 24, 6, 9, 27, 6, glow)
            b.box(1, 5, 7, 3, 8, 7, Vox(0x5C8A4A, 0, .fur)); b.box(2, 9, 7, 2, 11, 7, Vox(0x5C8A4A, 0, .fur)); b.box(14, 5, 7, 17, 6, 7, Vox(0x4E7A40, 0, .fur))
        }
        // piatra cu semn: bloc scund, cu fața netedă pe care se desenează semnul
        single("piatra_semn", 15, 21, 11, 0.05, pivot: F3(7.5, 0, 5.5)) { b in
            let rock = Vox(0x7E8A86, 0, .plain); b.box(0, 0, 0, 14, 1, 10, rock.dim(0.6)); for y in 2..<20 { let c = y > 16 ? y - 16 : 0; b.box(1 + c, y, 1 + c / 2, 13 - c, y, 9 - c / 2, hash(y, 7) > 0.8 ? rock.dim(0.86) : rock) }
            b.box(3, 5, 9, 11, 14, 9, Vox(0x2E3A3C, 0, .plain)); b.box(2, 3, 9, 12, 3, 9, .bronze()); b.box(2, 16, 9, 12, 16, 9, .bronze()); b.box(1, 18, 2, 4, 20, 6, Vox(0x5C8A4A, 0, .fur))
        }
        // semnele: același desen pe pietre și pe stelă
        for (i, rows) in ["...#... ..#.#.. .#...#. #..#..# .#...#. ..#.#.. ...#...", "..###.. .#...#. #..... #.###.# #.....# .#...#. ..###..", "#..#..# .#.#.#. ..###.. ####### ..###.. .#.#.#. #..#..#", "#...... ##..... #.#.... #..#... #...#.. #....#. #######"].enumerated() {
            let c = [0x7AF0C8, 0xFFD25A, 0xFF7A9A, 0x8AB8FF][i] as UInt32
            single("semn\(i)", 7, 7, 1, 0.05, pivot: F3(3.5, 3.5, 0.5)) { b in for (y, r) in rows.split(separator: " ").enumerated() { for (x, k) in r.enumerated() where k == "#" && x < 7 { b[x, 6 - y, 0] = Vox(c, 1) } } }
        }
        // copac alb, plângător, cu flori liliachii
        single("d_copac", 40, 46, 40, 0.085, pivot: F3(20, 0, 20)) { b in
            let bark = Vox(0xD8D4DE, 0, .bark), leaf = [Vox(0xCDB4EC, 0.10, .fur), Vox(0xB49AE0, 0.06, .fur), Vox(0xF4E4FF, 0.3, .fur), Vox(0x9FC0D8, 0.05, .fur)]
            for y in 0..<30 { let t = Float(y) / 29; b.ball(20 + 2.6 * sin(t * 3.4), Float(y) + 0.5, 20 + 1.4 * cos(t * 2.6), 3.2 - 1.7 * t + (y < 4 ? Float(4 - y) * 0.7 : 0), 0.8, 3 - 1.6 * t, bark) }
            for k in 0..<9 { let a = Float(k) * 0.698, r: Float = 8 + 4 * hash(k, 3), x = 20 + cos(a) * r, z = 20 + sin(a) * r, h = 33 + 5 * hash(k, 4); b.tube(F3(20, 27, 20), F3(x, h, z), 1.3, 0.7, bark); b.ball(x, h + 1, z, 5.6, 3.6, 5.6, leaf[k % 2]) }
            b.ball(20, 40, 20, 8, 4.4, 8, leaf[0])
            for k in 0..<46 { let a = Float(k) * 2.4, r = 7 + 10 * hash(k, 8), x = 20 + cos(a) * r, z = 20 + sin(a) * r, l = Int(8 + 15 * hash(k, 9)); for q in 0..<l { b[Int(x), 34 - q, Int(z)] = leaf[(k + q / 3) % 4] } }
            b.paint(leaf[2]) { x, y, z in y > 29 && hash(x / 2 + 40 * (z / 2), y / 2, 5) > 0.86 }
        }
    }

    mutating func secretFolk() {
        let S: Float = 0.05, skin = Vox.skin(0x8A563E), eye = Vox(0xFFD98A, 1), white = Vox.cloth(0xF4F2F8), silver = Vox.metal(0xC8D0E4)
        // Straiul Neatins: alb, cu guler înalt și o mască netedă
        figure("hero_untouched", Look(cloth: white, trim: silver, skin: skin, leg: .cloth(0xB8BCD0)), wide: 11, head: { b in
            b.cowl(white, silver); b.box(5, 2, 13, 13, 11, 14, Vox(0xE8ECF8, 0.05)); b.eyes(9, 5, 14, gap: 2, Vox(0x6FA8FF, 1)); b.box(9, 9, 15, 9, 13, 15, silver); for m in [-1, 1] { b.tube(F3(9.5 + Float(m) * 5, 13, 8), F3(9.5 + Float(m) * 8, 18, 5), 1.2, 0.5, silver) }
        }, torso: { b in b.ember(5); b.box(5, 0, 8, 5, 12, 8, silver); b.box(0, 11, 0, 10, 12, 8, white.dim(1.05)); b.box(2, 5, 8, 2, 9, 8, Vox(0x9CC4FF, 0.6)); b.box(8, 5, 8, 8, 9, 8, Vox(0x9CC4FF, 0.6)) }, arm: { b, _ in b.box(1, 9, 1, 7, 11, 7, white); b.box(1, 2, 1, 7, 2, 7, silver) }, extra: { q in [q.cape(S, 17, 17, white, Vox(0x9CC4FF, 0.5))] })
        // Mantia Felinarului Stins: glugă fără față, cu un felinar negru deasupra
        let night = Vox.cloth(0x2A2438), brass = Vox.bronze(0x9A7A48)
        figure("hero_darklamp", Look(cloth: night, trim: brass, skin: Vox(0x3A3246), leg: night.dim(0.8)), wide: 11, legs: false, head: { b in
            b.cowl(night, brass); b.eyes(9, 5, 13, gap: 2, Vox(0xB070FF, 1)); b.box(9, 15, 6, 9, 20, 6, brass); b.box(9, 20, 6, 9, 20, 14, brass); b.box(8, 14, 13, 10, 18, 15, Vox(0x1A1424)); b.box(9, 15, 14, 9, 17, 15, Vox(0xC890FF, 0.9)); b.box(7, 19, 12, 11, 19, 16, brass); b.box(7, 13, 12, 11, 13, 16, brass)
        }, torso: { b in b.ember(5); b.box(0, 11, 0, 10, 12, 8, brass) }, arm: { b, _ in b.box(1, 2, 1, 7, 6, 7, night.dim(1.25)); b.box(1, 2, 1, 7, 2, 7, brass) }, extra: { q in [q.part(.robe, 17, 8, 15, S, pivot: F3(8.5, 0, 7.5), joint: .zero) { b in for y in 0..<8 { let r = 7.8 - Float(y) * 0.34; b.ball(8.5, Float(y) + 0.5, 7.5, r, 0.7, r - 1, y == 1 ? Vox(0x8A5AD8, 0.5) : night.dim(0.9 + 0.04 * Float(y))) } }, q.part(.orbit, 27, 7, 27, S, pivot: F3(13.5, 3.5, 13.5), joint: F3(0, 14 * S, 0)) { b in for k in 0..<3 { let a = Float(k) * 2.0944, x = 13.5 + 11.5 * cos(a), z = 13.5 + 11.5 * sin(a); b.ball(x, 3.5, z, 1.5, 1.9, 1.5, Vox(0x1A1424)); b.ball(x, 3.5, z, 0.8, 2.6, 0.8, Vox(0xC890FF, 1)) } }] })
        // Platoșa Neclintită: trunchi de stejar cu umeri de ciot și frunze pe coif
        let oak = Vox.bark(0x7A5636), pale = Vox.bark(0xC8A070), green = Vox(0x6FA048, 0, .fur)
        figure("hero_rooted", Look(cloth: oak, trim: pale, skin: oak.dim(0.85), leg: oak.dim(0.7)), wide: 14, bulk: 6, head: { b in
            b.ball(9.5, 7.5, 9, 7.4, 8, 7.4, oak); b.box(0, 0, 0, 18, 0, 18, nil); b.paint(oak.dim(0.75)) { x, y, _ in (x + Int(2 * sin(Float(y) * 0.6))) % 4 == 0 }; b.box(5, 4, 14, 13, 8, 17, nil); b.box(5, 4, 13, 13, 8, 14, Vox(0x1A1216)); b.eyes(9, 5, 14, gap: 2, h: 3, Vox(0xC8FF7A, 1)); b.tube(F3(4, 12, 8), F3(0.8, 20, 7), 1.6, 0.6, oak); b.tube(F3(15, 12, 8), F3(18, 21, 7), 1.6, 0.6, oak); b.ball(9.5, 15.5, 7.5, 5.5, 2.4, 5, green); b.ball(2, 19, 7, 2, 1.6, 2, green); b.ball(17, 20, 7, 2, 1.6, 2, green)
        }, torso: { b in b.ember(7); b.paint(oak.dim(0.75)) { x, y, z in z == 8 && x % 4 == 0 && y > 4 }; b.box(1, 11, 0, 12, 12, 8, green) }, arm: { b, _ in b.ball(5, 9.6, 5, 5, 3, 5, oak.dim(1.1)); b.plate(5, 5, 11, 3.6, pale); b.plate(5, 5, 12, 2.2, oak); b.box(1, 0, 1, 8, 3, 8, pale.dim(0.8)) }, extra: { q in [q.part(.body, 15, 12, 6, S, pivot: F3(7.5, 0, 5), joint: F3(0, 5 * S, -4 * S)) { b in for (x, h) in [(2, 9), (7, 11), (12, 8)] { b.tube(F3(Float(x), 0, 4), F3(Float(x) + 1, Float(h), 3), 1.8, 0.8, oak); b.ball(Float(x) + 1, Float(h), 3, 1.8, 1.2, 1.8, green) } }] })
        // Haina Pașnicului: poncho în dungi, pălărie de paie cu flori
        let straw = Vox(0xE8CC82, 0, .bark), sage = Vox.cloth(0x6F9A86), peach = Vox.cloth(0xF0B08A)
        figure("hero_peaceful", Look(cloth: sage, trim: peach, skin: skin, leg: .cloth(0x7A6A58)), head: { b in
            b.ball(9.5, 6.5, 9, 6.2, 7, 6.2, .cloth(0x5A4638)); b.box(0, 0, 0, 18, 0, 18, nil); b.box(5, 2, 13, 13, 9, 14, skin); b.eyes(9, 5, 14, gap: 2, h: 2, Vox(0x2A1A18)); for r in 0..<4 { b.plate(9.5, 9.5, 10 + r, 9.3 - Float(r) * 1.7, r % 2 == 0 ? straw : straw.dim(0.9)) }; b.plate(9.5, 9.5, 14, 3, straw); for (x, z, c) in [(4, 14, 0xF4A0B8), (7, 16, 0xFFFFFF), (12, 16, 0xFFD25A), (15, 13, 0xC8A0F0)] as [(Int, Int, UInt32)] { b.box(x, 12, z, x + 1, 13, z + 1, Vox(c, 0.25)) }
        }, torso: { b in b.ember(6); for y in [3, 4, 8, 9] { b.box(0, y, 0, 11, y, 8, peach) }; b.box(0, 12, 0, 11, 12, 8, Vox.cloth(0xF4E8D0)) }, arm: { b, _ in b.box(0, 4, 0, 8, 11, 8, sage); b.box(0, 6, 0, 8, 7, 8, peach); b.box(0, 4, 0, 8, 4, 8, Vox.cloth(0xF4E8D0)) }, extra: { q in [q.cape(S, 13, 11, sage, peach)] })
        // Zalele Setei: solzi de aramă crăpați, cu un burduf gol pe spate
        let copper = Vox.bronze(0xB86A3C), sand = Vox.cloth(0xD8B888)
        figure("hero_parched", Look(cloth: copper, trim: sand, skin: skin, leg: sand.dim(0.7)), wide: 12, head: { b in
            b.ball(9.5, 7, 9, 6.6, 7.4, 6.8, sand); b.box(0, 0, 0, 18, 0, 18, nil); b.box(5, 5, 13, 13, 9, 16, nil); b.box(5, 5, 12, 13, 9, 13, Vox(0x1A1216)); b.eyes(9, 5, 13, gap: 2, h: 3, eye); for y in [2, 4, 11, 13] { b.paint(sand.dim(0.8)) { _, q, _ in q == y } }; b.box(4, 10, 14, 14, 12, 15, copper); b.box(9, 11, 15, 9, 16, 16, copper); b.ball(9.5, 13, 15.5, 1.2, 1.2, 1, Vox(0x5CE0FF, 0.9)); b.box(14, 3, 4, 16, 6, 6, sand)
        }, torso: { b in b.ember(6); b.paint(copper.dim(0.7)) { x, y, z in z == 8 && (x + (y % 2) * 2) % 4 == 0 && y % 2 == 0 }; b.box(0, 10, 0, 11, 12, 8, sand) }, arm: { b, _ in b.ball(4.5, 9.6, 4.5, 4.4, 2.8, 4.4, copper); b.box(1, 1, 1, 7, 4, 7, sand) }, extra: { q in [q.part(.cape, 11, 13, 7, S, pivot: F3(5.5, 12, 6), joint: F3(0, 16 * S, -4.2 * S)) { b in b.ball(5.5, 5, 3.5, 5, 4.6, 3, .leather(0x8A5C34)); b.box(4, 9, 2, 6, 12, 4, .leather(0x6A4426)); b.box(3, 11, 2, 7, 11, 4, copper); b.box(5, 1, 0, 5, 8, 0, .leather(0x5E3C22)) }] })
        garden()
    }

    // MARK: Grădina
    private mutating func garden() {
        let petal = Vox(0xF4ECFF, 0.1, .fur), lilac = Vox(0xB898E8, 0.12, .fur), stem = Vox.bark(0x6E8A70), gold = Vox.bronze(0xE8C878), black = Vox(0x181420), glow = Vox(0xFFE8A8, 1)
        // Cosaș Alb: floare care se rotește, cu petale ascuțite ca niște seceri
        do {
            let s: Float = 0.05
            let bloom = part(.spin, 31, 9, 31, s, pivot: F3(15.5, 4, 15.5), joint: F3(0, 9 * s, 0)) { b in for k in 0..<6 { let a = Float(k) * 1.0472; for q in 0..<16 { let t = Float(q) / 15, r = 3 + 12 * t, c = a + 0.9 * t * t; b.ball(15.5 + r * cos(c), 3.5 + 2.4 * sin(t * 3.1), 15.5 + r * sin(c), 2.4 - 1.7 * t, 0.8, 2.4 - 1.7 * t, t > 0.72 ? .metal(0xE8F0FF) : k % 2 == 0 ? petal : lilac) } }; b.ball(15.5, 4, 15.5, 3.4, 2, 3.4, gold) }
            let head = part(.head, 15, 15, 15, s, pivot: F3(7.5, 0, 7.5), joint: F3(0, 12 * s, 0)) { b in b.ball(7.5, 6, 7.5, 5.4, 5.6, 5.4, petal); b.box(3, 4, 11, 11, 8, 13, black); b.eyes(7, 4, 13, gap: 1, w: 2, h: 4, glow, slant: 1); for (x, z) in [(3, 5), (11, 5), (7, 3)] { b.tube(F3(Float(x), 10, Float(z)), F3(Float(x) + Float(x - 7) * 0.4, 14, Float(z) - 1), 1.3, 0.5, lilac) } }
            let root = part(.still, 9, 10, 9, s, pivot: F3(4.5, 0, 4.5), joint: .zero) { b in b.tube(F3(4.5, 0, 4.5), F3(4.5, 9, 4.5), 1.2, 1.6, stem); for k in 0..<4 { let a = Float(k) * 1.5708 + 0.785; b.tube(F3(4.5, 1, 4.5), F3(4.5 + 4 * cos(a), 0, 4.5 + 4 * sin(a)), 1, 0.6, stem) } }
            models["cosas"] = Model(parts: [root, bloom, head], gait: .crystal, height: 1.35)
        }
        // Grădinarul Orb: uriaș din trunchiuri albe, cu o cunună peste ochi, foarfecă și stropitoare
        do {
            func only(_ p: Part, _ from: Int, _ to: Int = 9) -> Part { var q = p; q.from = from; q.to = to; return q }
            let z: Float = 0.085, bark = Vox(0xE4DEE8, 0, .bark), shade = Vox(0xA89CB8, 0, .bark), cloth = Vox.cloth(0x4A3E78), moss = Vox(0x7A9A88, 0, .fur), ember = Vox(0xFFB84A, 1), steel = Vox.metal(0xC8D0E4)
            let gown = part(.robe, 37, 24, 33, z, pivot: F3(18.5, 0, 16.5), joint: .zero) { b in for y in 0..<24 { let t = Float(y) / 23, r = 16.4 - 7.6 * t; b.ball(18.5, Float(y) + 0.5, 16.5, r, 0.8, r * 0.88, y < 3 ? moss : (y / 3) % 4 == 3 ? cloth.dim(1.35) : cloth) }; for k in 0..<14 { let a = Float(k) * 0.449; b.tube(F3(18.5 + 15 * cos(a), 1, 16.5 + 13 * sin(a)), F3(18.5 + 17.6 * cos(a), 0, 16.5 + 15.6 * sin(a)), 1.6, 0.8, bark) }; for k in 0..<26 { let a = Float(k) * 2.4, y = 3 + 16 * hash(k, 2), r = 16.4 - 7.6 * y / 23; b.ball(18.5 + r * cos(a), y, 16.5 + r * 0.88 * sin(a), 1.4, 1.2, 1.4, k % 3 == 0 ? lilac : petal) }; b.box(14, 4, 30, 23, 20, 32, nil) }
            let torso = part(.body, 29, 21, 19, z, pivot: F3(14.5, 0, 9), joint: F3(0, 22 * z, 0)) { b in b.ball(14.5, 9, 9, 10, 10.6, 7.4, bark); b.paint(shade) { x, y, q in (x + Int(2.4 * sin(Float(y) * 0.5)) + q / 4) % 5 == 0 }; b.box(4, 15, 2, 24, 18, 16, moss); b.ball(14.5, 8.5, 15.4, 4.2, 5, 2.4, black); b.ball(14.5, 8, 16, 2.4, 3, 1.6, ember); for x in [11, 14, 17] { b.box(x, 4, 17, x, 13, 17, bark) } }
            let head = part(.head, 27, 29, 23, z, pivot: F3(13.5, 0, 10), joint: F3(0, 42 * z, 3 * z)) { b in
                b.ball(13.5, 8, 10, 7.4, 8, 7, bark); b.box(8, 3, 15, 18, 5, 17, black); for x in [9, 12, 15, 17] { b.box(x, 3, 16, x, 5, 17, bark) }; b.paint(shade) { x, y, _ in y < 7 && x % 4 == 1 }
                for k in 0..<26 { let a = Float(k) * 0.2417; b.ball(13.5 + 7.8 * cos(a), 9.6 + 0.8 * sin(Float(k) * 2), 10 + 7.4 * sin(a), 1.9, 1.8, 1.9, k % 4 == 0 ? glow.dim(0.9) : k % 2 == 0 ? lilac : petal) }
                b.box(7, 1, 14, 20, 2, 16, moss); for (x, l) in [(8, 0), (11, 0), (14, 0), (17, 0)] { b.box(x, l, 15, x + 1, 2, 16, moss) }
                for (x, y, q, r) in [(4.5, 25, 8, 1.8), (22.5, 26, 8, 1.8), (9, 28, 6, 1.5), (18, 28, 6, 1.5)] as [(Float, Float, Float, Float)] { b.tube(F3(13.5 + (x - 13.5) * 0.45, 14, 9), F3(x, y, q), r, 0.7, bark); b.ball(x, y, q, 2.2, 1.6, 2.2, petal) }
            }
            let bloom = only(part(.head, 47, 33, 35, z, pivot: F3(23.5, 0, 16), joint: F3(0, 50 * z, -1 * z)) { b in for k in 0..<7 { let a = Float(k) * 0.449 + 0.224, r: Float = 20, x = 23.5 + r * cos(a), y = 4 + 25 * sin(a); b.tube(F3(23.5, 2, 14), F3(x, y, 12), 1.8, 0.8, bark); b.ball(x, y, 12, 3.4, 2.6, 3.4, k % 2 == 0 ? lilac : petal); b.ball(x, y, 15, 1.4, 1.4, 1.2, glow) } }, 1)
            let cracks = only(part(.body, 31, 23, 21, z, pivot: F3(15.5, 0, 10), joint: F3(0, 21.5 * z, 0)) { b in for (x0, y0, x1, y1) in [(15, 14, 6, 21), (15, 14, 25, 20), (15, 6, 8, 1), (15, 6, 23, 1), (11, 10, 5, 11), (19, 10, 26, 11)] as [(Float, Float, Float, Float)] { for k in 0...12 { let t = Float(k) / 12, x = mix(x0, x1, t), y = mix(y0, y1, t) + 0.9 * sin(Float(k) * 2.1), e = max(0.1, 1 - ((x - 15.5) / 11) * ((x - 15.5) / 11)).squareRoot(); b.ball(x, y, 10 + 7.6 * e, 0.9, 0.9, 1, ember) } } }, 2)
            let ring = only(part(.orbit, 63, 11, 63, z, pivot: F3(31.5, 5.5, 31.5), joint: F3(0, 28 * z, 0)) { b in for k in 0..<8 { let a = Float(k) * 0.7854, x = 31.5 + 28 * cos(a), q = 31.5 + 28 * sin(a); b.ball(x, 5.5, q, 2.4, 3.4, 2.4, k % 2 == 0 ? glow : lilac); b.ball(x, 8, q, 1, 2, 1, .init(0xFFFFFF, 1)) } }, 3)
            let right = part(.armR, 17, 43, 21, z, pivot: F3(8.5, 40, 8.5), joint: F3(-13 * z, 40 * z, 0)) { b in b.ball(8.5, 38, 8.5, 5.4, 3.8, 5.2, moss); b.tube(F3(8.5, 38, 8.5), F3(8.5, 22, 9), 3, 2.4, bark); b.ball(8.5, 21, 9, 3.4, 3, 3.4, shade); for m: Float in [-1, 1] { b.tube(F3(8.5, 20, 10), F3(8.5 + m * 4.4, 12, 11), 1.2, 1.2, gold); b.tube(F3(8.5 - m * 1.2, 14, 11), F3(8.5 + m * 2.6, 0.6, 12), 2.2, 0.6, steel) }; b.ball(8.5, 14, 11.6, 1.4, 1.4, 1.4, ember) }
            let left = part(.armL, 23, 37, 25, z, pivot: F3(11.5, 34, 8.5), joint: F3(13 * z, 40 * z, 0)) { b in b.ball(11.5, 32, 8.5, 5.4, 3.8, 5.2, moss); b.tube(F3(11.5, 32, 8.5), F3(11.5, 16, 9), 3, 2.4, bark); b.ball(11.5, 15, 9, 3.4, 3, 3.4, shade); for y in 1..<11 { b.ball(11.5, Float(y) + 0.5, 11, 5.4 - Float(y) * 0.12, 0.7, 5.4 - Float(y) * 0.12, y % 4 == 1 ? gold : .metal(0x5A6A98)) }; b.tube(F3(11.5, 4, 15), F3(11.5, 11, 22), 1.4, 1, gold); b.ball(11.5, 11.5, 22.5, 2, 1.4, 1.6, gold); b.ball(11.5, 9, 23.6, 0.9, 2.4, 0.8, Vox(0x9CF0E4, 0.8)); b.ring(11.5, 12.5, 10, 3, 0.9, gold) }
            models["gradinarul"] = Model(parts: [gown, torso, head, bloom, cracks, ring, right, left], gait: .floaty, height: 5.3)
        }
    }
}
