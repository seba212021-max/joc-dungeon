import Foundation

extension ModelLibrary {
    /// Boșii. Piesele cu `from`/`to` apar sau dispar odată cu faza: fiecare fază îi schimbă silueta.
    mutating func bosses() {
        let black = Vox(0x120C10), tooth = Vox(0xF6ECD4)
        func only(_ p: Part, _ from: Int, _ to: Int = 9) -> Part { var q = p; q.from = from; q.to = to; return q }
        // Gârbovul: movilă de rădăcini cocoșată sub o pădure întreagă
        do {
            let z: Float = 0.078, wood = Vox.bark(0x6E4E32), deep = Vox.bark(0x463020), moss = Vox(0x638C3C, 0, .fur), spore = Vox(0x8CFFD0, 1)
            let body = part(.body, 33, 31, 29, z, pivot: F3(16.5, 0, 13), joint: F3(0, 5 * z, 0)) { b in
                b.ball(16.5, 10, 13, 14, 12, 11.4, wood); b.ball(16.5, 19, 8.5, 15, 10.5, 8.6, moss); b.paint(moss.dim(1.25)) { x, y, q in y > 17 && hash(x / 3, y / 2, q / 3) > 0.62 }; b.paint(deep) { x, y, q in y < 17 && (x + Int(3 * sin(Float(y) * 0.5))) % 6 == 0 }
                // chipul: trei crestături adânci sub o frunte de lemn
                b.box(7, 10, 20, 26, 16, 28, nil); b.box(7, 10, 19, 26, 16, 21, deep); b.box(6, 16, 18, 27, 19, 25, wood); b.box(8, 15, 20, 13, 16, 25, wood); b.box(20, 15, 20, 25, 16, 25, wood); b.box(15, 11, 20, 18, 17, 24, wood.dim(1.15))
                b.box(8, 11, 22, 12, 14, 22, spore); b.box(21, 11, 22, 25, 14, 22, spore); b[12, 14, 22] = deep; b[21, 14, 22] = deep; b[11, 14, 22] = deep; b[22, 14, 22] = deep; b.box(10, 12, 22, 11, 13, 22, black); b.box(22, 12, 22, 23, 13, 22, black)
                b.box(9, 3, 21, 24, 7, 27, nil); b.box(9, 3, 19, 24, 7, 21, black); for x in stride(from: 9, to: 24, by: 3) { b.box(x, 6, 22, x + 1, 7, 23, tooth); b.box(x + 1, 3, 22, x + 1, 4, 23, tooth) }; b.box(8, 1, 19, 25, 3, 24, wood)
                for (x, q, h) in [(5, 6, 29), (12, 3, 30.5), (22, 5, 30), (28, 8, 28)] as [(Float, Float, Float)] { b.tube(F3(x, 23, q), F3(x + 1, h - 1, q), 1.1, 0.9, Vox(0xE4D8B0, 0, .bark)); b.ball(x + 1, h - 1, q, 3.2, 1.7, 3.2, Vox(0xC8503A, 0, .leather)); b.ball(x + 0.4, h, q + 0.8, 1, 0.8, 1, tooth) }
            }
            let bloom = only(part(.body, 33, 17, 25, z, pivot: F3(16.5, 0, 12), joint: F3(0, 26 * z, -2 * z)) { b in for (x, q, h, k) in [(6, 10, 9, 0), (12, 5, 13, 1), (20, 6, 14, 0), (27, 10, 9, 1), (16, 13, 10, 0)] as [(Float, Float, Float, Int)] { b.tube(F3(x, 0, q), F3(x + (x - 16) * 0.2, h, q - 2), 1.8, 0.7, k == 0 ? Vox.bark(0x8A3A3A) : deep); b.ball(x + (x - 16) * 0.2, h, q - 2, 1.6, 1.8, 1.6, spore) } }, 1)
            let rage = only(part(.body, 33, 25, 5, z, pivot: F3(16.5, 0, 0), joint: F3(0, 7 * z, 7.6 * z)) { b in for (x0, y0, x1, y1) in [(9, 14, 5, 22), (24, 14, 28, 22), (16, 16, 17, 23), (6, 8, 2, 13), (27, 8, 31, 13), (16, 8, 14, 1)] as [(Float, Float, Float, Float)] { b.tube(F3(x0, y0, 3), F3(x1, y1, 2), 0.9, 0.6, Vox(0xFF7A3A, 1)) } }, 2)
            let arms = pair(.armL, .armR, 17, 30, 17, z, pivot: F3(8.5, 27, 8.5), joint: F3(17, 23, 1)) { b in b.tube(F3(8.5, 27, 8.5), F3(8.5, 12, 8.5), 3.6, 3, wood); b.ball(8.5, 6, 8.5, 7.8, 6.4, 7.8, deep); b.ball(8.5, 27, 8, 5.4, 3.6, 5.6, moss); for (x, q) in [(3, 13), (8, 15), (13, 13), (3, 5)] { b.tube(F3(Float(x), 6, Float(q)), F3(Float(x) + 0.5, 0, Float(q)), 2, 1.1, wood) }; b.paint(moss) { x, y, q in y > 9 && y < 13 && hash(x, y, q) > 0.35 }; b.box(7, 13, 12, 9, 16, 12, spore) }
            let legs = pair(.legL, .legR, 13, 7, 14, z, pivot: F3(6.5, 7, 6), joint: F3(8, 7, 0)) { b in b.box(1, 1, 1, 11, 6, 10, deep); b.box(0, 0, 0, 12, 2, 11, deep); for x in [0, 5, 10] { b.box(x, 0, 11, x + 2, 2, 13, wood) } }
            models["garbovul"] = Model(parts: [body, bloom, rage] + arms + legs, gait: .biped, height: 2.9)
        }
        // Matca Apelor: un singur ochi uriaș sub o coroană de coral
        do {
            let z: Float = 0.08, water = Vox(0x1C7AB4, 0.1, .crystal), light = Vox(0x74E4F8, 0.35, .crystal), coral = Vox(0xFF7A94, 0, .bark), glow = Vox(0xFFE0A0, 1)
            let body = part(.body, 33, 31, 33, z, pivot: F3(16.5, 0, 16.5), joint: .zero) { b in
                b.ball(16.5, 6, 16.5, 16.2, 20, 16.2, water); b.paint(light) { x, y, q in y > 20 || hash(x / 2, y / 2, q / 2) < 0.07 || y < 3 && (x + q) % 5 < 2 }; b.paint(water.dim(0.7)) { x, y, _ in y > 3 && y < 7 }
                b.ball(16.5, 14, 27.5, 7.4, 7, 5, Vox(0x0E3A60)); b.ball(16.5, 14, 28.6, 6.2, 5.8, 4.4, Vox(0xF6FBFF, 0.65)); b.ball(16.5, 14, 31, 3.6, 4.4, 1.8, Vox(0x18B0E8, 1)); b.box(16, 11, 32, 17, 17, 32, black); b.box(16, 11, 31, 17, 17, 31, black); b[14, 16, 32] = Vox(0xFFFFFF, 1); b.box(9, 19, 26, 24, 21, 30, water.dim(0.8))
                b.box(8, 4, 28, 25, 6, 32, nil); b.box(8, 4, 27, 25, 6, 28, black); for x in stride(from: 9, to: 25, by: 3) { b.box(x, 6, 28, x, 6, 29, tooth); b[x + 1, 4, 28] = tooth }
            }
            let crown = part(.head, 31, 21, 31, z, pivot: F3(15.5, 0, 15.5), joint: F3(0, 21.5 * z, 0)) { b in
                for k in 0..<44 { let a = Float(k) / 44 * 6.2832; b.box(Int(15.5 + 10 * cos(a)), 0, Int(15.5 + 10 * sin(a)), Int(15.5 + 10 * cos(a)), 3, Int(15.5 + 10 * sin(a)), .bronze(0xF0C060)) }
                for k in 0..<7 { let a = Float(k) * 0.8976 + 1.571, h: Float = k == 0 ? 19 : k % 2 == 0 ? 15 : 11, x = 15.5 + 10 * cos(a), q = 15.5 + 10 * sin(a); b.tube(F3(x, 1, q), F3(x + 2.4 * cos(a), h, q + 2.4 * sin(a)), 1.7, 0.9, coral); b.tube(F3(x + cos(a), h * 0.5, q + sin(a)), F3(x + 3.6 * cos(a + 0.5), h * 0.78, q + 3.6 * sin(a + 0.5)), 1, 0.7, coral); b.ball(x + 2.4 * cos(a), h, q + 2.4 * sin(a), 1.4, 1.4, 1.4, glow) }
            }
            let rings = only(part(.orbit, 47, 7, 47, z, pivot: F3(23.5, 3.5, 23.5), joint: F3(0, 14 * z, 0)) { b in for k in 0..<6 { let a = Float(k) * 1.0472; b.ball(23.5 + 20.5 * cos(a), 3.5, 23.5 + 20.5 * sin(a), 2.6, 3, 2.6, light) } }, 1)
            let spikes = only(part(.body, 33, 21, 33, z, pivot: F3(16.5, 0, 16.5), joint: F3(0, 14 * z, 0)) { b in for k in 0..<7 { let a = Float(k) * 0.8976 + 2.0; if abs(sin(a) - 1) > 0.35 { b.tube(F3(16.5 + 11 * cos(a), 0, 16.5 + 11 * sin(a)), F3(16.5 + 15 * cos(a), 13, 16.5 + 15 * sin(a)), 2, 0.7, Vox(0xC8F6FF, 0.5, .crystal)) } } }, 2)
            let arms = pair(.armL, .armR, 13, 25, 13, z, pivot: F3(6.5, 23, 6.5), joint: F3(17, 18, 2)) { b in for k in 0..<20 { let t = Float(k) / 19; b.ball(6.5 + 2 * sin(t * 4), 23 - 16 * t, 6.5 + 1.5 * sin(t * 5), 3 - 0.9 * t, 1.2, 3 - 0.9 * t, k % 5 == 4 ? light : water) }; b.ball(6.5, 4.4, 6.5, 5, 4.4, 5, light); for x in [2, 6, 10] { b.tube(F3(Float(x), 4, 9), F3(Float(x), 0.5, 11), 1.2, 0.7, coral) } }
            models["matca"] = Model(parts: [body, crown, rings, spikes] + arms, gait: .blob, height: 3.2)
        }
        // Ocnașul Alb: uriaș de sare în lanțuri, cu un felinar stins pe frunte
        do {
            let z: Float = 0.08, salt = Vox(0xF0DAD4), lit = Vox(0xFFF4EE), iron = Vox.metal(0x6A6672), pink = Vox(0xFF9FB4, 0.4, .crystal), red = Vox(0xFF3A4A, 1), rag = Vox.leather(0x5E3A40)
            let body = part(.body, 29, 27, 19, z, pivot: F3(14.5, 0, 9), joint: F3(0, 10 * z, 0)) { b in
                b.box(4, 0, 3, 24, 13, 15, salt); b.box(1, 12, 1, 27, 24, 17, lit); b.ball(14.5, 24, 9, 12, 3, 7, lit); for (x, q) in [(1, 1), (27, 1), (1, 17), (27, 17)] { b.box(x, 12, q, x, 26, q, nil) }; b.box(5, 14, 17, 12, 20, 18, lit); b.box(16, 14, 17, 23, 20, 18, lit); for y in [5, 8, 11] { b.box(9, y, 15, 19, y, 16, salt.dim(0.86)); }; b.box(14, 4, 15, 14, 19, 18, salt.dim(0.8))
                b.paint(pink) { x, y, q in hash(x / 2, y / 3, q / 2) > 0.94 }; b.box(3, 0, 2, 25, 3, 16, rag); b.box(10, 0, 16, 18, 3, 17, rag.dim(1.2)); b.box(12, 1, 17, 16, 3, 18, .bronze())
                for k in 0..<24 { let x = 2 + k, y = 23 - k * 3 / 4; if k % 3 != 2 { b.box(x, y, 18, x + 1, y + 1, 18, iron) } else { b[x, y, 18] = iron.dim(0.7) }; if k % 3 != 2 { b.box(26 - k, y, 18, 27 - k, y + 1, 18, iron) } }; b.box(12, 12, 18, 16, 16, 18, iron.dim(1.2)); b.box(14, 13, 18, 14, 15, 18, black)
            }
            let head = part(.head, 17, 19, 17, z, pivot: F3(8.5, 0, 8.5), joint: F3(0, 36 * z, 2 * z)) { b in
                b.box(2, 0, 2, 14, 11, 14, lit); b.box(1, 10, 1, 15, 13, 15, .leather(0x7A4E58)); b.box(3, 14, 3, 13, 14, 13, .leather(0x7A4E58)); b.box(0, 10, 11, 16, 10, 17 - 1, .leather(0x5E3A40)); b.box(6, 11, 15, 10, 15, 16, .bronze()); b.box(7, 12, 16, 9, 14, 16, Vox(0xFFC050, 1)); b.box(3, 5, 14, 13, 8, 15, black); b.box(4, 5, 15, 6, 6, 15, red); b.box(10, 5, 15, 12, 6, 15, red); b[6, 7, 15] = red; b[10, 7, 15] = red; b.box(3, 9, 14, 13, 9, 16, lit); b.box(4, 0, 14, 12, 3, 15, salt.dim(0.9)); for x in [5, 7, 9, 11] { b.box(x, 2, 15, x, 3, 16, black) }; b.box(1, 3, 6, 1, 6, 9, salt); b.box(15, 3, 6, 15, 6, 9, salt)
            }
            let crystals = only(part(.body, 33, 21, 17, z, pivot: F3(16.5, 0, 9), joint: F3(0, 30 * z, -2 * z)) { b in for (x, q, h, r) in [(4, 8, 13, 2.6), (9, 4, 18, 2.8), (24, 4, 19, 2.8), (29, 8, 13, 2.6), (16, 3, 14, 2.2), (2, 11, 8, 1.8), (31, 11, 8, 1.8)] as [(Float, Float, Float, Float)] { b.tube(F3(x, 0, q), F3(x + (x - 16.5) * 0.2, h, q - 2), r, 0.7, pink) } }, 1)
            let broken = only(part(.body, 29, 23, 3, z, pivot: F3(14.5, 0, 0), joint: F3(0, 12 * z, 9.6 * z)) { b in for (x0, y0, x1, y1) in [(14, 11, 4, 20), (14, 11, 25, 19), (14, 11, 6, 3), (14, 11, 21, 1), (9, 15, 8, 21), (20, 15, 21, 21)] as [(Float, Float, Float, Float)] { b.tube(F3(x0, y0, 1), F3(x1, y1, 1), 0.9, 0.6, red) }; b.ball(14, 11, 1, 2.6, 2.6, 2, Vox(0xFFC0C8, 1)) }, 2)
            let arms = pair(.armL, .armR, 13, 27, 13, z, pivot: F3(6.5, 24.5, 6.5), joint: F3(17.4, 34, 0)) { b in b.box(1, 18, 1, 11, 26, 11, lit); b.box(3, 9, 3, 9, 18, 9, salt); b.box(1, 0, 1, 11, 7, 11, salt.dim(0.93)); b.box(1, 8, 1, 11, 10, 11, iron); b.box(2, 26, 2, 10, 26, 10, pink); for y in [5, 3, 1] { b.box(11, y, 5, 12, y, 7, iron) }; for x in [2, 5, 8] { b.box(x, 0, 11, x + 1, 5, 11, salt) } }
            let legs = pair(.legL, .legR, 11, 12, 12, z, pivot: F3(5.5, 12, 5.5), joint: F3(6.6, 12, 0)) { b in b.box(1, 3, 1, 9, 11, 9, rag); b.box(0, 0, 0, 10, 4, 10, salt.dim(0.85)); b.box(0, 5, 0, 10, 6, 10, iron); for x in [1, 4, 7] { b.box(x, 0, 11, x + 2, 2, 11, salt) } }
            models["ocnasul"] = Model(parts: [body, head, crystals, broken] + arms + legs, gait: .biped, height: 4.0, hand: F3(0, -20 * z, 0))
        }
        // Meșterul Zgură: un cuptor care merge. Fier deschis la culoare, muchii de bronz, foc în piept
        do {
            let z: Float = 0.086, iron = Vox.metal(0x544F62), pale = Vox.metal(0x787488), brass = Vox.bronze(0xE09A48), hot = Vox(0xFF6A1E, 1), core = Vox(0xFFD868, 1)
            let body = part(.body, 33, 29, 23, z, pivot: F3(16.5, 0, 11), joint: F3(0, 8 * z, 0)) { b in
                b.ball(16.5, 13, 11, 15, 15, 10.6, iron); b.box(0, 0, 0, 32, 1, 22, nil); for y in [4, 5, 20, 21] { b.paint(brass) { _, yy, _ in yy == y } }; for k in 0..<12 { let a = Float(k) * 0.5236; for y: Float in [4.5, 20.5] { let r: Float = y < 10 ? 12.4 : 13.4; b.ball(16.5 + r * cos(a), y, 11 + r * 0.7 * sin(a), 1, 1, 1, .bronze(0xFFD080)) } }
                // gura cuptorului
                b.box(8, 6, 18, 25, 18, 22, brass); b.box(10, 7, 18, 23, 16, 22, nil); b.box(10, 7, 18, 23, 16, 20, black); for x in [8, 25] { b.box(x, 17, 18, x, 18, 22, nil) }; b.box(10, 7, 21, 23, 9, 21, hot); b.box(11, 10, 21, 22, 12, 21, hot); b.box(13, 7, 21, 20, 10, 21, core); b.box(13, 13, 21, 14, 14, 21, hot); b.box(18, 13, 21, 20, 15, 21, hot); for x in [12, 15, 18, 21] { b.box(x, 7, 22, x, 16, 22, pale) }
                b.box(6, 24, 4, 27, 27, 18, pale); b.box(5, 24, 5, 28, 25, 17, brass)
            }
            let stacks = part(.body, 29, 19, 9, z, pivot: F3(14.5, 0, 6), joint: F3(0, 30 * z, -6 * z)) { b in for (x, h) in [(5, 14), (23, 17)] as [(Float, Int)] { for y in 0...h { b.ball(x, Float(y) + 0.5, 4.5, y > h - 3 ? 4.2 : 3.2, 0.7, y > h - 3 ? 4.2 : 3.2, y > h - 3 ? brass : iron) }; b.ball(x, Float(h), 4.5, 2.6, 2, 2.6, hot); b.ball(x, Float(h) + 0.6, 4.5, 1.6, 1.4, 1.6, core) } }
            let head = part(.head, 17, 17, 17, z, pivot: F3(8.5, 0, 8.5), joint: F3(0, 33 * z, 5 * z)) { b in
                b.box(2, 0, 2, 14, 10, 14, pale); b.box(1, 9, 1, 15, 11, 15, brass); b.ball(8.5, 11, 8.5, 6, 3.6, 6, iron); b.box(8, 11, 1, 8, 16, 14, brass); b.box(3, 4, 14, 13, 8, 15, black); b.box(3, 5, 15, 6, 6, 15, core); b.box(10, 5, 15, 13, 6, 15, core); b[3, 7, 15] = core; b[13, 7, 15] = core; b.box(3, 0, 14, 13, 3, 16, iron); for x in [4, 6, 8, 10, 12] { b.box(x, 0, 16, x, 2, 16, hot) }; for x in [0, 16] { b.box(x, 4, 6, x, 8, 10, brass) }
            }
            let cracks = only(part(.body, 33, 27, 25, z, pivot: F3(16.5, 0, 12), joint: F3(0, 8 * z, 0)) { b in for (a0, y0, a1, y1) in [(0.5, 20, 0.2, 11), (2.6, 20, 3.0, 10), (0.2, 11, 0.6, 5), (3.0, 10, 2.5, 5), (-0.6, 18, -0.2, 8), (3.7, 18, 3.4, 8), (4.7, 20, 4.5, 6)] as [(Float, Float, Float, Float)] { let n = 14; for k in 0...n { let t = Float(k) / Float(n), a = mix(a0, a1, t) + 0.06 * sin(t * 12), y = mix(y0, y1, t), r = sqrt(max(0.05, 1 - pow((y - 13) / 15, 2))); b.ball(16.5 + 15.6 * r * cos(a), y, 12 + 11.2 * r * sin(a), 0.9, 0.9, 0.9, k % 4 == 0 ? core : hot) } } }, 1)
            let crown = only(part(.head, 25, 17, 21, z, pivot: F3(12.5, 0, 10.5), joint: F3(0, 43 * z, 4 * z)) { b in for (x, q, h) in [(12.5, 10, 16), (7, 10, 12), (18, 10, 12), (9.5, 6, 13), (15.5, 6, 13), (12.5, 15, 9)] as [(Float, Float, Float)] { b.tube(F3(x, 0, q), F3(x + (x - 12.5) * 0.3, h, q - 3), 2.6, 0.7, hot); b.tube(F3(x, 0.5, q + 0.8), F3(x + (x - 12.5) * 0.2, h - 4, q - 1.4), 1.8, 0.7, core) } }, 2)
            let arms = pair(.armL, .armR, 19, 33, 19, z, pivot: F3(9.5, 28, 9.5), joint: F3(18.5, 31, 0)) { b in b.ball(9.5, 27, 9.5, 9, 6, 9, pale); b.paint(brass) { _, y, _ in y == 23 || y == 24 }; b.box(0, 0, 0, 18, 22, 18, nil); for (x, q) in [(3, 9), (15, 9), (9, 16), (9, 3)] { b.ball(Float(x) + 0.5, 28, Float(q) + 0.5, 1.4, 1.4, 1.4, .bronze(0xFFD080)) }; b.tube(F3(9.5, 24, 9.5), F3(9.5, 10, 9.5), 3.6, 3.4, iron); b.box(5, 15, 5, 13, 16, 13, hot); b.box(3, 1, 3, 15, 10, 15, pale); b.box(2, 8, 2, 16, 10, 16, brass); b.box(4, 0, 4, 14, 1, 14, iron); for x in [4, 8, 12] { b.box(x, 1, 16, x + 2, 5, 16, iron) } }
            let legs = pair(.legL, .legR, 13, 11, 14, z, pivot: F3(6.5, 11, 6), joint: F3(8, 11, 0)) { b in b.box(3, 5, 3, 9, 10, 9, iron); b.box(1, 0, 0, 11, 5, 12, pale); b.box(0, 0, 0, 12, 1, 13, brass); b.box(4, 6, 10, 8, 6, 10, hot) }
            models["mesterul"] = Model(parts: [body, stacks, head, cracks, crown] + arms + legs, gait: .biped, height: 4.5, hand: F3(0, -24 * z, 0))
        }
        // Stingătorul: rege fără chip, cu un felinar stins în piept și o coroană care se sparge
        do {
            let z: Float = 0.078, veil = Vox.cloth(0x3A2C78), inner = Vox.cloth(0x5A3FA8), rune = Vox(0xD08AFF, 1), cr = Vox(0xC080FF, 0.55, .crystal), gold = Vox.bronze(0xB89AE0)
            let body = part(.float, 25, 35, 19, z, pivot: F3(12.5, 0, 9), joint: F3(0, 4 * z, 0)) { b in
                for y in 0..<35 { let t = Float(y) / 34, r = 11 - 6 * t + (y > 26 ? Float(y - 26) * 0.75 : 0) + 0.7 * sin(Float(y) * 0.7); b.ball(12.5, Float(y) + 0.5, 9, r, 0.75, min(8.6, r * 0.76), y % 9 == 4 ? gold : veil.dim(0.75 + 0.012 * Float(y))) }
                for x in 0..<25 where hash(x, 4) > 0.5 { b.box(x, 0, 0, x, Int(hash(x, 6) * 5), 18, nil) }; b.box(9, 0, 14, 15, 30, 18, nil); for y in 0..<30 { for x in 9...15 { for q in stride(from: 17, to: 8, by: -1) where b[x, y, q] == nil { if b[x, y, q - 1] != nil { b[x, y, q - 1] = x == 9 || x == 15 ? gold : inner; break } } } }
                b.ball(12.5, 23, 14.4, 4.4, 5, 3.4, gold); b.ball(12.5, 23, 16.4, 3, 3.8, 2.4, black); b.ball(12.5, 22.6, 16.8, 1.7, 2.4, 1.8, rune); for y in [6, 10, 14] { b.box(12, y, 14, 12, y + 1, 17, nil) }
            }
            let shoulders = part(.float, 37, 11, 19, z, pivot: F3(18.5, 0, 9), joint: F3(0, 33 * z, 0)) { b in for m: Float in [-1, 1] { b.ball(18.5 + m * 10, 3, 9, 7, 4, 7, veil.dim(1.2)); b.paint(gold) { _, y, _ in y == 1 }; for k: Float in [0, 1, 2] { b.tube(F3(18.5 + m * (9 + k * 3), 4, 7 + k), F3(18.5 + m * (11 + k * 3.4), 10 - k, 5 + k), 1.4, 0.7, cr) } } }
            let head = part(.head, 21, 25, 19, z, pivot: F3(10.5, 0, 9), joint: F3(0, 40 * z, 1 * z)) { b in
                b.ball(10.5, 7, 9, 6.4, 7.4, 6.6, veil.dim(1.1)); b.ball(10.5, 6.5, 14.4, 4.8, 5.6, 3, nil); b.box(6, 1, 11, 14, 12, 12, black); b.box(6, 6, 12, 8, 7, 12, rune); b.box(12, 6, 12, 14, 7, 12, rune); b[6, 8, 12] = rune; b[14, 8, 12] = rune; b.box(10, 2, 12, 10, 4, 12, rune.dim(0.6)); b.box(3, 12, 3, 17, 13, 15, gold); for (x, q) in [(3, 3), (17, 3), (3, 15), (17, 15)] { b.box(x, 12, q, x, 13, q, nil) }
                for (x, h) in [(4, 19), (7, 22), (10, 24), (14, 22), (17, 19)] as [(Float, Float)] { b.tube(F3(x, 13, 9), F3(x + (x - 10.5) * 0.35, h, 8), 1.5, 0.6, cr); b.ball(x + (x - 10.5) * 0.35, h, 8, 0.8, 0.8, 0.8, Vox(0xFFE0FF, 1)) }
            }
            let shards = only(part(.orbit, 47, 13, 47, z, pivot: F3(23.5, 6.5, 23.5), joint: F3(0, 26 * z, 0)) { b in for k in 0..<5 { let a = Float(k) * 1.2566; b.tube(F3(23.5 + 20 * cos(a), 1, 23.5 + 20 * sin(a)), F3(23.5 + 21 * cos(a), 11, 23.5 + 21 * sin(a)), 2.2, 0.7, cr) } }, 1)
            let halo = only(part(.spin, 41, 41, 3, z, pivot: F3(20.5, 20.5, 1.5), joint: F3(0, 44 * z, -8 * z)) { b in for y in 0..<41 { for x in 0..<41 { let dx = Float(x) - 20, dy = Float(y) - 20, r = (dx * dx + dy * dy).squareRoot(), a = atan2(dy, dx); if r > 15 && r < 17 || r > 17 && r < 20.4 && Shade.fract(a / 6.2832 * 10) < 0.3 { b[x, y, 1] = rune } } } }, 2)
            let arms = pair(.armL, .armR, 11, 28, 13, z, pivot: F3(5.5, 26, 5.5), joint: F3(11.5, 36, 0)) { b in b.tube(F3(5.5, 26, 5.5), F3(5.5, 10, 5.5), 3, 4.2, veil); b.box(1, 9, 1, 9, 10, 9, gold); b.box(4, 6, 4, 6, 9, 6, black); for (x, q) in [(2, 7), (5, 9), (8, 7), (5, 3)] { b.tube(F3(Float(x) + 0.5, 7, Float(q)), F3(Float(x) + 0.5, 0.5, Float(q) + 2), 0.9, 0.6, Vox(0xE8B8FF, 0.9)) } }
            models["stingatorul"] = Model(parts: [body, shoulders, head, shards, halo] + arms, gait: .floaty, height: 4.9, hand: F3(0, -20 * z, 0))
        }
        single("w_boss_pick", 35, 38, 5, 0.085, pivot: F3(17.5, 9, 2.5)) { b in b.box(16, 0, 1, 18, 37, 3, .bark(0x7A5240)); b.box(16, 7, 1, 18, 12, 3, .leather(0x4A2E30)); for k in 0..<17 { let y = 35 - k * k / 24, t = k > 12 ? 1 : 3; let c = k > 13 ? Vox.metal(0xF4FAFF) : .metal(0xA8B2C0); b.box(17 - k, y - t, 1, 17 - k, y, 3, c); b.box(17 + k, y - t, 1, 17 + k, y, 3, c) }; b.box(13, 30, 0, 21, 37, 4, .bronze()); b.box(16, 32, 4, 18, 35, 4, Vox(0xFF6A7A, 1)) }
        single("w_boss_hammer", 21, 40, 17, 0.088, pivot: F3(10.5, 10, 8.5)) { b in let iron = Vox.metal(0x8E8AA0), brass = Vox.bronze(0xE09A48), hot = Vox(0xFF6A1E, 1); b.box(9, 0, 7, 11, 27, 9, .bark(0x6A4434)); b.box(8, 0, 6, 12, 2, 10, brass); b.box(1, 26, 1, 19, 38, 15, iron); b.box(0, 27, 2, 0, 37, 14, .metal(0xC0BED0)); b.box(20, 27, 2, 20, 37, 14, .metal(0xC0BED0)); b.box(4, 25, 0, 6, 39, 16, brass); b.box(14, 25, 0, 16, 39, 16, brass); for q in [0, 16] { b.box(8, 29, q, 12, 35, q, hot); b.box(9, 30, q, 11, 34, q, Vox(0xFFD868, 1)) }; b.box(8, 39, 5, 12, 39, 11, hot) }
        // Însemnele elitelor: coroane mici, diferite ca formă
        func crest(_ id: String, _ f: (inout VoxelBuilder) -> Void) { single("e_" + id, 19, 15, 19, 0.045, pivot: F3(9.5, 0, 9.5), f) }
        crest("iute") { b in for m: Float in [-1, 1] { for k in 0..<3 { b.tube(F3(9.5 + m * 3, 2 + Float(k) * 2, 9.5), F3(9.5 + m * (9 - Float(k)), 6 + Float(k) * 3.6, 7), 0.9, 0.6, Vox(0xFFF07A, 1)) } } }
        crest("blindat") { b in for k in 0..<4 { let a = Float(k) * 1.5708 + 0.785, x = 9.5 + 7.4 * cos(a), q = 9.5 + 7.4 * sin(a); b.ball(x, 5.5, q, 2, 4, 2, .metal(0xB8CCE8)); b.ball(x, 5.5, q, 2.2, 1, 2.2, Vox(0x8AB8FF, 1)) } }
        crest("arzator") { b in for k in 0..<5 { let a = Float(k) * 1.2566; b.tube(F3(9.5 + 5 * cos(a), 0, 9.5 + 5 * sin(a)), F3(9.5 + 6.4 * cos(a), 9, 9.5 + 6.4 * sin(a)), 1.8, 0.6, Vox(k % 2 == 0 ? 0xFF6A1E : 0xFFB83A, 1)) } }
        crest("insetat") { b in for m: Float in [-1, 1] { b.tube(F3(9.5 + m * 3, 0, 9.5), F3(9.5 + m * 8, 6, 9), 1.7, 1.2, Vox(0xC81E40, 0.4)); b.tube(F3(9.5 + m * 8, 6, 9), F3(9.5 + m * 6, 13, 10), 1.2, 0.6, Vox(0xFF5A70, 1)) } }
        crest("fulgerator") { b in for k in 0..<3 { let a = Float(k) * 2.0944 + 1.57, c = cos(a), q = sin(a); b.tube(F3(9.5 + 6 * c, 0, 9.5 + 6 * q), F3(9.5 + 8 * c, 5, 9.5 + 8 * q), 1, 1, Vox(0x8AA8FF, 1)); b.tube(F3(9.5 + 8 * c, 5, 9.5 + 8 * q), F3(9.5 + 5 * c, 7, 9.5 + 5 * q), 1, 0.9, Vox(0xD8E4FF, 1)); b.tube(F3(9.5 + 5 * c, 7, 9.5 + 5 * q), F3(9.5 + 7.6 * c, 13, 9.5 + 7.6 * q), 0.9, 0.6, Vox(0x8AA8FF, 1)) } }
        crest("exploziv") { b in for k in 0..<8 { let a = Float(k) * 0.7854; b.tube(F3(9.5 + 4 * cos(a), 5, 9.5 + 4 * sin(a)), F3(9.5 + 8.4 * cos(a), k % 2 == 0 ? 8 : 3, 9.5 + 8.4 * sin(a)), 1.1, 0.6, Vox(0xE070FF, 1)) }; b.ball(9.5, 5, 9.5, 2.6, 2.6, 2.6, Vox(0xFFD0FF, 1)) }
    }
}
