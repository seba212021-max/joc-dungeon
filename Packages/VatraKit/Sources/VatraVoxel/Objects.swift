import Foundation

/// Obiectele din lume și din tabără, plus prada.
extension ModelLibrary {
    mutating func objects() {
        let gold = Vox.bronze(0xE8B050), wood = Vox.bark(0x8A5C36), dark = Vox.bark(0x5E3E28), pale = Vox.bark(0xB98A54), iron = Vox.metal(0x6A6470)
        // cufere: scânduri, chingi rotunjite, broască cu rună
        func chest(_ id: String, _ plank: Vox, _ band: Vox, _ rune: Vox) {
            let s: Float = 0.052, W = 19, D = 14
            let base = part(.still, W, 10, D, s, pivot: F3(9.5, 0, 7), joint: .zero) { b in
                b.box(0, 0, 0, W - 1, 8, D - 1, plank); b.shadeRows(3, 3, 0.7); b.shadeRows(6, 6, 0.7); b.box(2, 2, 2, W - 3, 8, D - 3, nil); b.box(2, 2, 2, W - 3, 4, D - 3, Vox(0xFFC83C, 0.55)); b.paint(Vox(0xFFF0A0, 0.9)) { x, y, z in y == 4 && x > 1 && x < W - 2 && z > 1 && z < D - 2 && hash(x, z) > 0.75 }
                for x in [2, 9, 16] { b.box(x, 0, 0, x, 8, 0, band); b.box(x, 0, D - 1, x, 8, D - 1, band) }; b.box(0, 0, 0, W - 1, 0, D - 1, band); b.box(0, 8, 0, W - 1, 8, 1, band); b.box(0, 8, D - 2, W - 1, 8, D - 1, band)
                for (x, z) in [(0, 0), (W - 1, 0), (0, D - 1), (W - 1, D - 1)] { b.box(x, 0, z, x, 9, z, band) }
            }
            let lid = part(.lid, W, 8, D + 1, s, pivot: F3(9.5, 0, 0), joint: F3(0, 9 * s, -7 * s)) { b in
                for x in 0..<W { for z in 0..<D { let q = (Float(z) - 6.5) / 7, h = Int((1 - q * q).squareRoot() * 6.4); for y in 0...max(0, h) where y >= h - 1 || x == 0 || x == W - 1 || z == 0 || z == D - 1 { b[x, y, z] = x == 0 || x == W - 1 || x == 2 || x == 9 || x == 16 ? band : z % 4 == 0 ? plank.dim(0.7) : plank } } }
                b.box(7, 0, D - 1, 11, 3, D, band); b.box(8, 0, D, 10, 2, D, rune); b[9, 1, D] = Vox(0x2A1820)
            }
            models[id] = Model(parts: [base, lid], gait: .still, height: 0.85)
        }
        chest("cufar", wood, gold, Vox(0xFFD870, 1)); chest("cufar_secret", Vox.cloth(0x4A3A86), .bronze(0xC8D8F0), Vox(0x7FF0E0, 1))
        single("lada", 15, 15, 15, 0.052) { b in
            b.box(0, 0, 0, 14, 13, 14, pale); b.shadeRows(4, 4, 0.72); b.shadeRows(9, 9, 0.72); for x in [0, 1, 13, 14] { b.box(x, 0, 0, x, 13, 0, dark); b.box(x, 0, 14, x, 13, 14, dark); b.box(0, 0, x, 0, 13, x, dark); b.box(14, 0, x, 14, 13, x, dark) }
            for k in 2..<13 { for z in [0, 14] { b[k, k, z] = dark; b[k + 1, k, z] = dark }; for x in [0, 14] { b[x, k, k] = dark; b[x, k, k + 1] = dark } }
            b.box(0, 13, 0, 14, 13, 14, dark); b.box(2, 13, 2, 12, 13, 12, pale); b.paint(pale.dim(0.7)) { x, y, z in y == 13 && x % 4 == 0 && x > 1 && x < 13 && z > 1 && z < 13 }; for (x, z) in [(0, 0), (14, 0), (0, 14), (14, 14)] { b[x, 13, z] = gold; b[x, 0, z] = gold; b[x, 12, z] = gold }
        }
        single("butoi", 14, 18, 14, 0.052) { b in for y in 0..<17 { let r = 5.2 + 1.5 * sin(Float(y) / 16 * .pi); b.plate(7, 7, y, r, y == 3 || y == 13 ? iron : pale) }; b.paint(dark) { x, y, z in y != 3 && y != 13 && (x + z) % 4 == 0 && y < 16 }; b.plate(7, 7, 16, 4.4, Vox.bark(0x7A5230)) }

        // vatra: bol mare de piatră cu inel de bronz, rune și lespezi ridicate
        single("vatra", 38, 20, 38, 0.056) { b in
            for y in 0..<10 { let r: Float = y < 2 ? 18.6 : y < 4 ? 14 : 12.6 + Float(y) * 0.55; b.plate(19, 19, y, r, Vox(y < 2 ? 0x6E6874 : 0x857C86)) }
            b.speckle(Vox(0x5E5864), 0.16); b.paint(Vox(0x4C4650)) { x, y, z in y < 2 && (abs(x - z) < 1 || abs(x + z - 37) < 1) }
            for y in 5..<10 { b.plate(19, 19, y, 13.6, nil) }; b.plate(19, 19, 4, 13.6, Vox(0x2A1C1E)); b.plate(19, 19, 3, 13.6, Vox(0x2A1C1E))
            b.paint(gold) { x, y, z in let a = Float(x) - 18.5, c = Float(z) - 18.5; return y == 9 && a * a + c * c > 15.6 * 15.6 }
            b.paint(Vox(0xFF8A2A, 1)) { x, y, z in let a = atan2(Float(z) - 18.5, Float(x) - 18.5); return y >= 5 && y <= 7 && (Int((a + .pi) * 8 / .pi) % 2 == 0) && (y == 6 || Int((a + .pi) * 32 / .pi) % 4 == 1) }
            for k in 0..<8 { let a = Float(k) * .pi / 4 + 0.39, x = 18.5 + 16.4 * cos(a), z = 18.5 + 16.4 * sin(a), h: Float = k % 2 == 0 ? 17 : 12; b.tube(F3(x, 1, z), F3(x - 2.4 * cos(a), h, z - 2.4 * sin(a)), 2.1, 1.3, Vox(0x978E98)); let q = F3(x - 2.4 * cos(a), h, z - 2.4 * sin(a)); if k % 2 == 0 { b.ball(q.x, q.y + 1, q.z, 1.7, 1.5, 1.7, gold) } }
            b.box(10, 4, 17, 27, 6, 20, dark); b.box(17, 6, 10, 20, 8, 27, wood)
        }
        single("jar", 20, 8, 20, 0.056) { b in b.ball(10, 0, 10, 9.6, 6.4, 9.6, Vox(0x5A2018)); b.paint(Vox(0xFF6A1E, 1)) { x, y, z in hash(x, y, z) > 0.45 }; b.paint(Vox(0xFFD060, 1)) { x, y, z in hash(x, y, z) > 0.82 } }
        // portal cu cadru din pietre și chei de bronz
        single("portal", 30, 40, 7, 0.056) { b in
            for k in 0..<120 { let a = Float(k) / 120 * 6.2832, x = 15 + 12.2 * cos(a), y = 20.5 + 17.6 * sin(a), g = k / 8 % 2 == 0; b.ball(x, y, 3.5, 2.1, 2.1, g ? 3 : 2.4, Vox(g ? 0x7E7690 : 0x625A74)) }
            for k in 0..<8 { let a = Float(k) * .pi / 4, x = 15 + 12.2 * cos(a), y = 20.5 + 17.6 * sin(a); b.box(Int(x) - 1, max(0, Int(y) - 1), 5, Int(x) + 1, Int(y) + 1, 6, gold); b[Int(x), Int(y), 6] = Vox(0xFFB04A, 1) }
            b.box(4, 0, 0, 25, 2, 6, Vox(0x7E7690)); b.box(6, 2, 1, 23, 3, 5, Vox(0x625A74))
        }
        single("portal_miez", 24, 35, 1, 0.056, pivot: F3(12, -3, 0.5)) { b in for y in 0..<35 { for x in 0..<24 { let a = (Float(x) - 11.5) / 11, c = (Float(y) - 17) / 16.4, r = (a * a + c * c).squareRoot(); if r < 1 { let w = sin(atan2(c, a) * 3 + r * 9); b[x, y, 0] = Vox(w > 0.45 ? 0xFFE08A : w > -0.3 ? 0xFF9A3A : 0xD8501E, 1) } } } }
        // masa hărții: pergament cu cele cinci zone
        single("harta", 28, 16, 20, 0.052) { b in
            for (x, z) in [(2, 2), (25, 2), (2, 17), (25, 17)] { b.box(x - 1, 0, z - 1, x + 1, 10, z + 1, dark); b.box(x - 1, 0, z - 1, x + 1, 1, z + 1, gold) }; b.box(0, 11, 0, 27, 12, 19, wood); b.shadeRows(11, 11, 0.7)
            b.box(3, 13, 3, 24, 13, 16, Vox.cloth(0xEAD8A6)); b.box(3, 13, 3, 3, 14, 16, Vox.cloth(0xD4BC84)); b.box(24, 13, 3, 24, 14, 16, Vox.cloth(0xD4BC84))
            for (k, p) in [(6, 13), (9, 8), (13, 11), (17, 6), (21, 10)].enumerated() { b[p.0, 13, p.1] = Vox([0x58C890, 0x3AA0E0, 0xF08CA0, 0xFF7A2A, 0xA060F0][k], 0.9); b[p.0 + 1, 13, p.1] = b[p.0, 13, p.1] }
            for (x, z) in [(7, 11), (8, 10), (10, 9), (12, 10), (14, 9), (15, 8), (18, 7), (19, 8)] { b[x, 13, z] = Vox(0x8A5A34) }; b.box(1, 13, 1, 2, 15, 2, Vox(0xFFF0C0, 0.4)); b[1, 15, 1] = Vox(0xFFB040, 1)
        }
        single("nicovala", 22, 15, 11, 0.045) { b in
            b.ball(11, 0, 5.5, 8, 4.4, 5.4, dark); b.box(6, 4, 2, 15, 5, 8, iron); b.box(8, 6, 3, 13, 9, 7, .metal(0x514C58)); b.box(4, 10, 1, 17, 13, 9, .metal(0x7C7684)); b.box(18, 11, 3, 19, 13, 7, .metal(0x7C7684)); b.box(20, 12, 4, 21, 13, 6, .metal(0x7C7684)); b.box(1, 11, 3, 3, 13, 7, .metal(0x7C7684)); b.box(6, 14, 4, 14, 14, 5, Vox(0xFF8A2A, 1)); b.box(12, 14, 4, 14, 14, 5, Vox(0xFFE070, 1))
        }
        // cuptorul fierarului: gură de foc, coș, foale
        single("cuptor", 30, 46, 24, 0.056) { b in
            for y in 0..<20 { let k = y / 5; b.box(k, y, k, 29 - k, y, 23 - k / 2, Vox(0x6C6068)) }; b.paint(Vox(0x564C56)) { x, y, z in y % 4 == 0 || (x + (y / 4 % 2) * 4) % 8 == 0 }; for y in 20..<44 { b.box(9, y, 5, 20, y, 16, Vox(y % 4 == 0 || (y / 4 % 2 == 0 && 12...13 ~= y % 16) ? 0x4C444C : 0x64585F)) }
            b.box(8, 43, 4, 21, 45, 17, iron); b.box(11, 43, 7, 18, 45, 14, Vox(0x2A1A1A))
            for y in 3..<14 { for x in 8..<22 { let a = Float(x) - 14.5, c = Float(max(0, y - 7)); if a * a + c * c * 1.2 < 44 { b.box(x, y, 14, x, y, 23, nil); b[x, y, 13] = Vox(y < 7 ? 0xFFD060 : 0xFF7A20, 1) } } }; b.box(7, 2, 21, 22, 2, 23, gold); b.paint(gold) { x, y, z in z >= 21 && y > 2 && y < 16 && { let a = Float(x) - 14.5, c = Float(max(0, y - 7)), r = a * a + c * c * 1.2; return r >= 44 && r < 64 }() }
            b.box(2, 5, 18, 5, 6, 23, iron); b.box(24, 5, 18, 27, 6, 23, iron)
        }
        // taraba: coviltir cu franjuri, sticle, lăzi cu marfă
        single("taraba", 40, 40, 24, 0.052) { b in
            for x in [1, 38] { for z in [1, 22] { b.box(x - 1, 0, z - 1, x + 1, z < 10 ? 34 : 30, z + 1, dark) } }
            b.box(0, 11, 9, 39, 13, 23, wood); b.shadeRows(11, 11, 0.7); b.box(1, 0, 20, 38, 10, 20, .cloth(0x7A2F4E)); b.paint(.cloth(0xE8B860)) { x, y, z in z == 20 && y < 11 && (y == 1 || y == 2 || (x % 8 == 4 && y > 4 && y < 9)) }
            for x in 0..<40 { let c = Vox.cloth(x / 5 % 2 == 0 ? 0xC8463C : 0xF4E6C8); for z in 0..<24 { b[x, 36 - z / 4, z] = c; b[x, 35 - z / 4, z] = c }; let h = 28 - (x % 5 == 0 || x % 5 == 4 ? 0 : 1) - (x % 5 == 2 ? 1 : 0); b.box(x, h, 23, x, 31, 23, c) }
            for (x, c) in [(4, 0x5CD8F0), (9, 0xFF6A7A), (14, 0x9CF070)] as [(Int, UInt32)] { b.ball(Float(x) + 0.5, 15.8, 16, 2, 2.2, 2, Vox(c, 0.6)); b.box(x, 18, 15, x, 19, 16, .bark(0xD8C8A0)) }
            b.box(19, 14, 12, 27, 16, 19, pale); b.paint(Vox(0xFFCC44, 0.5)) { x, y, z in y == 16 && x > 19 && x < 27 && z > 12 && z < 19 }; b.box(31, 14, 13, 36, 14, 18, .cloth(0x5A3A86)); b.ball(33.5, 17, 15.5, 2.4, 2.4, 2.4, Vox(0xC77BFF, 0.7)); b.box(32, 14, 14, 34, 14, 16, gold)
            b.box(6, 26, 21, 6, 29, 21, iron); b.box(5, 22, 20, 7, 25, 22, Vox(0xFFD070, 1)); b.box(33, 26, 21, 33, 29, 21, iron); b.box(32, 22, 20, 34, 25, 22, Vox(0xFFD070, 1))
        }
        // cort cu deschidere, faldi și lumină înăuntru
        single("cort", 46, 34, 40, 0.058) { b in
            for z in 0..<40 { for y in 0..<32 { let half = 22 - Float(y) * 0.68, sag = 1.2 * sin(Float(y) / 32 * .pi); let q = Int(half - sag); guard q >= 0 else { continue }; let c = Vox.cloth(z / 6 % 2 == 0 ? 0xB8502E : 0xE6D2A0); for t in 0..<2 where q - t >= 0 { b[22 - q + t, y, z] = c; b[23 + q - t, y, z] = c }; if z == 1 || z == 37 { for x in (22 - q)...(23 + q) { let open = z == 37 && abs(Float(x) - 22.5) < 9 - Float(y) * 0.36 && y < 24; if !open { b[x, y, z] = .cloth(z == 37 ? 0xC86038 : 0x9A4428) } } } } }
            for z in 0..<40 { b.box(22, 31, z, 23, 32, z, dark) }; b.box(22, 0, 38, 23, 33, 39, dark); b.box(21, 32, 38, 24, 33, 39, gold); b.box(22, 0, 38, 23, 23, 39, nil); b.box(8, 0, 4, 37, 1, 36, .cloth(0x6A3A52)); b.box(12, 2, 6, 20, 5, 28, .cloth(0x4A7AA0)); b.box(12, 6, 6, 20, 7, 10, .cloth(0xF0E6D0)); b.box(27, 2, 10, 32, 6, 15, pale); b.box(29, 7, 12, 30, 9, 13, Vox(0xFFD070, 1))
            for (x, z) in [(0, 6), (45, 6), (0, 34), (45, 34)] { b.box(x, 0, z, x, 3, z, dark) }
        }
        single("felinar", 9, 40, 9, 0.052) { b in b.box(3, 0, 3, 5, 1, 5, iron); b.box(4, 2, 4, 4, 30, 4, dark); b.box(4, 31, 4, 8, 31, 4, dark); b.box(7, 29, 4, 7, 30, 4, iron); b.box(6, 28, 3, 8, 28, 5, gold); b.box(6, 24, 3, 8, 27, 5, Vox(0xFFCE6A, 1)); b.box(6, 23, 3, 8, 23, 5, gold) }
        // soclu de trofeu, gol la început
        single("fanion", 9, 11, 2, 0.034, pivot: F3(4.5, 11, 1)) { b in for y in 0..<11 { let w = (y + 1) / 2; if y == 10 { b.box(0, 10, 0, 8, 10, 1, Vox(0xF4E2B8)) } else { b.box(4 - min(4, w), y, 0, 4 + min(4, w), y, 1, Vox(0xF2F2F2, 0, .cloth)) } } }
        single("soclu", 22, 13, 22, 0.052) { b in b.box(0, 0, 0, 21, 2, 21, Vox(0x6A6672)); b.box(2, 3, 2, 19, 9, 19, Vox(0x837C8A)); b.box(1, 10, 1, 20, 12, 20, Vox(0x948C9A)); b.speckle(Vox(0x5E5866), 0.12); for f in 0..<2 { for k in 7...14 { let p = f == 0 ? (k, 19) : (19, k); b[p.0, 6, p.1] = gold; if k == 10 || k == 11 { b[p.0, 7, p.1] = gold; b[p.0, 5, p.1] = gold } } } }
        single("cupa_apa", 20, 14, 20, 0.052) { b in for y in 0..<12 { let r: Float = y < 6 ? 2.6 : 4 + Float(y - 6) * 1.2; b.plate(10, 10, y, r, Vox(0x7FA8B8)) }; b.plate(10, 10, 11, 8, Vox(0x4CC8F0, 0.7)); b.paint(Vox(0xD8F8FF, 0.8)) { x, y, z in y == 11 && hash(x / 2, z / 2) > 0.7 && abs(x - 10) < 7 && abs(z - 10) < 7 } }

        // Pradă
        single("moneda", 9, 9, 3, 0.036, pivot: F3(4.5, 4.5, 1.5)) { b in for y in 0..<9 { for x in 0..<9 { let a = Float(x) - 4, c = Float(y) - 4, r = a * a + c * c; if r < 20 { b.box(x, y, 0, x, y, 2, Vox(r > 11 ? 0xE8A030 : 0xFFD050, 0.45)) } } }; for (x, y) in [(4, 2), (3, 3), (5, 3), (4, 4), (4, 5), (3, 5), (5, 5), (4, 6)] { b[x, y, 0] = Vox(0xFFF6B8, 0.8); b[x, y, 2] = Vox(0xFFF6B8, 0.8) } }
        single("inima", 13, 12, 6, 0.038, pivot: F3(6.5, 6, 3)) { b in b.ball(3.7, 8, 3, 3.7, 3.6, 3, Vox(0xF03A50, 0.55)); b.ball(9.3, 8, 3, 3.7, 3.6, 3, Vox(0xF03A50, 0.55)); for y in 0..<8 { b.box(6 - y * 5 / 6, y, 1, 6 + y * 5 / 6, y, 4, Vox(y < 3 ? 0xC82840 : 0xF03A50, 0.55)) }; b.box(2, 9, 5, 3, 10, 5, Vox(0xFFD8DC, 0.9)) }
        single("sageti", 9, 18, 5, 0.038, pivot: F3(4.5, 9, 2.5)) { b in for (k, x) in [1, 4, 7].enumerated() { b.box(x, 2, 2, x, 14 + k % 2, 2, pale); b.box(x - 1, 14 + k % 2, 2, x + 1, 15 + k % 2, 2, .metal(0xDCE6EE)); b[x, 16 + k % 2, 2] = .metal(0xDCE6EE); b.box(x - 1, 0, 2, x + 1, 2, 2, .cloth(0xE05A3A)); b.box(x, 0, 1, x, 2, 3, .cloth(0xF0E0C0)) }; b.box(0, 7, 1, 8, 9, 3, .leather(0x6A4028)) }
        single("esenta", 7, 10, 7, 0.036, pivot: F3(3.5, 5, 3.5)) { b in for y in 0..<10 { b.plate(3.5, 3.5, y, 3.4 * (1 - abs(Float(y) - 4.5) / 5.4), Vox(y > 5 ? 0xD8FCFF : 0x5CE4FF, 0.9)) } }
        single("relicva", 15, 18, 15, 0.038, pivot: F3(7.5, 9, 7.5)) { b in b.ball(7.5, 9, 7.5, 4, 4, 4, Vox(0x6CF0DC, 1)); for k in 0..<48 { let a = Float(k) / 48 * 6.2832; b.ball(7.5 + 6.4 * cos(a), 9 + 7.6 * sin(a), 7.5, 0.9, 0.9, 1.1, gold); b.ball(7.5, 9 + 1.2 * sin(a * 2), 7.5 + 6.4 * cos(a), 0.7, 0.7, 0.7, gold) }; b.ball(7.5, 17, 7.5, 1.3, 1, 1.3, Vox(0xFFE08A, 1)); b.box(6, 0, 6, 8, 1, 8, gold) }
        for (id, c, k) in [("comun", 0xC9D4DE, 0), ("rar", 0x5AB0FF, 1), ("unic", 0xFFA02E, 2), ("mitic", 0xFF5AC8, 3)] as [(String, UInt32, Int)] { // traistă, lădiță legată, sipet încoronat
            single("prada_" + id, 16, 17, 16, 0.036, pivot: F3(8, 8, 8)) { b in
                if k == 0 { b.ball(8, 5.5, 8, 6.4, 5.6, 6.4, .leather(0x9A6A3E)); b.box(6, 11, 6, 9, 12, 9, .cloth(0xE0D0A0)); b.ball(8, 13.5, 8, 3, 2, 3, .leather(0x7E5432)) }
                else { b.box(2, 1, 3, 13, 9, 12, k == 1 ? .leather(0x35608E) : k == 2 ? .leather(0x7A2C1E) : .leather(0x3A1E48)); b.box(2, 10, 4, 13, 11, 11, k == 1 ? .leather(0x4A7CB0) : k == 2 ? .leather(0x9A3C24) : .leather(0x5C2E70)); for x in [2, 13] { b.box(x, 1, 3, x, 11, 12, gold) }; b.box(2, 5, 3, 13, 5, 12, gold); if k == 3 { for (x, h) in [(3, 14), (5, 13), (7, 16), (8, 16), (10, 13), (12, 14)] { b.box(x, 12, 7, x, h, 8, Vox(h > 14 ? 0xFFE0F6 : 0xFF5AC8, 0.9)) } }; if k == 2 { for x in [3, 7, 8, 12] { b.box(x, 12, 7, x, x == 7 || x == 8 ? 15 : 13, 8, Vox(0xFFC040, 0.9)) } } }
                b.box(6, 3, 12, 9, 7, 14, Vox(c, 1)); b[7, 5, 14] = Vox(0xFFFFFF, 1); b[8, 5, 14] = Vox(0xFFFFFF, 1)
            }
        }
        single("sageata", 3, 3, 14, 0.042, pivot: F3(1.5, 1.5, 9)) { b in b.box(1, 1, 0, 1, 1, 10, pale); b.box(0, 1, 11, 2, 1, 11, Vox(0xF0F6FC, 0.7)); b.box(1, 1, 11, 1, 1, 13, Vox(0xF0F6FC, 0.7)); b.box(0, 1, 0, 2, 1, 2, Vox(0xE05A3A, 0.5)); b.box(1, 0, 0, 1, 2, 2, Vox(0xF0E0C0, 0.3)) }
        single("sfera", 9, 9, 9, 0.055, pivot: F3(4.5, 4.5, 4.5)) { b in b.ball(4.5, 4.5, 4.5, 4.5, 4.5, 4.5, Vox(0xFFFFFF, 0.9)); b.speckle(Vox(0xC0C0C0, 0.9), 0.25) }
        single("licar", 11, 15, 11, 0.036, pivot: F3(5.5, 7.5, 5.5)) { b in b.box(2, 2, 2, 8, 10, 8, Vox(0xFFD878, 1)); b.box(1, 0, 1, 9, 1, 9, gold); b.box(1, 11, 1, 9, 11, 9, gold); b.box(3, 12, 3, 7, 12, 7, gold); b.box(5, 13, 5, 5, 14, 5, gold); for (x, z) in [(2, 2), (8, 2), (2, 8), (8, 8)] { b.box(x, 2, z, x, 10, z, gold) }; b.box(4, 5, 8, 4, 7, 8, Vox(0x4A2418)); b.box(6, 5, 8, 6, 7, 8, Vox(0x4A2418)) }
        single("bariera", 20, 36, 5, 0.05) { b in
            for x in [0, 1, 18, 19] { b.box(x, 0, 0, x, 35, 4, iron) }; b.box(0, 33, 0, 19, 35, 4, iron); b.box(0, 0, 0, 19, 1, 4, iron); for x in stride(from: 4, through: 16, by: 4) { b.box(x, 2, 2, x, 32, 2, Vox(0xFF8A34, 0.9)) }
            for y in 0..<14 { for x in 0..<14 { let a = abs(Float(x) - 6.5) + abs(Float(y) - 6.5); if a > 4.6 && a < 6.6 { b[x + 3, y + 11, 3] = Vox(0xFFD070, 1) } } }; for y in [5, 28] { b.box(2, y, 1, 17, y + 1, 3, gold) }
        }
    }
}
