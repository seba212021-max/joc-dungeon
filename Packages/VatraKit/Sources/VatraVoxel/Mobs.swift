import Foundation

extension ModelLibrary {
    /// Pereche de părți simetrice.
    mutating func pair(_ a: Role, _ b: Role, _ w: Int, _ h: Int, _ d: Int, _ s: Float, pivot: F3, joint: F3, _ f: (inout VoxelBuilder) -> Void) -> [Part] {
        [part(a, w, h, d, s, pivot: pivot, joint: joint * s, f), part(b, w, h, d, s, pivot: F3(Float(w) - pivot.x, pivot.y, pivot.z), joint: F3(-joint.x, joint.y, joint.z) * s) { q in f(&q); var m = q; for y in 0..<h { for z in 0..<d { for x in 0..<w { m[w - 1 - x, y, z] = q[x, y, z] } } }; q = m }]
    }
    mutating func mobs() {
        let s: Float = 0.05, black = Vox(0x140E10), tooth = Vox(0xF6ECD4)
        // Muced: ciupercă ștrengară, cu pălărie moale căzută pe un ochi
        do {
            let cap = part(.head, 23, 15, 23, s, pivot: F3(11.5, 0, 11.5), joint: F3(0, 11 * s, 0)) { b in
                b.ball(11.5, 0, 11.5, 11.4, 9, 11.4, Vox(0x7E9A44, 0, .leather)); b.ball(9, 9, 10, 5, 4.6, 5, Vox(0x6E8A3A, 0, .leather)); b.ball(6.5, 12, 9, 2.4, 2.2, 2.4, Vox(0x5E7A32, 0, .leather))
                b.box(0, 0, 0, 22, 0, 22, nil, keep: { x, _, z in let a = Float(x) - 11, c = Float(z) - 11; return a * a + c * c > 80 }); b.plate(11.5, 11.5, 1, 9.4, Vox(0xE8D8A8)); for k in 0..<16 { let a = Float(k) * 0.3927; b.tube(F3(11.5 + 5 * cos(a), 1, 11.5 + 5 * sin(a)), F3(11.5 + 9 * cos(a), 1, 11.5 + 9 * sin(a)), 0.55, 0.55, Vox(0xC0A878)) }
                for (x, y, z, r) in [(16, 5.5, 17, 2.4), (6, 5, 18, 1.8), (18, 6, 8, 2.2), (9, 12, 13, 1.4), (13, 8, 6, 2)] as [(Float, Float, Float, Float)] { b.paint(Vox(0xE8F08A, 0.25)) { a, c, e in let u = F3(Float(a) + 0.5 - x, Float(c) + 0.5 - y, Float(e) + 0.5 - z); return dot(u, u) < r * r && c > 1 } }
            }
            let body = part(.body, 13, 13, 12, s, pivot: F3(6.5, 0, 6), joint: F3(0, 3 * s, 0)) { b in
                b.ball(6.5, 5, 6, 6.2, 6.6, 5.6, Vox(0xE4D4A4, 0, .skin)); b.box(0, 11, 0, 12, 12, 11, nil); b.eyes(6, 5, 11, gap: 1, w: 3, h: 3, Vox(0xFFF6C8, 0.6), slant: 1, pupil: black); b.box(4, 2, 11, 8, 3, 11, black); b[4, 4, 11] = nil; b[5, 3, 11] = tooth; b[7, 3, 11] = tooth; b.shadeRows(0, 1, 0.8)
            }
            let legs = pair(.legL, .legR, 5, 5, 6, s, pivot: F3(2.5, 5, 2.5), joint: F3(3, 5, 0)) { b in b.box(0, 0, 0, 4, 4, 4, Vox(0xC4B080, 0, .skin)); b.box(0, 0, 0, 4, 1, 5, Vox(0x9A8658, 0, .skin)) }
            let arms = pair(.armL, .armR, 4, 8, 4, s, pivot: F3(2, 7, 2), joint: F3(7, 10, 0)) { b in b.box(1, 2, 1, 2, 7, 2, Vox(0xD4C490, 0, .skin)); b.box(0, 0, 0, 3, 2, 3, Vox(0xB8A870, 0, .skin)) }
            models["muced"] = Model(parts: [body, cap] + arms + legs, gait: .biped, height: 1.15)
        }
        // Sporar: balon umflat, cu gura plină de spori și fitil de rădăcină
        do {
            let body = part(.body, 21, 23, 21, s, pivot: F3(10.5, 0, 10.5), joint: F3(0, 3 * s, 0)) { b in
                b.ball(10.5, 9.5, 10.5, 9.8, 9.4, 9.8, Vox(0x8E4AA4, 0, .leather)); b.ball(10.5, 4, 10.5, 9, 5, 9, Vox(0x6E3A86, 0, .leather))
                for (a, e, r) in [(0.6, 0.6, 2.6), (2.0, 0.3, 2.2), (3.2, 0.7, 2.8), (4.4, 0.2, 2.4), (5.4, 0.75, 2.2), (2.8, -0.1, 2), (5.9, 0.0, 1.8)] as [(Float, Float, Float)] { let q = 9.4 * cos(e), p = F3(10.5 + q * cos(a), 9.5 + 9 * sin(e), 10.5 + q * sin(a)); b.ball(p.x, p.y, p.z, r, r, r, Vox(0xFF7AD0, 0.85)); b.ball(p.x + cos(a) * 1.2, p.y + 0.4, p.z + sin(a) * 1.2, r * 0.45, r * 0.45, r * 0.45, Vox(0xFFD8F4, 1)) }
                b.eyes(10, 11, 19, gap: 2, w: 3, h: 4, Vox(0xF4FFB0, 1), slant: 1, pupil: black); b.box(6, 5, 18, 14, 8, 20, nil); b.box(6, 5, 17, 14, 8, 18, black); for x in [7, 9, 11, 13] { b.box(x, 8, 19, x, 8, 19, tooth); b[x, 5, 19] = tooth }; b.box(8, 6, 18, 12, 6, 18, Vox(0xFF7AD0, 1))
                b.box(9, 18, 9, 11, 19, 11, .bark(0x5B7A3A)); b.tube(F3(10.5, 19, 10.5), F3(13, 22, 9), 0.8, 0.6, .bark(0x5B7A3A)); b[13, 22, 9] = Vox(0xFFE07A, 1); b[12, 22, 9] = Vox(0xFFE07A, 1)
            }
            let legs = pair(.legL, .legR, 5, 5, 7, s, pivot: F3(2.5, 5, 2.5), joint: F3(4.5, 5, 0)) { b in b.box(1, 2, 1, 3, 4, 3, .bark(0x5B7A3A)); b.box(0, 0, 0, 4, 1, 6, .bark(0x46602C)) }
            models["sporar"] = Model(parts: [body] + legs, gait: .biped, height: 1.2)
        }
        // Pândar: arcaș din nuiele, cu mască lungă de scoarță și coarne de crengi
        do {
            let bark = Vox.bark(0x7A5C3C), leaf = Vox(0x7FA24E, 0, .leather), glow = Vox(0xA8FF6A, 1)
            figure("pandar", Look(cloth: bark, trim: leaf, skin: .bark(0x9A774B), leg: .bark(0x54402A)), size: 0.049, wide: 8, bulk: 3, head: { b in
                b.box(6, 0, 6, 12, 10, 12, bark.dim(0.75)); b.box(5, 0, 12, 13, 12, 13, .bark(0xB8905C)); b.box(6, 0, 14, 12, 11, 14, .bark(0xB8905C)); b.box(8, 0, 15, 10, 8, 15, .bark(0xA07C4C)); b.box(5, 0, 12, 5, 2, 14, nil); b.box(13, 0, 12, 13, 2, 14, nil)
                b.box(6, 6, 14, 7, 8, 14, black); b.box(11, 6, 14, 12, 8, 14, black); b.box(6, 6, 14, 7, 7, 14, glow); b.box(11, 6, 14, 12, 7, 14, glow); b[7, 7, 14] = black; b[11, 7, 14] = black
                for m: Float in [-1, 1] { let x = 9.5 + m * 4; b.tube(F3(x, 10, 10), F3(x + m * 3, 17, 9), 1, 0.7, .bark(0x5E4630)); b.tube(F3(x + m * 2, 14, 9), F3(x + m * 5, 15, 11), 0.7, 0.6, .bark(0x5E4630)); b.tube(F3(x + m * 3, 17, 9), F3(x + m * 1.5, 21, 8), 0.7, 0.6, .bark(0x5E4630)) }
                b.speckle(leaf, 0.06); b.box(5, 9, 4, 13, 12, 8, leaf); b.box(5, 11, 4, 5, 12, 8, nil)
            }, torso: { b in b.speckle(leaf, 0.12); b.box(0, 11, 0, 7, 12, 8, leaf); for x in [0, 3, 6] { b.box(x, 0, 8, x, 1, 8, leaf) }; b.box(2, 6, 8, 5, 9, 8, .bark(0x4A3624)); b.box(3, 7, 8, 4, 8, 8, glow) }, arm: { b, _ in b.box(1, 9, 1, 5, 11, 5, leaf) }, extra: { q in [q.cape(0.049, 11, 13, leaf.dim(0.8), leaf, ragged: true)] })
        }
        // Ciotar: ciot uriaș, gură căscată în trunchi, pumni de rădăcini
        do {
            let z: Float = 0.062, wood = Vox.bark(0x7A5232), deep = Vox.bark(0x4E3420), moss = Vox(0x6E9A44, 0, .fur)
            let body = part(.body, 21, 24, 19, z, pivot: F3(10.5, 0, 9.5), joint: F3(0, 5 * z, 0)) { b in
                for y in 0..<18 { let t = Float(y) / 17, r = 9 - 2.4 * sin(t * 3.1) + (y < 3 ? Float(3 - y) * 0.5 : 0); b.ball(10.5, Float(y) + 0.5, 9.5, r, 0.8, r - 0.8, hash(y, 3) > 0.7 ? wood.dim(0.86) : wood) }
                b.plate(10.5, 9.5, 18, 8.4, wood); b.plate(10.5, 9.5, 18, 6.8, .bark(0xD8AE70)); for r: Float in [5, 2.4] { b.plate(10.5, 9.5, 18, r, .bark(0xB88A50)); b.plate(10.5, 9.5, 18, r - 1, .bark(0xD8AE70)) }
                for (x, y, q) in [(3, 19, 6), (16, 20, 4), (5, 18, 14), (17, 18, 12)] as [(Float, Float, Float)] { b.tube(F3(x, 16, q), F3(x, y + 2, q), 1.6, 0.8, wood) }
                b.paint(moss) { x, y, q in y > 13 && hash(x / 2, y / 2, q / 2) > 0.55 || y > 16 && q < 6 }
                b.box(3, 11, 15, 8, 14, 18, nil); b.box(12, 11, 15, 17, 14, 18, nil); b.box(3, 11, 14, 8, 14, 15, black); b.box(12, 11, 14, 17, 14, 15, black); b.box(4, 11, 15, 7, 13, 15, Vox(0xFFB83A, 1)); b.box(13, 11, 15, 16, 13, 15, Vox(0xFFB83A, 1)); b.box(4, 13, 15, 4, 13, 15, Vox(0xFFB83A, 1)); b[7, 13, 15] = black; b[13, 13, 15] = black
                b.box(2, 15, 14, 9, 16, 17, deep); b.box(11, 15, 14, 18, 16, 17, deep); b.box(8, 14, 15, 9, 15, 17, deep); b.box(11, 14, 15, 12, 15, 17, deep)
                b.box(5, 3, 15, 15, 8, 18, nil); b.box(5, 3, 14, 15, 8, 15, black); for (x, h) in [(5, 2), (8, 3), (11, 2), (14, 3)] { b.box(x, 9 - h, 16, x + 1, 8, 17, .bark(0xC09A62)); b.box(x + 1, 3, 16, x + 1, 3 + h - 1, 16, .bark(0xC09A62)) }; b.box(7, 4, 15, 13, 4, 15, Vox(0xFF8A2A, 0.9))
            }
            let arms = pair(.armL, .armR, 13, 19, 13, z, pivot: F3(6.5, 17, 6.5), joint: F3(12, 18, 0)) { b in b.tube(F3(6.5, 17, 6.5), F3(6.5, 8, 6.5), 2.6, 2.4, wood); b.ball(6.5, 5, 6.5, 6, 5.2, 6, deep); for (x, q) in [(2, 9), (6, 11), (10, 9)] { b.tube(F3(Float(x), 5, Float(q)), F3(Float(x) + 0.5, 0, Float(q)), 1.3, 0.9, wood) }; b.paint(moss) { x, y, q in (y > 13 || y == 9) && hash(x, y, q) > 0.4 } }
            let legs = pair(.legL, .legR, 9, 6, 11, z, pivot: F3(4.5, 6, 4.5), joint: F3(5.5, 6, 0)) { b in b.box(1, 1, 1, 7, 5, 7, deep); b.box(0, 0, 0, 8, 1, 8, deep); for x in [0, 3, 6] { b.box(x, 0, 8, x + 1, 1, 10, wood) } }
            models["ciotar"] = Model(parts: [body] + arms + legs, gait: .biped, height: 1.75)
        }
        // Licurig: insectă plinuță, cu ochi mari și lampă în coadă
        do {
            let shell = Vox(0x4A3A66, 0, .leather), lamp = Vox(0xFFCB3A, 1)
            let body = part(.body, 13, 14, 22, s, pivot: F3(6.5, 6.5, 11), joint: F3(0, 0.9, 0)) { b in
                b.ball(6.5, 6.5, 17, 5, 4.8, 4.6, shell); b.ball(6.5, 7.5, 11, 4.4, 4, 4, shell.dim(1.2)); b.ball(6.5, 5.5, 5, 5, 4.8, 5.2, lamp); for k in [2, 5, 8] { b.paint(Vox(0xC87A1E, 0.6)) { _, _, z in z == k } }
                b.ball(3, 8, 19.5, 2.4, 2.8, 2.2, Vox(0xFFF4E0, 0.7)); b.ball(10, 8, 19.5, 2.4, 2.8, 2.2, Vox(0xFFF4E0, 0.7)); b.box(3, 7, 21, 4, 9, 21, black); b.box(8, 7, 21, 9, 9, 21, black); b.box(5, 4, 20, 7, 4, 21, black)
                b.tube(F3(4.5, 11, 18), F3(2, 13.4, 20), 0.6, 0.5, shell); b.tube(F3(8.5, 11, 18), F3(11, 13.4, 20), 0.6, 0.5, shell); b[1, 13, 20] = lamp; b[11, 13, 20] = lamp; for z in [9, 12, 14] { b.box(3, 2, z, 3, 3, z, black); b.box(9, 2, z, 9, 3, z, black) }
            }
            let wings = pair(.wingL, .wingR, 14, 1, 10, s, pivot: F3(0, 0.5, 5), joint: F3(2, 22, 0)) { b in for x in 0..<14 { let h = Int(4.4 * sin(Float(x + 1) / 14.5 * 3.1)); b.box(x, 0, 5 - h, x, 0, 4 + h, Vox(x % 4 == 0 ? 0x9AC8F0 : 0xDCF2FF, 0.3, .crystal)) } }
            models["licurig"] = Model(parts: [body] + wings, gait: .flyer, height: 1.35)
        }
        // Mâzgă: gelatină cu schelet înghițit și coroană de stropi
        do {
            let body = part(.body, 21, 17, 21, s, pivot: F3(10.5, 0, 10.5), joint: .zero) { b in
                let jelly = Vox(0x2FA0C8, 0.10, .crystal)
                b.ball(10.5, 3, 10.5, 10.4, 11.5, 10.4, jelly); b.box(0, 0, 0, 20, 0, 20, nil, keep: { x, _, z in hash(x / 2, z / 2) > 0.3 }); b.paint(Vox(0x8CEBF8, 0.35, .crystal)) { x, y, z in y > 11 || (x + z) < 12 && y > 7 }
                for (x, y, z) in [(4, 13, 8), (15, 14, 12), (11, 15, 5)] as [(Float, Float, Float)] { b.ball(x, y, z, 1.7, 2.2, 1.7, Vox(0x8CEBF8, 0.35, .crystal)) }
                b.eyes(10, 6, 20, gap: 2, w: 3, h: 4, Vox(0xF4FFFF, 0.8), slant: 1, pupil: black); b.eyes(10, 6, 19, gap: 2, w: 3, h: 4, Vox(0xF4FFFF, 0.8), slant: 1, pupil: black); b.box(7, 3, 19, 13, 4, 20, black); b[8, 4, 20] = tooth; b[12, 4, 20] = tooth
                b.paint(tooth) { x, y, z in x >= 19 && y >= 4 && y <= 5 && (z / 2) % 2 == 0 }
            }
            models["mazga"] = Model(parts: [body], gait: .blob, height: 0.95)
        }
        // Clonțar: crab cu un clește cât el
        do {
            let shell = Vox(0xDC6236, 0, .leather), pale = Vox(0xF8C89A, 0, .skin)
            let body = part(.body, 21, 15, 16, s, pivot: F3(10.5, 0, 8), joint: F3(0, 4 * s, 0)) { b in
                b.ball(10.5, 3, 8, 10.2, 7, 7.8, shell); b.box(0, 0, 0, 20, 1, 15, nil); b.ball(10.5, 2.4, 9, 8.6, 1.6, 6.6, pale); for (x, z) in [(5, 5), (10, 3), (15, 5), (7, 9), (13, 9)] { b.ball(Float(x) + 0.5, 9, Float(z), 1.5, 1.8, 1.5, Vox(0xF5A45C, 0, .leather)) }; b.paint(shell.dim(0.75)) { x, y, z in y < 5 && z < 12 }
                for x in [6, 14] { b.box(x, 8, 13, x, 11, 13, shell); b.ball(Float(x) + 0.5, 12.5, 13.5, 1.9, 1.9, 1.9, Vox(0xFFF6D0, 0.7)); b.box(x, 12, 15, x, 13, 15, black) }; b.box(7, 3, 14, 13, 5, 15, black); for x in [7, 9, 11, 13] { b[x, 5, 15] = tooth }
            }
            let big = part(.armR, 13, 15, 19, s, pivot: F3(6.5, 5, 1), joint: F3(-11 * s, 8 * s, 4 * s)) { b in b.tube(F3(6.5, 5, 1), F3(6.5, 5, 6), 1.6, 2, shell.dim(0.8)); b.ball(6.5, 5, 10, 5.6, 4.6, 5, shell); b.tube(F3(6.5, 3, 12), F3(6.5, 3, 18), 3, 1, shell); b.tube(F3(6.5, 9, 10), F3(6.5, 9.5, 18), 3, 1, shell.dim(1.12)); for z in [12, 14, 16] { b.box(6, 5, z, 7, 5, z, tooth); b.box(6, 7, z, 7, 7, z, tooth) } }
            let small = part(.armL, 9, 9, 13, s, pivot: F3(4.5, 4, 1), joint: F3(10.5 * s, 7 * s, 4 * s)) { b in b.tube(F3(4.5, 4, 1), F3(4.5, 4, 5), 1.1, 1.3, shell.dim(0.8)); b.ball(4.5, 4, 7, 2.6, 2.4, 2.8, shell); b.tube(F3(4.5, 2.5, 8), F3(4.5, 2.5, 12), 1.3, 0.7, shell); b.tube(F3(4.5, 5.8, 8), F3(4.5, 5.8, 12), 1.3, 0.7, shell) }
            let legs = pair(.legL, .legR, 8, 6, 14, s, pivot: F3(1, 5, 7), joint: F3(8, 6, 0)) { b in for z in [1, 6, 11] { b.tube(F3(1, 4, Float(z)), F3(5, 5, Float(z)), 0.9, 0.9, shell.dim(0.75)); b.tube(F3(5, 5, Float(z)), F3(6.5, 0, Float(z)), 0.9, 0.6, shell.dim(0.6)) } }
            models["clontar"] = Model(parts: [body, small, big] + legs, gait: .crawler, height: 0.95)
        }
        // Scufar: scafandru de aramă cu hublou care arde
        do {
            let copper = Vox.bronze(0xC98A3C), rust = Vox.metal(0x5A9A86), glass = Vox(0x8AF4FF, 1)
            figure("scufar", Look(cloth: .leather(0x4A7480), trim: copper, skin: .leather(0x2E4C56), leg: .leather(0x3A5E68)), size: 0.054, wide: 13, bulk: 6, head: { b in
                b.ball(9.5, 7.5, 9, 8.2, 8.2, 8.2, copper); b.box(0, 0, 0, 18, 0, 18, nil); b.speckle(rust, 0.12); b.ball(9.5, 7.5, 16, 5.6, 5.6, 2.4, .bronze(0xF0B860)); b.ball(9.5, 7.5, 18, 4.2, 4.2, 2, black); b.eyes(9, 6, 18, gap: 1, w: 3, h: 3, glass, slant: 1); b.box(9, 3, 18, 9, 12, 18, .bronze(0xF0B860)); b.box(4, 7, 18, 14, 7, 18, .bronze(0xF0B860)); b.ball(1.8, 7.5, 9, 1.8, 3, 3, rust); b.ball(17.2, 7.5, 9, 1.8, 3, 3, rust); b.box(8, 15, 7, 10, 18, 9, copper); b.box(7, 18, 6, 11, 19, 10, rust); b.box(3, 0, 3, 15, 1, 15, .bronze(0xF0B860))
            }, torso: { b in b.box(3, 6, 8, 9, 10, 8, copper); b.box(4, 7, 8, 5, 9, 8, glass); b.box(7, 7, 8, 8, 9, 8, rust); b.speckle(rust, 0.05) }, arm: { b, _ in b.ball(5, 10, 5, 4.4, 2.6, 4.4, copper); b.box(1, 0, 1, 8, 3, 8, copper.dim(0.8)) }, extra: { q in [q.part(.body, 13, 14, 6, 0.054, pivot: F3(6.5, 0, 6), joint: F3(0, 7 * 0.054, -4.5 * 0.054)) { b in for x: Float in [3, 10] { b.tube(F3(x, 2, 3), F3(x, 11, 3), 2.8, 2.8, rust); b.box(Int(x) - 1, 12, 2, Int(x), 13, 3, copper) }; b.box(0, 6, 0, 12, 7, 5, copper) }] })
            single("scut", 19, 22, 4, 0.045, pivot: F3(9.5, 10, 0)) { b in b.ball(9.5, 11, 1, 9.4, 10.8, 2.6, .bronze(0xA87234)); b.paint(rust) { x, y, _ in let a = (Float(x) - 9) / 9.4, c = (Float(y) - 10.5) / 10.8; return a * a + c * c > 0.72 }; b.ball(9.5, 11, 3, 4.6, 4.6, 1.4, black); b.ball(9.5, 11, 3.4, 3.4, 3.4, 0.8, glass); b.box(9, 1, 2, 9, 21, 3, .bronze(0xF0B860)); b.box(1, 11, 2, 17, 11, 3, .bronze(0xF0B860)) }
        }
        // Meduz: clopot cu un creier de lumină și dantelă de tentacule
        do {
            let bell = part(.float, 21, 15, 21, s, pivot: F3(10.5, 0, 10.5), joint: F3(0, 0.78, 0)) { b in
                let skin = Vox(0x7A58E8, 0.18, .crystal); b.ball(10.5, 2, 10.5, 10.3, 12.4, 10.3, skin); b.ball(10.5, 0, 10.5, 8.6, 9, 8.6, nil); b.ball(10.5, 6, 10.5, 4.6, 4, 4.6, Vox(0xF0D8FF, 1)); b.paint(Vox(0xC8B0FF, 0.6)) { x, y, z in let a = atan2(Float(z) - 10, Float(x) - 10); return y > 3 && Int((a + 3.2) * 1.91) % 2 == 0 && hash(x, y, z) > 0.45 || y > 12 }; for k in 0..<12 where k % 2 == 0 { let a = Float(k) * 0.5236; b.ball(10.5 + 9 * cos(a), 1.4, 10.5 + 9 * sin(a), 1.9, 1.6, 1.9, Vox(0xE8A0FF, 0.7)) }
                b.eyes(10, 4, 20, gap: 2, w: 3, h: 3, Vox(0xFFFFFF, 1), slant: 1, pupil: black); b.eyes(10, 4, 19, gap: 2, w: 3, h: 3, Vox(0xFFFFFF, 1), slant: 1, pupil: black)
            }
            let tent = [Role.tentacle, .tentacle].enumerated().map { i, r in part(r, 15, 15, 15, s, pivot: F3(7.5, 15, 7.5), joint: F3(0, 0.84, 0)) { b in for k in 0..<4 { let a = Float(k) * 1.5708 + Float(i) * 0.785, q: Float = i == 0 ? 5.6 : 3.2; for y in 0..<15 { let t = Float(14 - y); if Float(y) > (i == 0 ? 0 : 3) { b.ball(7.5 + (q + sin(t * 0.7 + Float(k)) * 1.1) * cos(a), Float(y) + 0.5, 7.5 + (q + sin(t * 0.7 + Float(k)) * 1.1) * sin(a), i == 0 ? 0.7 : 1.1, 0.7, i == 0 ? 0.7 : 1.1, Vox(i == 0 ? 0xB79CFF : 0xE8B8FF, y < 3 ? 0.95 : 0.35)) } } } } }
            models["meduz"] = Model(parts: [bell] + tent, gait: .floaty, height: 1.5)
        }
        // Cârtița de Sare: spinare de cristale, bot în stea, gheare lungi
        do {
            let fur = Vox(0x7E6068, 0, .fur), salt = Vox(0xFFE0DC, 0.15, .crystal)
            let body = part(.body, 17, 19, 22, s, pivot: F3(8.5, 0, 10), joint: F3(0, 2 * s, 0)) { b in
                b.ball(8.5, 7, 9.5, 8.2, 7.4, 9.4, fur); b.ball(8.5, 5.5, 17, 4.4, 4, 3.6, fur.dim(1.1)); for k in 0..<6 { let a = Float(k) * 1.047; b.tube(F3(8.5, 5.5, 20), F3(8.5 + 2.6 * cos(a), 5.5 + 2.6 * sin(a), 20.6), 0.9, 0.7, Vox.skin(0xF29AA8)) }; b.box(5, 9, 17, 6, 10, 18, black); b.box(10, 9, 17, 11, 10, 18, black); b[6, 10, 18] = Vox(0xFFFFFF, 0.9); b[11, 10, 18] = Vox(0xFFFFFF, 0.9); b.box(7, 2, 19, 9, 3, 20, tooth)
                for (z, h, r) in [(2, 14, 1.8), (6, 18, 2.4), (10, 18.6, 2.4), (14, 15, 1.8)] as [(Float, Float, Float)] { b.tube(F3(8.5, 11, z), F3(8.5, h, z - 1.6), r, 0.7, salt); b.tube(F3(4.5, 10, z), F3(2.8, h - 3.5, z - 1), r * 0.7, 0.6, Vox(0xFFB8C8, 0.2, .crystal)); b.tube(F3(12.5, 10, z), F3(14.2, h - 3.5, z - 1), r * 0.7, 0.6, Vox(0xFFB8C8, 0.2, .crystal)) }
            }
            let arms = pair(.armL, .armR, 9, 7, 14, s, pivot: F3(4.5, 3.5, 2), joint: F3(9, 6, 3)) { b in b.ball(4.5, 3.5, 4, 3.6, 3.2, 4, fur.dim(0.85)); for x in [1, 4, 7] { b.tube(F3(Float(x) + 0.5, 2.5, 7), F3(Float(x) + 0.5, 0.8, 13), 1, 0.6, tooth) } }
            models["cartita"] = Model(parts: [body] + arms, gait: .crawler, height: 0.95)
        }
        // Cioplitor: miner de piatră cu coif-berbec
        do {
            let rock = Vox(0xC2A49C, 0, .plain), iron = Vox.metal(0x8A5A60), red = Vox(0xFF5A4A, 1)
            figure("cioplitor", Look(cloth: rock, trim: .leather(0x5A3A34), skin: rock.dim(0.8), leg: rock.dim(0.7)), size: 0.058, wide: 15, bulk: 7, head: { b in
                b.box(4, 0, 4, 14, 11, 14, rock.dim(1.08)); b.box(3, 8, 3, 15, 13, 15, iron); b.box(4, 14, 4, 14, 14, 14, iron.dim(1.15)); b.box(7, 9, 15, 11, 14, 17, .bronze()); b.box(8, 10, 18, 10, 13, 18, .bronze(0xF0C070)); b.box(5, 4, 14, 13, 7, 14, black); b.eyes(9, 4, 14, gap: 2, h: 3, red, slant: 1); b.box(5, 1, 14, 13, 3, 15, rock.dim(0.9)); for x in [6, 8, 10, 12] { b[x, 3, 15] = black }
                for m: Float in [-1, 1] { for k in 0..<14 { let a = Float(k) * 0.36, r = 3.9 - Float(k) * 0.12; b.ball(9.5 + m * (7.6 + Float(k) * 0.08), 9 + r * cos(a), 8 - r * sin(a), 1.5, 1.4, 1.4, Vox(k % 3 == 0 ? 0xC8AE88 : 0xF0DCBC)) } }
            }, torso: { b in b.speckle(Vox(0xFFB8C8, 0.15, .crystal), 0.07); for y in 5...12 { b.box(1 + y - 5, y, 8, 2 + y - 5, y, 8, .leather(0x5A3A34)) }; b.box(6, 3, 8, 8, 4, 8, .bronze()) }, arm: { b, _ in b.box(0, 9, 0, 10, 12, 10, rock.dim(1.15)); b.box(1, 12, 1, 9, 12, 9, Vox(0xFFD0D0, 0.1, .crystal)); b.box(1, 0, 1, 9, 4, 9, rock.dim(0.85)) })
        }
        // Vraci Palid: craniu alungit de sare, coroană de ace, robă care plutește
        do {
            let pale = Vox.cloth(0xEAD4CE), wine = Vox.cloth(0xB03A5A), needle = Vox(0xFFB8C8, 0.45, .crystal), bone = Vox(0xFFF6EE)
            figure("vraci", Look(cloth: pale, trim: wine, skin: bone, leg: pale), size: 0.052, wide: 10, legs: false, bulk: 4, head: { b in
                b.ball(9.5, 8, 9, 5.8, 7, 6.2, bone); b.box(5, 0, 7, 13, 4, 14, bone.dim(0.93)); b.ball(6.6, 7, 15, 1.9, 2.3, 2, black); b.ball(12.4, 7, 15, 1.9, 2.3, 2, black); b.box(6, 6, 14, 7, 7, 14, Vox(0xFF3A6A, 1)); b.box(11, 6, 14, 12, 7, 14, Vox(0xFF3A6A, 1)); b.box(9, 4, 14, 9, 5, 15, black); for x in stride(from: 6, to: 13, by: 2) { b.box(x, 0, 14, x, 2, 14, black) }
                for (x, z, h) in [(9.5, 11, 21), (5.5, 9, 19), (13.5, 9, 19), (3.4, 6, 16), (15.6, 6, 16)] as [(Float, Float, Float)] { b.tube(F3(9.5 + (x - 9.5) * 0.7, 12, z), F3(x, h, z - 2), 1.1, 0.6, needle) }; b.box(4, 11, 4, 14, 12, 13, wine); b.box(5, 0, 2, 13, 11, 5, pale.dim(0.9))
            }, torso: { b in b.box(3, 0, 8, 6, 12, 8, wine); b.box(4, 7, 8, 5, 9, 8, Vox(0xFF6A9A, 1)); b.box(0, 11, 0, 9, 12, 8, bone.dim(0.9)) }, arm: { b, _ in b.box(1, 3, 1, 6, 7, 6, pale.dim(0.9)); b.box(1, 3, 1, 6, 3, 6, wine) }, extra: { q in [q.part(.robe, 17, 8, 15, 0.052, pivot: F3(8.5, 0, 7.5), joint: .zero) { b in for y in 0..<8 { let r = 7.8 - Float(y) * 0.45; b.ball(8.5, Float(y) + 0.5, 7.5, r, 0.7, r - 0.8, y == 1 ? wine : pale.dim(0.8 + 0.03 * Float(y))) }; for x in stride(from: 0, to: 17, by: 3) { b.box(x, 0, 0, x, 1, 14, nil) }; b.box(7, 2, 14, 9, 7, 14, wine) }] })
        }
        // Tăciunar: om de cărbune crăpat, cu o flacără în loc de păr
        do {
            let coal = Vox(0x2E2629, 0, .leather), hot = Vox(0xFF6A1E, 1), fire = Vox(0xFFC03A, 1)
            figure("taciunar", Look(cloth: coal, trim: hot, skin: Vox(0xFF8A3A, 0.8), leg: coal), size: 0.051, wide: 10, bulk: 4, head: { b in
                b.ball(9.5, 6.5, 9, 6, 6.8, 6, coal); b.eyes(9, 5, 14, gap: 1, w: 3, h: 3, fire, slant: 1); b.box(6, 2, 14, 12, 3, 15, hot); for x in [7, 9, 11] { b[x, 3, 14] = coal; b[x, 3, 15] = coal }; b.speckle(hot, 0.07)
                for (x, z, h, r) in [(9.5, 8, 21, 3), (6.5, 9, 17.5, 2.4), (12.5, 9, 18, 2.4), (9.5, 12, 17, 2), (9.5, 4.5, 18, 2.2)] as [(Float, Float, Float, Float)] { b.tube(F3(x, 11, z), F3(x + 0.5, h, z - 2), r, 0.6, hot); b.tube(F3(x, 11.5, z + 0.7), F3(x + 0.3, h - 2.5, z - 0.8), r * 0.7, 0.6, fire) }
            }, torso: { b in b.speckle(hot, 0.08); b.box(3, 6, 8, 6, 10, 8, hot); b.box(4, 7, 8, 5, 9, 8, fire); b.box(2, 11, 8, 3, 11, 8, hot); b.box(7, 5, 8, 8, 6, 8, hot) }, arm: { b, _ in b.speckle(hot, 0.1, seed: 4); b.ball(4, 2, 4, 3.2, 2.4, 3.2, hot); b.ball(4, 2, 4.6, 2, 1.7, 2.8, fire) }, leg: { b in b.box(0, 0, 0, 4, 2, 5, coal); b.box(0, 3, 0, 4, 3, 4, hot); b.box(1, 0, 5, 3, 0, 5, hot) })
        }
        // Clopotar: clopotul e capul; limba clopotului îi ține loc de gură
        do {
            let brass = Vox.bronze(0xD29A38), maroon = Vox.cloth(0x7A342C)
            figure("clopotar", Look(cloth: maroon, trim: brass, skin: .skin(0x9A6A48), leg: .cloth(0x46282A)), size: 0.055, wide: 14, bulk: 6, head: { b in
                for y in 0..<15 { let t = Float(y) / 14, r = y < 3 ? 9.3 - Float(y) * 0.6 : 7.4 - 2.2 * t * t; b.ball(9.5, Float(y) + 0.5, 9.5, r, 0.8, r, y == 3 || y == 11 ? .bronze(0xF6CE78) : brass) }; b.ball(9.5, 1, 9.5, 6.4, 3, 6.4, nil); b.box(8, 0, 8, 10, 2, 10, .metal(0x5A4A40)); b.box(8, 15, 8, 10, 18, 10, .bronze(0xB07E2C)); b.box(9, 16, 7, 9, 17, 11, nil)
                b.box(5, 6, 15, 8, 8, 17, black); b.box(11, 6, 15, 14, 8, 17, black); b.box(5, 6, 17, 7, 7, 17, Vox(0xFF7A22, 1)); b.box(12, 6, 17, 14, 7, 17, Vox(0xFF7A22, 1)); b.box(6, 6, 15, 7, 7, 15, Vox(0xFF7A22, 1)); b.box(12, 6, 15, 13, 7, 15, Vox(0xFF7A22, 1)); b.box(4, 9, 14, 8, 10, 16, .bronze(0xF6CE78)); b.box(11, 9, 14, 15, 10, 16, .bronze(0xF6CE78))
            }, torso: { b in b.box(5, 0, 8, 8, 12, 8, brass); b.box(6, 6, 8, 7, 8, 8, Vox(0xFF7A22, 1)); b.box(0, 11, 0, 13, 12, 8, maroon.dim(1.3)) }, arm: { b, _ in b.box(1, 9, 1, 8, 11, 8, brass); b.box(1, 1, 1, 8, 4, 8, .leather(0x4A3028)) }, extra: { q in [q.cape(0.055, 17, 15, maroon.dim(0.85), brass)] })
        }
        // Umbrar: mantie goală, coarne subțiri, gheare de lumină
        do {
            let veil = Vox.cloth(0x3A2C70), claw = Vox(0xE08AFF, 1)
            figure("umbrar", Look(cloth: veil, trim: Vox(0x9A5CF0, 0.4), skin: Vox(0x6A44B0), leg: veil), size: 0.053, wide: 10, legs: false, bulk: 4, head: { b in
                b.ball(9.5, 7, 8.5, 6.4, 7.6, 6.8, veil.dim(1.15)); b.ball(9.5, 6, 14.4, 4.6, 5.4, 3, nil); b.box(5, 1, 10, 13, 11, 12, black); b.eyes(9, 6, 12, gap: 1, w: 3, h: 3, Vox(0xFF6AF4, 1), slant: 2); for m: Float in [-1, 1] { b.tube(F3(9.5 + m * 4.5, 11, 8), F3(9.5 + m * 8, 17, 6), 1.3, 0.8, Vox(0x9A5CF0, 0.3, .crystal)); b.tube(F3(9.5 + m * 8, 17, 6), F3(9.5 + m * 6.4, 21, 8), 0.8, 0.6, claw) }
            }, torso: { b in b.box(3, 5, 8, 6, 11, 8, black); b.box(4, 7, 8, 5, 9, 8, claw); b.paint(Vox(0x9A5CF0, 0.4)) { x, y, z in z == 8 && (x == 2 || x == 7) } }, arm: { b, _ in b.box(1, 4, 1, 6, 7, 6, veil.dim(0.85)); b.box(2, 1, 2, 5, 3, 5, black); for x in [2, 4] { b.box(x, 0, 5, x, 1, 7, claw) }; b.box(5, 0, 5, 5, 1, 7, claw) }, extra: { q in [q.part(.robe, 15, 10, 13, 0.053, pivot: F3(7.5, 0, 6.5), joint: F3(0, -1 * 0.053, 0)) { b in for y in 0..<10 { let r = 2.6 + Float(y) * 0.42 + 1.6 * sin(Float(y) * 0.5); b.ball(7.5, Float(y) + 0.5, 6.5, r + 0.4, 0.7, r - 0.6, veil.dim(0.55 + 0.05 * Float(y))) }; for x in 0..<15 where hash(x, 9) > 0.55 { b.box(x, 0, 0, x, 3, 12, nil) }; b.speckle(Vox(0x9A5CF0, 0.7), 0.05) }, q.cape(0.053, 15, 17, veil.dim(0.75), Vox(0x9A5CF0, 0.5), ragged: true)] })
        }
        // Prismă: ochi captiv într-un cristal, cu cioburi pe orbită
        do {
            let core = part(.spin, 15, 25, 15, s, pivot: F3(7.5, 12.5, 7.5), joint: F3(0, 0.95, 0)) { b in for y in 0..<25 { let r = 7.2 * (1 - abs(Float(y) - 12) / 13); for z in 0..<15 { for x in 0..<15 { if abs(Float(x) - 7) + abs(Float(z) - 7) <= r * 1.15 { b[x, y, z] = Vox(y > 15 ? 0xF0A8FF : y > 8 ? 0xB860F0 : 0x7A3CC8, 0.3, .crystal) } } } }; b.paint(Vox(0xFFE8FF, 1)) { x, y, z in x == 7 && (z == 0 || z == 14 || y % 5 == 0) || z == 7 && y % 5 == 0 } }
            let ring = part(.orbit, 27, 9, 27, s, pivot: F3(13.5, 4.5, 13.5), joint: F3(0, 0.95, 0)) { b in for k in 0..<4 { let a = Float(k) * 1.5708; b.tube(F3(13.5 + 11 * cos(a), 1, 13.5 + 11 * sin(a)), F3(13.5 + 11 * cos(a), 8, 13.5 + 11 * sin(a)), 1.5, 0.6, Vox(0xE8A0FF, 0.7, .crystal)) } }
            let base = part(.still, 17, 7, 17, s, pivot: F3(8.5, 0, 8.5), joint: .zero) { b in b.ball(8.5, 0, 8.5, 8.4, 4, 8.4, Vox(0x4A4078, 0, .plain)); for k in 0..<4 { let a = Float(k) * 1.5708 + 0.785; b.tube(F3(8.5 + 6 * cos(a), 1, 8.5 + 6 * sin(a)), F3(8.5 + 5 * cos(a), 6, 8.5 + 5 * sin(a)), 1.2, 0.8, .bronze()) }; b.plate(8.5, 8.5, 3, 3.4, Vox(0xD08AFF, 1)) }
            models["prisma"] = Model(parts: [core, ring, base], gait: .crystal, height: 1.6)
        }
        // Ecou: ce a rămas dintr-un erou stins. Glugă goală, față de porțelan crăpat, brațe cât lama
        do {
            let ash = Vox.cloth(0x6E7488), pale = Vox(0xF2F0EA), blue = Vox(0x8AC8FF, 1)
            figure("ecou", Look(cloth: ash, trim: Vox(0x9ADAFF, 0.5), skin: Vox(0xC8D4E8), leg: ash), size: 0.052, wide: 9, legs: false, bulk: 3, head: { b in
                b.ball(9.5, 7.5, 8.5, 6.4, 7.8, 6.8, ash.dim(1.1)); b.ball(9.5, 6.5, 14.2, 4.8, 6, 3, nil); b.ball(9.5, 6.5, 12.4, 4.2, 5.4, 2.2, pale); b.box(6, 7, 13, 8, 8, 14, black); b.box(11, 7, 13, 13, 8, 14, black); b[7, 7, 14] = blue; b[12, 7, 14] = blue; b.box(9, 2, 14, 10, 4, 14, black)
                for (x, y) in [(12, 11), (12, 10), (11, 9), (12, 6), (13, 5), (12, 4)] { b[x, y, 14] = blue; b[x, y, 13] = blue }; for k in 0..<7 { b.ball(9.5, 14 + Float(k), 7 - Float(k) * 0.9, 2.6 - Float(k) * 0.28, 1, 2.6 - Float(k) * 0.28, ash.dim(0.9)) }
            }, torso: { b in b.box(3, 5, 8, 5, 9, 8, black); b.box(4, 6, 8, 4, 8, 8, blue); b.speckle(ash.dim(0.75), 0.15) }, arm: { b, _ in b.box(2, 1, 2, 4, 3, 4, pale); for (x, y) in [(3, 0), (3, 1)] { b.box(x, y, 4, x, y, 6, Vox(0xBFE6FF, 0.9)) }; b.box(3, 0, 2, 3, 4, 6, Vox(0xBFE6FF, 0.9)) }, extra: { q in [q.part(.robe, 13, 11, 11, 0.052, pivot: F3(6.5, 0, 5.5), joint: F3(0, -0.02, 0)) { b in for y in 0..<11 { let r = 1.4 + Float(y) * 0.34; b.ball(6.5, Float(y) + 0.5, 5.5, r, 0.7, max(0.8, r - 0.8), ash.dim(0.55 + 0.045 * Float(y))) }; b.speckle(Vox(0x9ADAFF, 0.7), 0.08) }, q.cape(0.052, 13, 15, ash.dim(0.8), Vox(0x9ADAFF, 0.4), ragged: true)] })
        }
        // Vânătoarea de Jar: arcaș cu craniu de cerb și coarne aprinse
        do {
            let hide = Vox(0x4A3530, 0, .fur), bone = Vox(0xEBD9BC), hot = Vox(0xFF7A22, 1)
            figure("vanatoare", Look(cloth: hide, trim: .leather(0x9A5A2E), skin: .leather(0x2E2220), leg: hide), size: 0.054, wide: 11, bulk: 4, head: { b in
                b.ball(9.5, 7, 8, 5.4, 6.4, 5.8, hide); b.ball(9.5, 7.5, 12, 3.8, 4.2, 3.6, bone); b.box(8, 1, 12, 11, 5, 18, bone.dim(0.95)); b.box(8, 1, 18, 11, 2, 18, black); b.box(6, 7, 14, 7, 9, 15, black); b.box(12, 7, 14, 13, 9, 15, black); b.box(6, 7, 15, 7, 8, 15, hot); b.box(12, 7, 15, 13, 8, 15, hot)
                for m: Float in [-1, 1] { let x = 9.5 + m * 3; b.tube(F3(x, 11, 9), F3(x + m * 4, 15, 7), 1.1, 0.8, bone.dim(0.85)); b.tube(F3(x + m * 4, 15, 7), F3(x + m * 5, 21, 8), 0.8, 0.5, hot); b.tube(F3(x + m * 2.6, 13.6, 7.6), F3(x + m * 1.8, 19, 10), 0.7, 0.5, hot); b.tube(F3(x + m * 4.4, 17, 7), F3(x + m * 6, 18.5, 11), 0.6, 0.5, hot) }
            }, torso: { b in b.box(0, 11, 0, 10, 12, 8, Vox(0x8A5A40, 0, .fur)); for y in 4...10 { b.box(10 - y + 1, y, 8, 11 - y + 1, y, 8, .leather(0xB07038)) }; b.box(4, 6, 8, 6, 7, 8, hot) }, arm: { b, _ in b.box(1, 9, 1, 6, 11, 6, Vox(0x8A5A40, 0, .fur)); b.box(2, 4, 2, 5, 4, 5, hot) }, extra: { q in [q.cape(0.054, 12, 12, hide.dim(0.8), .leather(0x9A5A2E), ragged: true)] })
        }
        // Colos de Cenușă: munte de zgură răcită, cu cuptorul în piept și fără gât
        do {
            let ash = Vox(0x5E5862), crust = Vox(0x8E8892), hot = Vox(0xFF6A1E, 1), core = Vox(0xFFD070, 1)
            figure("colos", Look(cloth: ash, trim: crust, skin: ash.dim(0.85), leg: ash.dim(0.8)), size: 0.072, wide: 18, bulk: 8, head: { b in
                b.ball(9.5, 4.5, 9, 6.2, 5.6, 5.8, crust); b.box(4, 6, 12, 14, 8, 15, ash.dim(0.8)); b.eyes(9, 4, 14, gap: 2, w: 3, h: 2, hot); b.box(6, 0, 13, 13, 2, 15, crust.dim(0.8)); for x in [7, 9, 11] { b[x, 2, 15] = hot }
                for (x, h) in [(5, 12), (9, 15), (13, 11)] as [(Float, Float)] { b.tube(F3(x, 8, 7), F3(x + 0.6, h, 5), 1.8, 0.8, ash.dim(0.9)) }
            }, torso: { b in b.speckle(crust, 0.18); b.box(4, 4, 8, 13, 11, 8, .metal(0x3E3A44)); b.box(5, 5, 8, 12, 10, 8, hot); b.box(6, 5, 8, 11, 7, 8, core); for x in [6, 8, 10] { b.box(x, 5, 8, x, 10, 8, .metal(0x3E3A44)) }; b.box(0, 11, 0, 17, 12, 8, crust) }, arm: { b, _ in b.ball(6, 10, 6, 6, 3.6, 6, crust); b.speckle(ash, 0.2); b.ball(6, 3, 6, 5.2, 3.6, 5.2, ash.dim(0.85)); for (x, y, z) in [(3, 3, 11), (6, 2, 11), (8, 4, 11), (5, 8, 11), (7, 9, 11)] { b.box(x, y, z - 1, x + 1, y, z, hot) } }, leg: { b in b.box(0, 0, 0, 4, 2, 6, ash.dim(0.7)); b.box(1, 3, 4, 3, 3, 4, hot) })
        }
        // Manechin de paie, cu țintă pictată
        do {
            let straw = Vox(0xDDB55E, 0, .fur), sack = Vox.cloth(0xD8BC8C)
            let body = part(.body, 19, 29, 11, s, pivot: F3(9.5, 0, 5.5), joint: .zero) { b in
                b.box(9, 0, 5, 10, 9, 6, .bark(0x7A5232)); b.box(5, 0, 3, 14, 1, 8, .bark(0x5A3C24)); b.ball(9.5, 12, 5.5, 5, 6, 4.4, sack); b.box(0, 14, 4, 18, 16, 6, .bark(0x7A5232)); for x in [0, 18] { b.ball(Float(x) + 0.5, 15, 5.5, 1.6, 2.6, 2.6, straw) }; b.box(4, 13, 3, 14, 17, 8, sack); b.ball(9.5, 22.5, 5.5, 4.8, 4.8, 4.4, sack); b.box(5, 18, 2, 14, 18, 9, .leather(0x8A4A2E)); b.ball(9.5, 27, 5.5, 3, 1.8, 3, straw)
                b.paint(Vox.cloth(0xC8452F)) { x, y, z in let a = Float(x) - 9, c = Float(y) - 12, r = a * a + c * c; return z >= 8 && y < 18 && (r < 2 || r > 9 && r < 17) }; for (x, d) in [(7, 1), (12, 1)] { for k in -1...1 { b[x + k, 23 + k, 9] = black; b[x - k, 23 + k, 9] = black; b[x + k, 23 + k, 8 + d] = black; b[x - k, 23 + k, 8 + d] = black } }; b.box(8, 20, 9, 11, 20, 9, black)
            }
            models["manechin"] = Model(parts: [body], gait: .still, height: 1.45)
        }
        // Fierarul: lat, cu barbă împletită și șorț de piele
        let skin = Vox.skin(0xC88A62), beard = Vox(0xE0D4C0, 0, .fur)
        figure("fierar", Look(cloth: .cloth(0x8A4A38), trim: .leather(0x4A3226), skin: skin, leg: .cloth(0x46383C)), size: 0.056, wide: 15, bulk: 7, head: { b in
            b.ball(9.5, 8, 9, 6.4, 7, 6.2, skin); b.box(4, 0, 9, 14, 5, 15, beard); b.box(5, -1 + 1, 13, 13, 6, 16, beard); b.box(8, 0, 15, 10, 1, 17, .bronze()); b.box(6, 6, 14, 8, 7, 15, beard.dim(0.92)); b.box(11, 6, 14, 13, 7, 15, beard.dim(0.92)); b.box(8, 7, 14, 10, 9, 16, skin.dim(0.92)); b.box(6, 9, 14, 7, 10, 14, black); b.box(12, 9, 14, 13, 10, 14, black); b.box(5, 11, 14, 8, 11, 15, beard); b.box(11, 11, 14, 14, 11, 15, beard); b.box(3, 12, 3, 15, 13, 15, .leather(0x5A3A28)); b.ball(9.5, 13.5, 9, 6.4, 3, 6.4, Vox.cloth(0xB5432E)); b.box(4, 13, 14, 7, 15, 16, .bronze()); b.box(11, 13, 14, 14, 15, 16, .bronze()); b.box(5, 14, 16, 6, 14, 16, Vox(0xFFB84A, 0.6)); b.box(12, 14, 16, 13, 14, 16, Vox(0xFFB84A, 0.6))
        }, torso: { b in b.box(2, 0, 8, 12, 10, 8, .leather(0x7A5232)); b.box(4, 0, 8, 10, 1, 8, .leather(0x5A3A24)); b.box(3, 9, 8, 3, 9, 8, .bronze()); b.box(11, 9, 8, 11, 9, 8, .bronze()); b.box(6, 2, 8, 8, 4, 8, .metal(0x9AA4B0)) }, arm: { b, _ in b.box(2, 1, 2, 8, 8, 8, skin); b.box(1, 2, 1, 9, 5, 9, .leather(0x5A3A28)); b.box(2, 0, 2, 8, 1, 8, .leather(0x46302A)) })
        // Negustorul: turban înalt, rucsac cât el, mustață răsucită
        figure("negustor", Look(cloth: .cloth(0x2C7A78), trim: .cloth(0xE8B448), skin: .skin(0xD49A70), leg: .cloth(0x2A4A58)), size: 0.052, wide: 12, head: { b in
            let sk = Vox.skin(0xD49A70); b.ball(9.5, 6.5, 9, 5.8, 6.6, 5.8, sk); b.box(0, 0, 0, 18, 0, 18, nil); b.box(8, 4, 14, 10, 6, 16, sk.dim(0.92)); b.box(6, 6, 14, 7, 8, 14, black); b.box(12, 6, 14, 13, 8, 14, black); b[6, 8, 14] = Vox(0xFFFFFF, 0.5); b[12, 8, 14] = Vox(0xFFFFFF, 0.5); b.tube(F3(9.5, 3.5, 15), F3(4, 4.5, 15), 1.1, 0.7, Vox(0x4A2E22, 0, .fur)); b.tube(F3(9.5, 3.5, 15), F3(15, 4.5, 15), 1.1, 0.7, Vox(0x4A2E22, 0, .fur)); b.box(3, 5, 14, 3, 6, 15, Vox(0x4A2E22, 0, .fur)); b.box(15, 5, 14, 15, 6, 15, Vox(0x4A2E22, 0, .fur))
            b.ball(9.5, 12, 9, 7.6, 3.4, 7.4, .cloth(0xE8B448)); b.ball(9.5, 15.5, 9, 6, 3.6, 5.8, .cloth(0xD0543A)); b.paint(.cloth(0xF4D07A)) { x, y, z in (x + y + z) % 6 == 0 && y > 9 }; b.box(8, 12, 15, 10, 15, 16, .bronze()); b.box(9, 13, 16, 9, 14, 17, Vox(0x7AF0E0, 1)); b.tube(F3(9.5, 16, 15), F3(10.5, 21, 13), 0.9, 0.6, .cloth(0xF4F0E0))
        }, torso: { b in b.box(4, 5, 8, 7, 12, 8, .cloth(0xF0E4C8)); b.box(1, 1, 8, 3, 4, 8, .leather(0x8A5A34)); b.box(8, 1, 8, 10, 3, 8, .leather(0x8A5A34)); for y in stride(from: 6, to: 12, by: 2) { b[5, y, 8] = .bronze() } }, arm: { b, _ in b.box(1, 4, 1, 7, 7, 7, .cloth(0x2C7A78)); b.box(1, 4, 1, 7, 4, 7, .cloth(0xE8B448)) }, extra: { q in [q.part(.body, 17, 24, 9, 0.052, pivot: F3(8.5, 0, 9), joint: F3(0, 5 * 0.052, -4 * 0.052)) { b in b.box(1, 0, 1, 15, 15, 8, .leather(0x9A6A3C)); b.box(1, 9, 0, 15, 10, 8, .leather(0x5A3A24)); b.box(3, 2, 0, 7, 6, 0, .leather(0x7A5230)); b.box(9, 2, 0, 13, 6, 0, .leather(0x7A5230)); b.tube(F3(1, 18, 4.5), F3(16, 18, 4.5), 2.6, 2.6, .cloth(0x5A4AA0)); b.box(3, 16, 2, 4, 20, 7, .leather(0x5A3A24)); b.box(12, 16, 2, 13, 20, 7, .leather(0x5A3A24)); b.box(0, 3, 3, 0, 7, 5, .bronze()); b.tube(F3(14, 16, 2), F3(15, 23, 2), 0.7, 0.7, .bark(0xD8B070)); b.box(16, 4, 3, 16, 8, 6, Vox(0xFFC45A, 0.8)) }] })
    }
}
