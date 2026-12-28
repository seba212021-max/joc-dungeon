import Foundation

/// Locuitorii celor cinci zone de sub Boltă: ghețarul, stupul, arhiva, orologiul și inima.
extension ModelLibrary {
    mutating func depths() {
        let s: Float = 0.05, black = Vox(0x120E12), tooth = Vox(0xF6ECD4)
        iceFolk(s, black, tooth); hiveFolk(s, black, tooth); archiveFolk(s, black); clockFolk(s, black); heartFolk(s, black, tooth); depthPieces()
        // Ucenicul: poartă jarul într-un felinar, cu un ghiozdan mai mare decât el
        figure("ucenic", Look(cloth: .cloth(0xD07A34), trim: .leather(0x6A4426), skin: .skin(0xD49A70), leg: .cloth(0x5A4636)), size: 0.044, wide: 10, bulk: 3, head: { b in
            let sk = Vox.skin(0xDBA47C); b.ball(9.5, 6.5, 9, 6, 6.6, 6, sk); b.box(0, 0, 0, 18, 0, 18, nil); b.eyes(9, 5, 14, gap: 2, w: 2, h: 3, black); b[6, 7, 14] = tooth; b[12, 7, 14] = tooth; b.box(9, 4, 14, 10, 5, 15, sk.dim(0.92)); b.box(8, 2, 14, 11, 2, 14, .skin(0x9A5A44))
            b.ball(9.5, 11, 8.5, 7.2, 4, 7, .cloth(0xF0B050)); b.box(1, 8, 13, 17, 9, 16, .cloth(0xE09A3C)); b.ball(9.5, 15.5, 8, 2, 2, 2, .cloth(0xF8E0B0)); b.box(3, 0, 5, 15, 1, 13, .cloth(0xF8E0B0))
        }, torso: { b in b.box(1, 2, 8, 2, 12, 8, .leather(0x6A4426)); b.box(7, 2, 8, 8, 12, 8, .leather(0x6A4426)) }, extra: { q in [q.part(.body, 14, 17, 8, 0.044, pivot: F3(7, 0, 7), joint: F3(0, 7 * 0.044, -4 * 0.044)) { b in b.box(1, 0, 1, 12, 13, 7, .leather(0x8A5C34)); b.box(1, 9, 1, 12, 10, 7, .leather(0x5E3C22)); b.box(0, 14, 2, 13, 16, 5, .cloth(0x5F8A9A)); b.box(4, 3, 0, 9, 7, 1, .leather(0xA87444)); b.box(6, 5, 0, 7, 6, 0, .bronze()) }] })
    }

    // MARK: Ghețarul Adormit
    private mutating func iceFolk(_ s: Float, _ black: Vox, _ tooth: Vox) {
        let ice = Vox(0xBFE8FA, 0.12, .crystal), deep = Vox(0x4E92C8, 0.05, .crystal), glow = Vox(0xD8FBFF, 1), snow = Vox(0xF4FAFF, 0, .fur), hide = Vox(0x3E5272, 0, .fur)
        // Țurțurar: bătrân cu barbă de țurțuri și o coroană pe care o aruncă
        figure("turtur", Look(cloth: hide, trim: snow, skin: Vox(0x8AB8D8, 0, .skin), leg: hide.dim(0.8)), size: 0.053, wide: 11, bulk: 5, head: { b in
            b.ball(9.5, 7.5, 9, 6.2, 6.8, 6.2, Vox(0x8AB8D8, 0, .skin)); b.box(4, 9, 11, 14, 10, 15, snow); b.eyes(9, 6, 14, gap: 1, w: 3, h: 3, glow, slant: 1); b.box(8, 4, 14, 10, 6, 17, Vox(0x6E9CC0, 0, .skin))
            for (x, l) in [(4, 5), (6, 2), (8, 0), (10, 1), (12, 0), (14, 4)] { b.tube(F3(Float(x) + 0.5, 5, 14), F3(Float(x) + 0.5, Float(l), 16), 1.3, 0.5, ice) }
            for (x, z, h) in [(9.5, 9, 21), (6, 9, 18), (13, 9, 18), (4, 6, 15), (15, 6, 15), (9.5, 5, 18)] as [(Float, Float, Float)] { b.tube(F3(x, 12, z), F3(x + (x - 9.5) * 0.25, h, z - 1), 1.7, 0.5, Int(x) % 2 == 0 ? deep : ice) }
        }, torso: { b in b.box(0, 9, 0, 10, 12, 8, snow); b.speckle(snow, 0.08); b.box(4, 5, 8, 6, 8, 8, glow) }, arm: { b, _ in b.box(1, 8, 1, 7, 11, 7, snow); b.tube(F3(4.5, 2, 4.5), F3(4.5, 0, 7), 1.6, 0.7, ice) }, extra: { q in
            [q.part(.body, 13, 18, 7, 0.053, pivot: F3(6.5, 0, 6), joint: F3(0, 8 * 0.053, -4 * 0.053)) { b in for (x, h) in [(2, 13), (5, 17), (8, 15), (11, 12)] { b.tube(F3(Float(x), 1, 3), F3(Float(x) + Float(x - 6) * 0.3, Float(h), 2), 1.8, 0.5, h % 2 == 0 ? ice : deep) }; b.box(0, 1, 1, 12, 3, 5, .leather(0x4A3A44)) }]
        })
        // Colț-de-Ger: fiară joasă, numai colți și umeri
        do {
            let body = part(.body, 19, 19, 27, s, pivot: F3(9.5, 0, 13), joint: F3(0, 5 * s, 0)) { b in
                b.ball(9.5, 7, 9, 7, 6, 8.6, hide); b.ball(9.5, 9, 15, 8.6, 7, 6, snow); b.ball(9.5, 7, 21, 5.4, 5, 5, snow.dim(0.93)); b.box(6, 3, 23, 12, 5, 26, black); b.box(6, 6, 23, 12, 8, 26, snow); b.eyes(9, 8, 26, gap: 2, w: 2, h: 3, glow, slant: 1); b.box(6, 11, 25, 12, 12, 26, deep)
                for m: Float in [-1, 1] { b.tube(F3(9.5 + m * 3.6, 5, 24), F3(9.5 + m * 4.6, 0.5, 26), 1.4, 0.6, ice); b.tube(F3(9.5 + m * 4, 11, 20), F3(9.5 + m * 6.4, 16, 18), 1.6, 0.6, snow) }
                for (z, h) in [(5, 14), (9, 17), (13, 19), (17, 17)] { b.tube(F3(9.5, 11, Float(z)), F3(9.5, Float(h), Float(z) - 3), 2, 0.6, z % 2 == 0 ? deep : ice) }; b.tube(F3(9.5, 8, 3), F3(9.5, 12, 0), 1.6, 0.6, ice)
            }
            let fore = pair(.armL, .armR, 7, 11, 9, s, pivot: F3(3.5, 9, 3.5), joint: F3(6.5, 11, 5)) { b in b.tube(F3(3.5, 9, 3.5), F3(3.5, 2, 4), 2.4, 2, hide); b.box(1, 0, 2, 5, 1, 7, snow); for x in [1, 3, 5] { b[x, 0, 8] = ice } }
            let hind = pair(.legL, .legR, 7, 9, 8, s, pivot: F3(3.5, 8, 3.5), joint: F3(5, 8, -7)) { b in b.tube(F3(3.5, 7, 3.5), F3(3.5, 2, 3), 2.6, 1.8, hide.dim(0.85)); b.box(1, 0, 1, 5, 1, 6, snow) }
            models["colt"] = Model(parts: [body] + fore + hind, gait: .crawler, height: 1.15)
        }
        // Zăpor: un baraj de gheață cu picioare; brațele lui sunt uși
        do {
            let z: Float = 0.062
            let body = part(.body, 23, 25, 17, z, pivot: F3(11.5, 0, 8.5), joint: F3(0, 6 * z, 0)) { b in
                b.box(2, 0, 2, 20, 21, 14, deep); b.box(4, 2, 14, 18, 19, 15, ice); b.paint(ice) { x, y, q in hash(x / 4, y / 3, q / 4) > 0.55 }; for (x, h) in [(4, 24), (9, 22), (15, 24), (18, 21)] { b.tube(F3(Float(x), 19, 8), F3(Float(x), Float(h), 7), 2.6, 0.8, ice) }
                b.box(6, 12, 15, 16, 16, 16, black); b.box(7, 13, 16, 9, 15, 16, glow); b.box(13, 13, 16, 15, 15, 16, glow); b[9, 15, 16] = black; b[13, 15, 16] = black; b.box(5, 17, 14, 17, 18, 16, snow); b.box(8, 5, 15, 14, 8, 15, black); for x in [8, 10, 12, 14] { b[x, 8, 16] = ice; b[x, 5, 16] = ice }
            }
            let arms = pair(.armL, .armR, 9, 23, 19, z, pivot: F3(4.5, 18, 7), joint: F3(14, 20, 1)) { b in b.box(2, 1, 2, 6, 21, 16, ice); b.box(3, 3, 3, 7, 19, 15, deep); b.box(1, 9, 1, 7, 11, 17, .metal(0x6E88A4)); b.box(7, 8, 7, 8, 12, 11, .bronze(0xA8B8C8)); for y in [2, 20] { b.box(2, y, 2, 6, y, 16, snow) } }
            let legs = pair(.legL, .legR, 9, 7, 10, z, pivot: F3(4.5, 7, 4.5), joint: F3(5.6, 7, 0)) { b in b.box(0, 0, 0, 8, 6, 8, deep.dim(0.85)); b.box(0, 0, 0, 8, 1, 9, snow) }
            models["zapor"] = Model(parts: [body] + arms + legs, gait: .biped, height: 1.95)
        }
        // Crivățul: viscol cu mască de os și coarne de gheață
        do {
            let z: Float = 0.082, bone = Vox(0xF2EEE4), veil = Vox(0xA8CDE8, 0, .fur), dark = Vox(0x35507E, 0, .fur)
            let body = part(.float, 33, 37, 29, z, pivot: F3(16.5, 0, 14), joint: F3(0, 2 * z, 0)) { b in
                for y in 0..<37 { let t = Float(y) / 36, r = 3 + 11 * t * (1.25 - 0.45 * t), a = Float(y) * 0.5; b.ball(16.5 + 2.4 * (1 - t) * sin(a), Float(y) + 0.5, 14 + 2.4 * (1 - t) * cos(a), r, 0.8, r * 0.82, (y / 3) % 2 == 0 ? dark : veil) }
                b.paint(snow) { x, y, q in hash(x / 2, y / 2, q / 2) > 0.86 }; b.ball(16.5, 24, 25, 5, 6, 3, black); b.ball(16.5, 24, 25.4, 3, 4, 3, Vox(0x8AE6FF, 1)); b.box(16, 18, 26, 17, 30, 28, bone); for y in [20, 23, 26, 29] { b.box(11, y, 24, 22, y, 27, bone, keep: { _, _, q in q > 26 && false }) }
            }
            let head = part(.head, 41, 33, 21, z, pivot: F3(20.5, 0, 9), joint: F3(0, 36 * z, 2 * z)) { b in
                b.ball(20.5, 8, 8, 8, 9, 8, dark); b.ball(20.5, 8, 13.5, 6, 8, 5, bone); b.box(18, 0, 13, 22, 6, 20, bone); b.box(19, 1, 20, 21, 2, 20, black); b.ball(16.6, 9.5, 17.4, 2.2, 2.6, 2, black); b.ball(24.4, 9.5, 17.4, 2.2, 2.6, 2, black); b.box(16, 9, 17, 17, 10, 18, glow); b.box(24, 9, 17, 25, 10, 18, glow)
                for m: Float in [-1, 1] { b.tube(F3(20.5 + m * 5, 13, 8), F3(20.5 + m * 13, 19, 5), 2, 1.5, ice); b.tube(F3(20.5 + m * 13, 19, 5), F3(20.5 + m * 16, 31, 7), 1.5, 0.6, ice); b.tube(F3(20.5 + m * 10, 17, 6), F3(20.5 + m * 9, 27, 8), 1.2, 0.6, deep); b.tube(F3(20.5 + m * 14, 23, 6), F3(20.5 + m * 19, 27, 8), 1, 0.6, deep) }
                b.paint(snow) { x, y, q in q < 9 && y > 12 && abs(x - 20) < 7 }
            }
            let shards = only(part(.orbit, 51, 17, 51, z, pivot: F3(25.5, 8.5, 25.5), joint: F3(0, 22 * z, 0)) { b in for k in 0..<7 { let a = Float(k) * 0.8976; b.tube(F3(25.5 + 21 * cos(a), 1, 25.5 + 21 * sin(a)), F3(25.5 + 22 * cos(a + 0.12), 15, 25.5 + 22 * sin(a + 0.12)), 2, 0.6, k % 2 == 0 ? ice : deep) } }, 1)
            let crown = only(part(.head, 31, 17, 17, z, pivot: F3(15.5, 0, 8), joint: F3(0, 48 * z, 0)) { b in for k in 0..<7 { let x = 3 + Float(k) * 4.1; b.tube(F3(x, 0, 8), F3(x + (x - 15.5) * 0.3, 16 - abs(x - 15.5) * 0.5, 6), 1.7, 0.6, glow) } }, 2)
            let arms = pair(.armL, .armR, 13, 32, 15, z, pivot: F3(6.5, 30, 6.5), joint: F3(15, 34, 0)) { b in b.tube(F3(6.5, 30, 6.5), F3(6.5, 12, 6.5), 4, 2.6, veil); b.ball(6.5, 9, 6.5, 4, 3.6, 4, snow); for (x, q) in [(2, 9), (5, 12), (8, 12), (11, 9)] { b.tube(F3(Float(x), 8, Float(q)), F3(Float(x), 0, Float(q) + 1.5), 1.3, 0.5, ice) } }
            models["crivatul"] = Model(parts: [body, head, shards, crown] + arms, gait: .floaty, height: 4.6)
        }
    }
    private func only(_ p: Part, _ from: Int, _ to: Int = 9) -> Part { var q = p; q.from = from; q.to = to; return q }

    // MARK: Stupul de Chihlimbar
    private mutating func hiveFolk(_ s: Float, _ black: Vox, _ tooth: Vox) {
        let amber = Vox(0xF2A326, 0.12, .fur), dark = Vox(0x3A241C, 0, .fur), wax = Vox(0xF4D68A, 0.05, .skin), honey = Vox(0xFFB62E, 0.75, .crystal), fire = Vox(0xFFE08A, 1), wing = Vox(0xF6E8C0, 0.25, .crystal)
        // Acar: viespe rotundă cu ac cât ea
        do {
            let body = part(.body, 13, 15, 25, 0.042, pivot: F3(6.5, 7.5, 13), joint: F3(0, 0.85, 0)) { b in
                b.ball(6.5, 7, 8.5, 5.4, 5.4, 7, amber); b.paint(dark) { _, _, z in z < 14 && (z / 2) % 2 == 0 }; b.tube(F3(6.5, 6, 3), F3(6.5, 4, 0), 1.3, 0.5, .metal(0xE8E0D8)); b.ball(6.5, 7.5, 17, 4.4, 4.2, 4, dark.dim(1.3)); b.ball(3.2, 8.5, 20, 2.3, 2.8, 2.2, Vox(0xFF5A3A, 0.9)); b.ball(9.8, 8.5, 20, 2.3, 2.8, 2.2, Vox(0xFF5A3A, 0.9)); b.box(5, 4, 19, 7, 5, 22, tooth)
                b.tube(F3(4.5, 11, 18), F3(2, 14, 21), 0.6, 0.5, dark); b.tube(F3(8.5, 11, 18), F3(11, 14, 21), 0.6, 0.5, dark)
            }
            let wings = pair(.wingL, .wingR, 15, 1, 9, 0.042, pivot: F3(0, 0.5, 4.5), joint: F3(2, 25, 0)) { b in for x in 0..<15 { let h = Int(4 * sin(Float(x + 1) / 15.5 * 3.1)); b.box(x, 0, 4 - h, x, 0, 4 + h, x % 4 == 0 ? honey : wing) } }
            models["acar"] = Model(parts: [body] + wings, gait: .flyer, height: 1.2)
        }
        // Cocon: ou de ceară prins de podea, prin care se vede ceva mișcând
        do {
            let egg = part(.float, 19, 25, 19, s, pivot: F3(9.5, 0, 9.5), joint: .zero) { b in
                b.ball(9.5, 12, 9.5, 8.4, 11.6, 8.4, wax); b.paint(honey) { x, y, z in let a = atan2(Float(z) - 9, Float(x) - 9); return Int((a + 3.2) * 2.6 + Float(y) * 0.5) % 5 == 0 && y > 2 }; b.ball(9.5, 13, 17, 3.6, 5, 2.4, black); b.ball(9.5, 13, 16.6, 2.6, 4, 2, Vox(0xFF8A2A, 1)); b.box(8, 13, 18, 8, 14, 18, black); b.box(11, 13, 18, 11, 14, 18, black)
            }
            let base = part(.still, 25, 6, 25, s, pivot: F3(12.5, 0, 12.5), joint: .zero) { b in for k in 0..<7 { let a = Float(k) * 0.9; b.tube(F3(12.5, 4, 12.5), F3(12.5 + 11 * cos(a), 0.5, 12.5 + 11 * sin(a)), 2.4, 1, wax.dim(0.85)) } }
            models["cocon"] = Model(parts: [egg, base], gait: .blob, height: 1.35)
        }
        // Cerar: lumânare care merge, topită pe umeri
        figure("cerar", Look(cloth: wax, trim: honey, skin: wax.dim(0.9), leg: wax.dim(0.82)), size: 0.054, wide: 10, bulk: 4, head: { b in
            b.box(5, 0, 5, 13, 12, 13, wax); for (x, z) in [(5, 5), (13, 5), (5, 13), (13, 13)] { b.box(x, 0, z, x, 12, z, nil) }; b.plate(9.5, 9.5, 13, 4.6, wax.dim(1.05)); b.box(9, 13, 9, 9, 15, 9, black); b.ball(9.5, 18, 9.5, 2.4, 3.6, 2.4, Vox(0xFF9A2A, 1)); b.ball(9.5, 17.4, 9.5, 1.4, 2.4, 1.4, fire)
            b.eyes(9, 5, 14, gap: 1, w: 3, h: 4, black, slant: -1); b.box(7, 6, 13, 7, 7, 14, fire); b.box(11, 6, 13, 11, 7, 14, fire); b.box(8, 2, 13, 10, 3, 14, black); for (x, l) in [(5, 6), (8, 9), (12, 5), (13, 8)] { b.box(x, l, 14, x, 12, 14, wax.dim(1.06)) }
        }, torso: { b in for x in 0..<10 { let l = 6 + Int(hash(x, 3) * 6); b.box(x, l, 8, x, 12, 8, wax.dim(1.06)) }; b.box(4, 5, 8, 5, 8, 8, honey) }, arm: { b, _ in b.ball(4, 10, 4, 3.6, 2.4, 3.6, wax.dim(1.06)); b.box(3, 0, 3, 5, 1, 5, fire) })
        // Trântor: bondar cât un vițel, cu frunte de berbec
        do {
            let z: Float = 0.06
            let body = part(.body, 25, 23, 31, z, pivot: F3(12.5, 0, 14), joint: F3(0, 4 * z, 0)) { b in
                b.ball(12.5, 9.5, 10, 11.4, 9.4, 10, amber); b.paint(dark) { _, _, q in (q / 3) % 2 == 0 }; b.ball(12.5, 11, 20, 9.4, 8.4, 6, Vox(0xF8D070, 0, .fur)); b.ball(12.5, 8.5, 26, 6, 5.8, 4.6, dark.dim(1.2)); b.box(5, 11, 26, 19, 15, 30, .bark(0xB07A3A)); b.box(7, 12, 30, 17, 14, 30, .bark(0xD8A05A))
                b.box(8, 8, 29, 10, 9, 30, Vox(0xFF5A3A, 1)); b.box(14, 8, 29, 16, 9, 30, Vox(0xFF5A3A, 1)); b.tube(F3(9, 5, 28), F3(10.5, 2, 30), 1.2, 0.6, tooth); b.tube(F3(16, 5, 28), F3(14.5, 2, 30), 1.2, 0.6, tooth)
                for m: Float in [-1, 1] { b.tube(F3(12.5 + m * 6, 14, 27), F3(12.5 + m * 11, 19, 25), 1.7, 0.8, .bark(0x7A4E26)) }
            }
            let wings = pair(.wingL, .wingR, 13, 1, 9, z, pivot: F3(0, 0.5, 4.5), joint: F3(4, 23, 1)) { b in for x in 0..<13 { let h = Int(4 * sin(Float(x + 1) / 13.5 * 3.1)); b.box(x, 0, 4 - h, x, 0, 4 + h, x % 4 == 0 ? honey : wing) } }
            let legs = pair(.legL, .legR, 7, 7, 21, z, pivot: F3(1, 6, 10), joint: F3(8, 7, 1)) { b in for q in [2, 10, 18] { b.tube(F3(1, 5, Float(q)), F3(4.5, 5, Float(q)), 1.3, 1.2, dark); b.tube(F3(4.5, 5, Float(q)), F3(5.5, 0, Float(q)), 1.2, 0.7, dark.dim(1.4)) } }
            models["trantor"] = Model(parts: [body] + wings + legs, gait: .crawler, height: 1.5)
        }
        // Regina de Ceară: rochie din faguri, coroană de lumânări, burtă de chihlimbar
        do {
            let z: Float = 0.082, comb = Vox(0xE09A2A, 0.1, .bark), gold = Vox.bronze(0xFFCC5A)
            let gown = part(.float, 37, 27, 33, z, pivot: F3(18.5, 0, 16.5), joint: .zero) { b in
                for y in 0..<27 { let t = Float(y) / 26, r = 17 - 9.5 * t.squareRoot() + (y % 7 < 2 ? 1 : 0); b.ball(18.5, Float(y) + 0.5, 16.5, r, 0.8, r * 0.9, y % 7 < 2 ? gold : (y / 7) % 2 == 0 ? comb : wax) }
                for k in 0..<18 { let a = Float(k) * 0.349, y = 4 + (k % 3) * 7, t = Float(y) / 26, r = 16.4 - 9.5 * t.squareRoot(); b.ball(18.5 + r * cos(a), Float(y) + 0.5, 16.5 + r * 0.9 * sin(a), 1.9, 2.2, 1.9, honey) }
            }
            let torso = part(.float, 25, 19, 17, z, pivot: F3(12.5, 0, 8), joint: F3(0, 25 * z, 0)) { b in b.ball(12.5, 9, 8, 7.4, 10, 6, amber); b.paint(dark) { _, y, _ in y % 5 < 2 && y < 12 }; b.ball(12.5, 15, 8, 9.4, 3.6, 6, Vox(0xFBE6B8, 0, .fur)); b.ball(12.5, 9, 13.4, 3.4, 4.4, 2, gold); b.ball(12.5, 9, 14.4, 2.2, 3.2, 1.8, Vox(0xFF8A1E, 1)) }
            let head = part(.head, 23, 27, 21, z, pivot: F3(11.5, 0, 9), joint: F3(0, 42 * z, 1 * z)) { b in
                b.ball(11.5, 7, 9, 7, 7.4, 6.8, wax); b.ball(6.6, 8, 13.6, 3.2, 4, 3, Vox(0x7A1E12)); b.ball(16.4, 8, 13.6, 3.2, 4, 3, Vox(0x7A1E12)); b.box(6, 8, 16, 7, 9, 16, Vox(0xFFD070, 1)); b.box(16, 8, 16, 17, 9, 16, Vox(0xFFD070, 1)); b.box(10, 2, 14, 12, 3, 16, black); b.tube(F3(9, 3, 14), F3(8, 0.5, 17), 0.9, 0.6, dark); b.tube(F3(14, 3, 14), F3(15, 0.5, 17), 0.9, 0.6, dark)
                b.box(3, 12, 3, 19, 14, 15, gold, keep: { x, _, q in let a = Float(x) - 11, c = Float(q) - 9; return a * a + c * c > 60 || a * a + c * c < 22 }); for k in 0..<7 { let a = Float(k) * 0.8976 + 1.571, x = 11.5 + 6.4 * cos(a), q = 9 + 6 * sin(a), h: Float = k == 0 ? 21 : k % 2 == 0 ? 19 : 17; b.tube(F3(x, 13, q), F3(x, h, q), 1.4, 1.3, wax); b.ball(x, h + 2.6, q, 1.3, 2.6, 1.3, Vox(0xFFA030, 1)) }
            }
            let wings = pair(.wingL, .wingR, 29, 1, 19, z, pivot: F3(0, 0.5, 9.5), joint: F3(5, 38, -5)) { b in for x in 0..<29 { let h = Int(9 * sin(Float(x + 1) / 29.5 * 3.1)); b.box(x, 0, 9 - h, x, 0, 9 + h, x % 5 == 0 || h == 0 ? honey : wing) } }
            let open = only(part(.orbit, 47, 9, 47, z, pivot: F3(23.5, 4.5, 23.5), joint: F3(0, 30 * z, 0)) { b in for k in 0..<6 { let a = Float(k) * 1.0472, x = 23.5 + 20 * cos(a), q = 23.5 + 20 * sin(a); b.ball(x, 3, q, 2.4, 3, 2.4, wax); b.ball(x, 7, q, 1.2, 2, 1.2, fire) } }, 1)
            let blaze = only(part(.head, 27, 21, 17, z, pivot: F3(13.5, 0, 8), joint: F3(0, 60 * z, 0)) { b in for (x, h, r) in [(13.5, 20, 3.6), (8, 15, 2.8), (19, 15, 2.8), (3.5, 10, 2), (23.5, 10, 2)] as [(Float, Float, Float)] { b.tube(F3(x, 1, 8), F3(x + 0.6, h, 7), r, 0.6, Vox(0xFF7A1E, 1)); b.tube(F3(x, 1, 9.4), F3(x, h * 0.65, 9), r * 0.6, 0.6, fire) } }, 2)
            let arms = pair(.armL, .armR, 9, 25, 11, z, pivot: F3(4.5, 23, 4.5), joint: F3(10.5, 39, 0)) { b in b.tube(F3(4.5, 23, 4.5), F3(4.5, 9, 5), 2.2, 1.6, dark.dim(1.3)); b.box(1, 9, 1, 7, 11, 8, gold); for x in [2, 5, 7] { b.tube(F3(Float(x), 8, 5), F3(Float(x), 1, 8), 1, 0.5, honey) } }
            models["regina"] = Model(parts: [gown, torso, head, open, blaze] + wings + arms, gait: .floaty, height: 5.1)
        }
    }

    // MARK: Arhiva Scufundată
    private mutating func archiveFolk(_ s: Float, _ black: Vox) {
        let paper = Vox(0xF4E8C8, 0.04), ink = Vox(0x1C2A5A, 0.02, .cloth), gold = Vox.bronze(0xE0B050), glow = Vox(0x6AF4DC, 1), seal = Vox(0xE0403A, 0.25, .skin)
        // Pecete: stelă cu sigiliu de ceară; cât stă în picioare, ceilalți nu cad
        do {
            let slab = part(.still, 17, 27, 9, s, pivot: F3(8.5, 0, 4.5), joint: .zero) { b in b.box(0, 0, 0, 16, 3, 8, Vox(0x6E7E88, 0, .plain)); b.box(2, 3, 1, 14, 23, 7, Vox(0x8A9AA4, 0, .plain)); b.box(4, 24, 2, 12, 26, 6, Vox(0x8A9AA4, 0, .plain)); b.ball(8.5, 14, 7, 5.4, 5.4, 1.8, seal); for (x, y) in [(8, 10), (8, 11), (8, 12), (8, 13), (8, 14), (8, 15), (8, 16), (8, 17), (6, 14), (7, 15), (10, 14), (9, 15), (6, 12), (10, 12)] { b[x, y, 8] = Vox(0xFFD0A0, 1) }; for y in [6, 21] { b.box(4, y, 7, 12, y, 7, glow) } }
            let ring = part(.orbit, 37, 5, 37, s, pivot: F3(18.5, 2.5, 18.5), joint: F3(0, 0.8, 0)) { b in for k in 0..<5 { let a = Float(k) * 1.2566; b.ball(18.5 + 15 * cos(a), 2.5, 18.5 + 15 * sin(a), 1.8, 1.8, 1.8, seal); b.ball(18.5 + 15 * cos(a), 2.5, 18.5 + 15 * sin(a), 1, 2.4, 1, glow) } }
            models["pecete"] = Model(parts: [slab, ring], gait: .still, height: 1.5)
        }
        // Copist: glugă cu o călimară în loc de cap și o pană cât o suliță
        figure("copist", Look(cloth: ink, trim: gold, skin: Vox(0x101830), leg: ink), size: 0.053, wide: 10, legs: false, bulk: 4, head: { b in
            b.box(4, 0, 4, 14, 9, 14, Vox(0x2A4A8A, 0.1, .crystal)); b.box(5, 1, 14, 13, 7, 14, Vox(0x0E1430)); b.eyes(9, 2, 15, gap: 1, w: 3, h: 4, glow, slant: 1); b.box(3, 9, 3, 15, 10, 15, gold); b.box(6, 11, 6, 12, 13, 12, Vox(0x2A4A8A, 0.1, .crystal)); b.box(5, 14, 5, 13, 15, 13, gold)
            b.tube(F3(11, 14, 9), F3(16, 21, 6), 0.8, 0.8, paper); for k in 0..<6 { b.box(13 + k / 2, 15 + k, 4, 15 + k / 2, 15 + k, 7, paper) }
        }, torso: { b in b.box(3, 0, 8, 6, 12, 8, paper); for y in [2, 4, 6, 8, 10] { b.box(4, y, 8, 5 + y % 3 / 2, y, 8, ink) }; b.speckle(Vox(0x0E1430), 0.1) }, arm: { b, _ in b.box(1, 1, 1, 6, 3, 6, black); b.box(1, 4, 1, 6, 5, 6, gold) }, extra: { q in [q.cape(0.053, 12, 13, ink.dim(0.8), gold, ragged: true)] })
        // Filă Vie: pasăre împăturită din pergament
        do {
            let body = part(.body, 9, 9, 21, 0.045, pivot: F3(4.5, 4.5, 10), joint: F3(0, 0.95, 0)) { b in for z in 0..<21 { let r = z < 13 ? Float(z) * 0.32 : Float(21 - z) * 0.5; b.ball(4.5, 4.5, Float(z) + 0.5, max(0.6, r), max(0.6, r * 0.8), 0.8, z % 4 == 0 ? paper.dim(0.85) : paper) }; b.box(2, 5, 16, 2, 6, 17, seal); b.box(6, 5, 16, 6, 6, 17, seal); for z in [6, 8, 10] { b.box(3, 8, z, 5, 8, z, ink) } }
            let wings = pair(.wingL, .wingR, 15, 1, 13, 0.045, pivot: F3(0, 0.5, 6), joint: F3(1.5, 22, 0)) { b in for x in 0..<15 { b.box(x, 0, x / 2, x, 0, 12 - x / 4, x % 5 == 4 ? paper.dim(0.75) : paper) }; for x in [3, 6, 9] { b.box(x, 0, 6, x, 0, 9, ink) } }
            models["fila"] = Model(parts: [body] + wings, gait: .flyer, height: 1.25)
        }
        // Răsfoitor: o carte deschisă care te citește
        do {
            let book = part(.float, 33, 21, 9, s, pivot: F3(16.5, 0, 4.5), joint: F3(0, 0.62, 0)) { b in
                b.box(0, 0, 1, 32, 19, 3, .leather(0x7A2E3A)); for y in 0..<20 { for x in 0..<33 { let k = abs(Float(x) - 16) / 16, q = 4 + Int(3 * sin(k * 3.1)); if x > 0, x < 32, y > 0, y < 19 { b.box(x, y, 4, x, y, q, paper) } } }
                b.paint(ink) { x, y, z in z >= 4 && y % 3 == 1 && y > 1 && y < 18 && x % 16 > 2 && x % 16 < 14 && hash(x, y) > 0.2 && abs(x - 16) > 1 }; for x in [0, 32] { b.box(x, 0, 1, x, 19, 3, gold) }; b.box(16, 0, 1, 16, 19, 6, gold)
                for x: Float in [8.5, 24.5] { b.ball(x, 11, 6.6, 4, 4, 1.6, black); b.ball(x, 11, 7.2, 2.6, 2.8, 1.6, glow); b.box(Int(x), 10, 8, Int(x), 12, 8, black) }
            }
            let pages = part(.orbit, 35, 7, 35, s, pivot: F3(17.5, 3.5, 17.5), joint: F3(0, 1.0, 0)) { b in for k in 0..<4 { let a = Float(k) * 1.5708 + 0.5, x = Int(17.5 + 14 * cos(a)), z = Int(17.5 + 14 * sin(a)); b.box(x - 1, 0, z - 1, x + 1, 5, z - 1, paper); b.box(x - 1, 3, z - 1, x, 3, z - 1, ink) } }
            let drip = part(.tentacle, 21, 13, 7, s, pivot: F3(10.5, 13, 3.5), joint: F3(0, 0.66, 0)) { b in for (x, l) in [(2, 4), (6, 0), (10, 3), (14, 1), (18, 5)] { b.tube(F3(Float(x), 12, 3.5), F3(Float(x), Float(l), 3.5), 1.2, 0.6, Vox(0x2A3A7A, 0.1, .crystal)) } }
            models["rasfoitor"] = Model(parts: [book, pages, drip], gait: .floaty, height: 1.75)
        }
        // Arhivarul Orb: uriaș legat la ochi, cu un raft întreg în spate și patru brațe
        do {
            let z: Float = 0.08, robe = Vox.cloth(0x274A6E), wood = Vox.bark(0x7A5234), skin = Vox.skin(0xB8C8C0)
            let body = part(.float, 31, 37, 25, z, pivot: F3(15.5, 0, 12), joint: F3(0, 1 * z, 0)) { b in
                for y in 0..<37 { let t = Float(y) / 36, r = 13.5 - 5.5 * t + (y > 28 ? Float(y - 28) * 0.6 : 0); b.ball(15.5, Float(y) + 0.5, 12, r, 0.8, r * 0.8, y % 12 < 2 ? gold : robe.dim(0.82 + 0.01 * Float(y))) }
                b.box(11, 2, 18, 19, 34, 22, nil); for y in 2..<34 { for x in 11...19 { for q in stride(from: 21, to: 10, by: -1) where b[x, y, q] == nil { if b[x, y, q - 1] != nil { b[x, y, q] = paper; break } } } }; b.paint(ink) { x, y, q in q > 14 && x > 12 && x < 18 && y % 4 == 2 && y < 30 && hash(x, y) > 0.25 }; b.ball(15.5, 30, 17, 4, 4, 3, gold); b.ball(15.5, 30, 18.6, 2.4, 2.6, 2.4, glow)
            }
            let shelf = part(.float, 41, 33, 11, z, pivot: F3(20.5, 0, 10), joint: F3(0, 20 * z, -7 * z)) { b in
                b.box(0, 0, 2, 40, 32, 9, wood); b.box(2, 2, 5, 38, 30, 9, Vox.bark(0x3E281C)); for y in [0, 10, 20, 31] { b.box(0, y, 2, 40, min(32, y + 1), 10, wood.dim(1.2)) }; let cs: [UInt32] = [0xB03A3A, 0x3A7A8A, 0xD8A03A, 0x5A3A8A, 0x4A8A4A, 0xE0D0A8]
                for r in 0..<3 { var x = 2; while x < 37 { let w = 1 + Int(hash(x, r) * 2.4), h = 5 + Int(hash(x, r, 4) * 4), c = Vox(cs[Int(hash(x, r, 9) * 6) % 6], 0, .leather); b.box(x, 2 + r * 10, 5, min(38, x + w), 2 + r * 10 + h, 9, c); b.box(x, 4 + r * 10, 9, min(38, x + w), 4 + r * 10, 9, gold); x += w + 2 } }
            }
            let head = part(.head, 21, 25, 21, z, pivot: F3(10.5, 0, 10), joint: F3(0, 38 * z, 2 * z)) { b in
                b.ball(10.5, 8, 10, 7, 8.6, 7, skin); b.box(0, 0, 0, 20, 0, 20, nil); b.box(3, 8, 4, 17, 11, 17, .cloth(0xE8DCC0), keep: { x, _, q in let a = Float(x) - 10, c = Float(q) - 10; return a * a + c * c > 58 }); b.box(6, 9, 16, 8, 10, 17, seal); b.box(12, 9, 16, 14, 10, 17, seal); b.box(9, 5, 16, 11, 8, 19, skin.dim(0.9)); b.box(8, 3, 16, 12, 3, 17, black)
                b.tube(F3(10.5, 2, 15), F3(10.5, -4 + 4, 18), 3, 1, Vox(0xE8E4DC, 0, .fur)); b.box(2, 16, 2, 18, 17, 18, gold); b.box(5, 18, 5, 15, 20, 15, robe); b.ball(10.5, 22.5, 10.5, 2, 2, 2, glow)
            }
            let pages = only(part(.orbit, 57, 17, 57, z, pivot: F3(28.5, 8.5, 28.5), joint: F3(0, 26 * z, 0)) { b in for k in 0..<9 { let a = Float(k) * 0.698, x = Int(28.5 + 25 * cos(a)), q = Int(28.5 + 25 * sin(a)), y = k % 3 * 4; b.box(x - 2, y, q - 1, x + 2, y + 7, q - 1, paper); b.box(x - 1, y + 5, q - 1, x + 1, y + 5, q - 1, ink); b.box(x - 1, y + 3, q - 1, x + 1, y + 3, q - 1, ink) } }, 1)
            let eye = only(part(.head, 17, 13, 5, z, pivot: F3(8.5, 6.5, 0), joint: F3(0, 47.5 * z, 11 * z)) { b in b.ball(8.5, 6.5, 1.5, 8, 5.6, 2.4, black); b.ball(8.5, 6.5, 2.4, 6.4, 4.4, 2, Vox(0xF4FFFA, 0.9)); b.ball(8.5, 6.5, 3.6, 2.6, 3.4, 1.4, glow); b.box(8, 4, 4, 8, 9, 4, black) }, 2)
            func limb(_ j: F3) -> [Part] { pair(.armL, .armR, 11, 29, 13, z, pivot: F3(5.5, 27, 5.5), joint: j) { b in b.tube(F3(5.5, 27, 5.5), F3(5.5, 11, 5.5), 3.4, 3, robe); b.box(1, 9, 1, 9, 11, 9, gold); b.ball(5.5, 6.5, 5.5, 3, 3, 3, skin); for x in [3, 5, 7] { b.tube(F3(Float(x) + 0.5, 5, 6), F3(Float(x) + 0.5, 0, 9), 0.9, 0.6, ink) } } }
            let up = limb(F3(12.5, 36, 0)), low = limb(F3(12, 25, 2)).map { p -> Part in var q = p; q.from = 1; return q }
            models["arhivarul"] = Model(parts: [body, shelf, head, pages, eye] + up + low, gait: .floaty, height: 4.9)
        }
    }

    // MARK: Orologiul Îngropat
    private mutating func clockFolk(_ s: Float, _ black: Vox) {
        let brass = Vox.bronze(0xD8A24A), steel = Vox.metal(0x9AA0B4), dark = Vox.metal(0x4A4658), face = Vox(0xF8F0DC, 0.15), glow = Vox(0x8AD0FF, 1), red = Vox(0xC84A3A, 0, .plain)
        func dial(_ b: inout VoxelBuilder, _ cx: Float, _ cy: Float, _ z: Int, _ r: Float) { // cadran cu ore și limbi
            for y in 0..<b.h { for x in 0..<b.w { let a = Float(x) + 0.5 - cx, c = Float(y) + 0.5 - cy, q = (a * a + c * c).squareRoot(); if q <= r { b[x, y, z] = q > r - 1.2 ? brass : face } } }
            for k in 0..<12 where r > 4 || k % 3 == 0 { let a = Float(k) * 0.5236; b[Int(cx + (r - 2) * cos(a)), Int(cy + (r - 2) * sin(a)), z] = black }
            for k in 0..<Int(r * 0.7) { b[Int(cx), Int(cy) + k, z] = red }; for k in 0..<Int(r * 0.5) { b[Int(cx) + k, Int(cy) + k / 2, z] = black }
        }
        // Titirez: sfârlează cu fața în vârf
        do {
            let top = part(.spin, 23, 21, 23, s, pivot: F3(11.5, 0, 11.5), joint: F3(0, 0.02, 0)) { b in for y in 0..<14 { let t = Float(y) / 13, r = 0.8 + 10 * t * t.squareRoot(); b.ball(11.5, Float(y) + 0.5, 11.5, r, 0.8, r, y % 4 == 3 ? red : y > 11 ? brass : steel) }; for k in 0..<8 { let a = Float(k) * 0.7854; b.tube(F3(11.5 + 7 * cos(a), 13, 11.5 + 7 * sin(a)), F3(11.5 + 11 * cos(a + 0.3), 12, 11.5 + 11 * sin(a + 0.3)), 1.2, 0.6, brass) } }
            let head = part(.head, 15, 15, 15, s, pivot: F3(7.5, 0, 7.5), joint: F3(0, 13 * s, 0)) { b in b.ball(7.5, 5, 7.5, 6, 5.6, 6, brass); b.box(3, 4, 12, 11, 8, 13, black); b.eyes(7, 4, 13, gap: 1, w: 3, h: 4, glow, slant: 1); b.box(7, 10, 7, 7, 13, 7, steel); b.ball(7.5, 13.5, 7.5, 1.4, 1.4, 1.4, red) }
            models["titirez"] = Model(parts: [top, head], gait: .crystal, height: 1.4)
        }
        // Arcaș de Alamă: automat subțire, cu o cheie în spate
        figure("arcar", Look(cloth: brass, trim: dark, skin: steel, leg: steel), size: 0.051, wide: 9, bulk: 3, head: { b in
            b.ball(9.5, 6.5, 9, 5.4, 6.6, 5.6, brass); b.box(4, 6, 13, 14, 8, 15, black); b.box(6, 6, 15, 12, 7, 15, glow); b.box(9, 2, 14, 9, 5, 15, dark); b.box(4, 11, 4, 14, 12, 14, dark, keep: { x, _, z in let a = Float(x) - 9, c = Float(z) - 9; return a * a + c * c > 34 }); b.tube(F3(9.5, 12, 11), F3(9.5, 20, 3), 1.4, 0.7, red); b.box(3, 5, 7, 3, 8, 10, steel); b.box(15, 5, 7, 15, 8, 10, steel)
        }, torso: { b in dial(&b, 4.5, 7.5, 8, 3.6); b.box(0, 11, 0, 8, 12, 8, dark) }, arm: { b, _ in b.ball(3.5, 10, 3.5, 3, 2.2, 3, steel) }, extra: { q in [q.part(.orbit, 11, 11, 3, 0.051, pivot: F3(5.5, 5.5, 0), joint: F3(0, 0.62, -0.3)) { b in b.box(5, 5, 0, 5, 5, 2, dark) }, q.part(.body, 13, 11, 7, 0.051, pivot: F3(6.5, 5.5, 7), joint: F3(0, 0.68, -4 * 0.051)) { b in b.box(6, 5, 2, 6, 5, 6, dark); for m: Float in [-1, 1] { b.ball(6.5 + m * 3.4, 5.5, 1.5, 3, 3.6, 1, brass); b.ball(6.5 + m * 3.4, 5.5, 1.5, 1.4, 2, 1.4, nil) } }] })
        // Minutar: păianjen de ceas, cu cadranul în spate și acele drept clești
        do {
            let body = part(.body, 19, 13, 21, s, pivot: F3(9.5, 0, 10), joint: F3(0, 5 * s, 0)) { b in
                b.ball(9.5, 4, 8.5, 8.4, 4.6, 8, dark); for z in 0..<21 { for x in 0..<19 { let a = Float(x) + 0.5 - 9.5, c = Float(z) + 0.5 - 8.5, q = (a * a + c * c).squareRoot(); if q < 7.2 { b[x, 8, z] = q > 6 ? brass : face } } }; for k in 0..<12 { let a = Float(k) * 0.5236; b[Int(9.5 + 5 * cos(a)), 8, Int(8.5 + 5 * sin(a))] = black }; b.box(9, 9, 8, 9, 9, 12, red); b.box(9, 9, 8, 12, 9, 8, black); b.ball(9.5, 9.4, 8.5, 1.2, 1.2, 1.2, brass)
                b.ball(9.5, 4, 17, 3.8, 3.4, 3.2, brass); b.box(7, 4, 19, 8, 5, 20, glow); b.box(11, 4, 19, 12, 5, 20, glow)
            }
            let arms = pair(.armL, .armR, 5, 5, 13, s, pivot: F3(2.5, 2.5, 1), joint: F3(4, 8, 8)) { b in b.tube(F3(2.5, 2.5, 1), F3(2.5, 2.5, 6), 1, 1, dark); b.tube(F3(2.5, 2.5, 6), F3(2.5, 1.5, 12), 1.4, 0.5, red) }
            let legs = pair(.legL, .legR, 10, 9, 19, s, pivot: F3(1, 6, 9), joint: F3(6, 7, 0)) { b in for z in [1, 6, 11, 16] { b.tube(F3(1, 5, 9), F3(5, 8, Float(z)), 0.8, 0.8, steel); b.tube(F3(5, 8, Float(z)), F3(8.5, 0, Float(z) + (Float(z) - 9) * 0.2), 0.8, 0.5, brass) } }
            models["minutar"] = Model(parts: [body] + arms + legs, gait: .crawler, height: 0.95)
        }
        // Pendular: dulap de ceas cu picioare și un disc de alamă care bate în piept
        do {
            let z: Float = 0.062, wood = Vox.bark(0x6A4030), lit = Vox.bark(0x8E5A3E)
            let body = part(.body, 23, 33, 17, z, pivot: F3(11.5, 0, 8.5), joint: F3(0, 6 * z, 0)) { b in
                b.box(3, 0, 2, 19, 21, 13, wood); b.box(1, 0, 1, 21, 2, 15, lit); b.box(1, 20, 1, 21, 22, 15, lit); b.box(6, 4, 13, 16, 18, 14, black); b.box(5, 3, 14, 17, 4, 14, brass); b.box(5, 18, 14, 17, 19, 14, brass); b.box(5, 4, 14, 5, 18, 14, brass); b.box(17, 4, 14, 17, 18, 14, brass)
                b.ball(11.5, 26.5, 8, 8.4, 6.6, 6, lit); dial(&b, 11.5, 26.5, 14, 6); b.box(8, 27, 15, 9, 28, 15, glow); b.box(13, 27, 15, 14, 28, 15, glow); b.box(10, 32, 7, 12, 32, 9, brass)
            }
            let bob = part(.wingL, 9, 15, 3, z, pivot: F3(4.5, 14, 0), joint: F3(0, 23 * z, 6.4 * z)) { b in b.box(4, 4, 1, 4, 14, 1, steel); b.ball(4.5, 3.5, 1.5, 3.4, 3.4, 1.4, .bronze(0xFFD070)) }
            let arms = pair(.armL, .armR, 13, 27, 13, z, pivot: F3(6.5, 24, 6.5), joint: F3(15.4, 26, 0)) { b in b.ball(6.5, 23, 6.5, 5, 3.6, 5, brass); b.tube(F3(6.5, 22, 6.5), F3(6.5, 10, 6.5), 2.4, 2.4, steel); b.box(1, 0, 1, 11, 9, 11, dark); b.box(0, 4, 0, 12, 5, 12, brass) }
            let legs = pair(.legL, .legR, 9, 7, 10, z, pivot: F3(4.5, 7, 4.5), joint: F3(5, 7, 0)) { b in b.box(1, 1, 1, 7, 6, 7, dark); b.box(0, 0, 0, 8, 1, 9, brass) }
            models["pendular"] = Model(parts: [body, bob] + arms + legs, gait: .biped, height: 2.45)
        }
        // Ceasornicăreasa: rochie de roți dințate, cadran drept aureolă și două limbi drept lame
        do {
            let z: Float = 0.08, plum = Vox.cloth(0x5A2A4E), pale = Vox(0xF4E8DA, 0, .skin)
            let gown = part(.float, 37, 31, 37, z, pivot: F3(18.5, 0, 18.5), joint: .zero) { b in
                for y in 0..<31 { let t = Float(y) / 30, r = 17 - 11 * t.squareRoot(); b.ball(18.5, Float(y) + 0.5, 18.5, r, 0.8, r, y % 10 < 2 ? brass : plum.dim(0.85 + 0.01 * Float(y))) }
                for (y, r, n) in [(1, 17.4, 24), (11, 11.6, 16), (21, 8.6, 12)] as [(Int, Float, Int)] { for k in 0..<n where k % 2 == 0 { let a = Float(k) / Float(n) * 6.2832; b.ball(18.5 + r * cos(a), Float(y) + 1, 18.5 + r * sin(a), 1.5, 1.4, 1.5, .bronze(0xF6C870)) } }
                b.box(17, 2, 26, 20, 28, 36, nil); for y in 2..<28 { for x in 17...19 { for q in stride(from: 36, to: 18, by: -1) where b[x, y, q] == nil { if b[x, y, q - 1] != nil { b[x, y, q] = y % 4 < 2 ? face : dark; break } } } }
            }
            let torso = part(.float, 21, 17, 13, z, pivot: F3(10.5, 0, 6), joint: F3(0, 29 * z, 0)) { b in b.ball(10.5, 7, 6, 5, 9, 4.6, plum.dim(1.3)); b.box(3, 11, 2, 17, 14, 10, brass); b.ball(10.5, 8, 10.4, 3.4, 3.6, 1.6, brass); b.ball(10.5, 8, 11.4, 2, 2.2, 1.4, glow) }
            let head = part(.head, 19, 25, 19, z, pivot: F3(9.5, 0, 9), joint: F3(0, 44 * z, 1 * z)) { b in
                b.ball(9.5, 6.5, 9, 5, 6.4, 5, pale); b.box(6, 7, 13, 8, 8, 14, black); b.box(11, 7, 13, 13, 8, 14, black); b.box(6, 7, 14, 7, 7, 14, glow); b.box(12, 7, 14, 13, 7, 14, glow); b.box(8, 3, 13, 11, 3, 14, red); b.ball(13, 7.5, 13.6, 2.6, 2.6, 1.4, brass); b.ball(13, 7.5, 14.4, 1.4, 1.4, 1, glow)
                b.ball(9.5, 12, 7.5, 6, 4.4, 5.6, steel); b.ball(9.5, 17, 6.5, 4, 4.6, 4, steel.dim(1.15)); b.box(8, 20, 6, 10, 23, 7, brass); b.tube(F3(4, 11, 5), F3(1, 17, 3), 1, 0.6, brass); b.tube(F3(15, 11, 5), F3(18, 17, 3), 1, 0.6, brass)
            }
            let halo = part(.still, 43, 43, 3, z, pivot: F3(21.5, 21.5, 1.5), joint: F3(0, 46 * z, -7 * z)) { b in
                for y in 0..<43 { for x in 0..<43 { let a = Float(x) - 21, c = Float(y) - 21, r = (a * a + c * c).squareRoot(); if r < 21, r > 17.5 { b.box(x, y, 0, x, y, 2, r > 20 || r < 18.6 ? brass : dark) } else if r <= 17.5, r > 16 { b[x, y, 1] = brass } } }
                for k in 0..<12 { let a = Float(k) * 0.5236; b.ball(21.5 + 19.2 * cos(a), 21.5 + 19.2 * sin(a), 2, k % 3 == 0 ? 2.2 : 1.2, k % 3 == 0 ? 2.2 : 1.2, 1.4, k % 3 == 0 ? glow : face) }
            }
            let hour = part(.spin, 9, 3, 39, z, pivot: F3(4.5, 1.5, 19.5), joint: F3(0, 15 * z, 0)) { b in for q in 0..<39 { let t = abs(Float(q) - 19) / 19, r = 1 + 2.4 * (1 - t); if q < 12 || q > 26 { b.ball(4.5, 1.5, Float(q) + 0.5, r, 1, 0.8, q < 4 || q > 34 ? glow : steel) } } }
            let more = only(part(.spin, 53, 3, 53, z, pivot: F3(26.5, 1.5, 26.5), joint: F3(0, 25 * z, 0)) { b in for k in 0..<4 { let a = Float(k) * 1.5708 + 0.785; b.tube(F3(26.5 + 14 * cos(a), 1.5, 26.5 + 14 * sin(a)), F3(26.5 + 25 * cos(a), 1.5, 26.5 + 25 * sin(a)), 1.6, 0.6, k % 2 == 0 ? glow : brass) } }, 1)
            let arms = pair(.armL, .armR, 9, 33, 9, z, pivot: F3(4.5, 31, 4.5), joint: F3(9, 42, 0)) { b in b.ball(4.5, 30, 4.5, 3.6, 2.6, 3.6, brass); b.tube(F3(4.5, 30, 4.5), F3(4.5, 17, 4.5), 1.8, 1.4, pale); b.box(2, 15, 2, 6, 17, 6, brass); b.tube(F3(4.5, 15, 4.5), F3(4.5, 1, 4.5), 1.8, 0.6, steel); b.box(4, 0, 4, 4, 5, 4, glow) }
            models["ceasornicareasa"] = Model(parts: [gown, torso, head, halo, hour, more] + arms, gait: .floaty, height: 5.2)
        }
    }

    // MARK: Inima Stinsă
    private mutating func heartFolk(_ s: Float, _ black: Vox, _ tooth: Vox) {
        let ash = Vox(0x8A848E, 0, .plain), char = Vox(0x2C262E, 0, .leather), cold = Vox(0xF2F6FF, 1), blood = Vox(0xFF3A4E, 1), bone = Vox(0xD8D0CC)
        // Stins: un luptător care a uitat ce apăra; flacăra lui arde albă și rece
        figure("stins", Look(cloth: char, trim: ash, skin: ash.dim(0.8), leg: char), size: 0.053, wide: 10, legs: false, bulk: 3, head: { b in
            b.ball(9.5, 7, 9, 5.6, 7, 5.8, ash); b.ball(9.5, 6.5, 14, 4, 5, 2.6, black); b.box(6, 6, 13, 7, 8, 14, cold); b.box(12, 6, 13, 13, 8, 14, cold); b.box(8, 2, 13, 11, 3, 14, cold.dim(0.6)); b.box(3, 9, 4, 15, 11, 14, .metal(0x5E5A66), keep: { x, _, z in let a = Float(x) - 9, c = Float(z) - 9; return a * a + c * c > 38 })
            for (x, h) in [(9.5, 21), (6.5, 17), (12.5, 17)] as [(Float, Float)] { b.tube(F3(x, 12, 9), F3(x + 0.8, h, 6), 1.9, 0.5, cold) }
        }, torso: { b in b.box(3, 4, 8, 6, 10, 8, black); b.box(4, 5, 8, 5, 9, 8, cold); b.speckle(ash, 0.16); b.box(0, 11, 0, 9, 12, 8, .metal(0x5E5A66)) }, arm: { b, _ in b.box(1, 1, 1, 5, 3, 5, black); for x in [2, 4] { b.tube(F3(Float(x), 1, 4), F3(Float(x), 0, 7), 0.6, 0.5, cold) } }, extra: { q in [q.cape(0.053, 12, 14, char, ash, ragged: true)] })
        // Cenușar: fiară din coaste, cu un jar care încă bate între ele
        do {
            let z: Float = 0.054
            let body = part(.body, 21, 21, 29, z, pivot: F3(10.5, 0, 14), joint: F3(0, 5 * z, 0)) { b in
                b.ball(10.5, 8, 13, 5.4, 5, 9, blood); for q in [5, 8, 11, 14, 17] { for k in 0..<22 { let a = Float(k) * 0.2856; b.ball(10.5 + 7.6 * cos(a), 8.5 + 7 * sin(a), Float(q), 1.1, 1.1, 0.9, bone) } }; b.tube(F3(10.5, 15.5, 2), F3(10.5, 16, 20), 1.8, 2, ash); b.ball(10.5, 11, 20, 7, 6.6, 4, char); b.ball(10.5, 9, 24, 4.6, 5, 4.6, ash); b.box(7, 5, 25, 13, 7, 28, black); for x in [7, 9, 11, 13] { b[x, 7, 28] = tooth; b[x, 5, 28] = tooth }
                b.box(7, 10, 27, 8, 11, 28, blood); b.box(12, 10, 27, 13, 11, 28, blood); for (q, h) in [(6, 20), (11, 21), (16, 21)] { b.tube(F3(10.5, 15, Float(q)), F3(10.5, Float(h), Float(q) - 3), 1.6, 0.6, char) }; for m: Float in [-1, 1] { b.tube(F3(10.5 + m * 4, 13, 23), F3(10.5 + m * 8, 18, 26), 1.4, 0.6, bone) }
            }
            let fore = pair(.armL, .armR, 9, 12, 11, z, pivot: F3(4.5, 10, 4.5), joint: F3(7.4, 12, 6)) { b in b.tube(F3(4.5, 10, 4.5), F3(4.5, 2, 5), 2.6, 1.8, char); b.box(2, 0, 3, 6, 1, 8, ash); for x in [2, 4, 6] { b.box(x, 0, 9, x, 0, 10, bone) } }
            let hind = pair(.legL, .legR, 7, 10, 8, z, pivot: F3(3.5, 9, 3.5), joint: F3(6, 9, -8)) { b in b.tube(F3(3.5, 8, 3.5), F3(3.5, 2, 3), 2.8, 1.8, char); b.box(1, 0, 1, 5, 1, 6, ash) }
            models["cenusar"] = Model(parts: [body] + fore + hind, gait: .crawler, height: 1.35)
        }
        // Purtător de Beznă: cavaler masiv cu un felinar care înghite lumina
        figure("purtator", Look(cloth: .metal(0x423C4A), trim: Vox(0x8A2434, 0.2), skin: .metal(0x5E5866), leg: .metal(0x35303C)), size: 0.068, wide: 17, bulk: 8, head: { b in
            b.ball(9.5, 6.5, 9, 6.6, 7.4, 6.6, .metal(0x5E5866)); b.box(4, 4, 13, 14, 9, 15, black); b.box(5, 6, 15, 8, 7, 15, blood); b.box(11, 6, 15, 14, 7, 15, blood); b.box(9, 1, 14, 10, 12, 16, .metal(0x7E7888)); for m: Float in [-1, 1] { b.tube(F3(9.5 + m * 5, 11, 8), F3(9.5 + m * 9, 20, 6), 1.8, 0.6, Vox(0x1E1A22)) }
        }, torso: { b in b.box(4, 3, 8, 12, 11, 8, Vox(0x1E1A22)); b.box(6, 4, 8, 10, 10, 8, blood.dim(0.55)); b.box(7, 5, 8, 9, 9, 8, blood); for x in [5, 8, 11] { b.box(x, 3, 8, x, 11, 8, .metal(0x7E7888)) } }, arm: { b, _ in b.ball(6, 10, 6, 5.8, 3.4, 5.8, .metal(0x6E6878)); b.tube(F3(6, 11, 6), F3(6, 13, 6), 1.6, 0.6, Vox(0x8A2434, 0.2)); b.box(1, 0, 1, 10, 3, 10, .metal(0x423C4A)) }, extra: { q in
            [q.cape(0.068, 19, 16, .cloth(0x2A1A26), Vox(0x8A2434, 0.2), ragged: true), q.part(.orbit, 35, 9, 35, 0.055, pivot: F3(17.5, 4.5, 17.5), joint: F3(0, 0.95, 0)) { b in for k in 0..<3 { let a = Float(k) * 2.0944, x = 17.5 + 15 * cos(a), z = 17.5 + 15 * sin(a); b.ball(x, 4.5, z, 1.9, 2.6, 1.9, Vox(0x1E1A22)); b.ball(x, 4.5, z, 1, 3.4, 1, blood) } }]
        })
        // Cel Dintâi Jar: vatra dintâi, ridicată în picioare. Doarme, apoi se aprinde fază cu fază
        do {
            let z: Float = 0.088, rock = Vox(0x6E6670, 0, .plain), pale = Vox(0x9A92A0, 0, .plain), gold = Vox.bronze(0xE8B050), fire = Vox(0xFF6A1E, 1), core = Vox(0xFFE08A, 1)
            let body = part(.body, 37, 31, 27, z, pivot: F3(18.5, 0, 13), joint: F3(0, 9 * z, 0)) { b in
                b.ball(18.5, 12, 13, 16, 14, 12, rock); b.box(0, 0, 0, 36, 1, 26, nil); b.paint(pale) { x, y, q in hash(x / 4, y / 3, q / 4) > 0.6 }; b.ball(18.5, 13, 24, 9.4, 9, 6, gold); b.ball(18.5, 13, 25, 7.6, 7.2, 6, black); b.ball(18.5, 12, 21.5, 5.6, 5.4, 3, Vox(0x8A2A3A, 0.6))
                for (x, y) in [(9, 13), (28, 13), (18, 22), (12, 20), (25, 20), (12, 6), (25, 6)] { b.box(x - 1, y - 1, 23, x + 1, y + 1, 25, .bronze(0xFFD880)) }; b.box(6, 24, 4, 31, 28, 22, pale); b.box(5, 25, 6, 32, 26, 20, gold)
            }
            let head = part(.head, 25, 21, 21, z, pivot: F3(12.5, 0, 10), joint: F3(0, 36 * z, 4 * z)) { b in
                b.ball(12.5, 7, 9, 8, 7.4, 7.6, rock); b.box(5, 7, 12, 20, 10, 18, pale); b.box(6, 3, 14, 19, 6, 17, black); b.box(7, 4, 16, 10, 5, 17, blood); b.box(15, 4, 16, 18, 5, 17, blood); b.box(8, 0, 13, 17, 2, 17, pale); for k in 0..<5 { let x = 4.5 + Float(k) * 4; b.tube(F3(x, 11, 9), F3(x + (x - 12.5) * 0.25, k == 2 ? 20 : 17, 7), 2, 0.9, k % 2 == 0 ? pale : gold) }
            }
            let ember = only(part(.body, 21, 21, 7, z, pivot: F3(10.5, 10.5, 3), joint: F3(0, 22 * z, 11 * z)) { b in b.ball(10.5, 10, 3, 6.8, 6.4, 3, fire); b.ball(10.5, 9.4, 4, 4.4, 4.4, 2.8, core) }, 1)
            let cracks = only(part(.body, 39, 31, 29, z, pivot: F3(19.5, 0, 14), joint: F3(0, 9 * z, 0)) { b in for (a0, y0, a1, y1) in [(0.3, 24, 0.0, 12), (0.0, 12, 0.5, 4), (2.8, 24, 3.1, 11), (3.1, 11, 2.6, 4), (1.0, 26, 0.9, 21), (2.1, 26, 2.2, 21), (4.2, 22, 4.6, 8), (5.4, 22, 5.0, 8)] as [(Float, Float, Float, Float)] { for k in 0...14 { let t = Float(k) / 14, a = mix(a0, a1, t) + 0.1 * sin(Float(k) * 2.4), y = mix(y0, y1, t), e = max(0.2, 1 - ((y - 12) / 14) * ((y - 12) / 14)).squareRoot(); b.ball(19.5 + 16.4 * e * cos(a), y, 14 + 12.4 * e * sin(a), 1.2, 1.2, 1.2, fire) } } }, 1)
            let crown = only(part(.head, 33, 25, 21, z, pivot: F3(16.5, 0, 10), joint: F3(0, 50 * z, 2 * z)) { b in for (x, h, r) in [(16.5, 24, 4), (10, 18, 3), (23, 18, 3), (4.5, 12, 2.2), (28.5, 12, 2.2)] as [(Float, Float, Float)] { b.tube(F3(x, 1, 9), F3(x + 0.8, h, 7), r, 0.6, fire); b.tube(F3(x, 1, 11), F3(x, h * 0.66, 10), r * 0.6, 0.6, core) } }, 2)
            let suns = only(part(.orbit, 61, 13, 61, z, pivot: F3(30.5, 6.5, 30.5), joint: F3(0, 26 * z, 0)) { b in for k in 0..<5 { let a = Float(k) * 1.2566, x = 30.5 + 27 * cos(a), q = 30.5 + 27 * sin(a); b.ball(x, 6.5, q, 3.2, 3.2, 3.2, fire); b.ball(x, 6.5, q, 1.6, 5.6, 1.6, core) } }, 3)
            let arms = pair(.armL, .armR, 17, 35, 17, z, pivot: F3(8.5, 31, 8.5), joint: F3(20.5, 34, 0)) { b in b.ball(8.5, 29, 8.5, 8, 5.6, 8, pale); b.box(1, 27, 1, 15, 28, 15, gold, keep: { x, _, q in let a = Float(x) - 8, c = Float(q) - 8; return a * a + c * c > 60 }); b.tube(F3(8.5, 25, 8.5), F3(8.5, 13, 8.5), 4.4, 5, rock); b.ball(8.5, 6.5, 8.5, 7.4, 6.4, 7.4, rock); b.box(1, 10, 1, 15, 11, 15, gold, keep: { x, _, q in let a = Float(x) - 8, c = Float(q) - 8; return a * a + c * c > 40 }); for x in [3, 7, 11] { b.box(x, 1, 13, x + 2, 5, 16, pale) } }
            let legs = pair(.legL, .legR, 13, 12, 15, z, pivot: F3(6.5, 12, 6.5), joint: F3(9, 12, 0)) { b in b.box(2, 4, 2, 10, 11, 10, rock); b.box(0, 0, 0, 12, 4, 13, pale); b.box(1, 5, 1, 11, 6, 11, gold) }
            models["dintaiul"] = Model(parts: [body, head, ember, cracks, crown, suns] + arms + legs, gait: .biped, height: 5.0)
        }
    }

    // MARK: Piese de decor și mecanici
    private mutating func depthPieces() {
        let ice = Vox(0xC4ECFC, 0.1, .crystal), deep = Vox(0x5AA0D4, 0.04, .crystal)
        single("d_gheata", 24, 34, 24, 0.082, pivot: F3(12, 1, 12)) { b in for (x, z, dx, dz, h, r, k) in [(12, 12, 0.02, 0, 32, 4, 0), (7, 13, -0.2, 0.06, 23, 3, 1), (16, 9, 0.24, -0.1, 20, 2.8, 0), (13, 17, 0.06, 0.24, 15, 2.4, 1), (6, 7, -0.16, -0.2, 13, 2, 0)] as [(Float, Float, Float, Float, Float, Float, Int)] { b.tube(F3(x, 0, z), F3(x + dx * h, h, z + dz * h), r, 0.6, k == 0 ? ice : deep) } }
        single("d_fagure", 23, 29, 7, 0.085, pivot: F3(11.5, 0, 3.5)) { b in
            for y in 0..<29 { for x in 0..<23 { let row = y / 5, cx = Float((x + (row % 2) * 3) / 6 * 6 + 3 - (row % 2) * 3), cy = Float(row * 5 + 2), a = abs(Float(x) - cx), c = abs(Float(y) - cy), edge = max(a * 0.9 + c * 0.55, c * 1.1); let k = abs(Float(x) - 11) / 11, t = Float(y) / 28; if k < 0.55 + 0.45 * sin(t * 2.6 + 0.35) { b.box(x, y, 1, x, y, 5, Vox(0xD8922A, 0.05, .bark)); if edge < 1.9 { let full = hash(Int(cx), row, 4) > 0.35; b.box(x, y, 5, x, y, 6, nil); b.box(x, y, 0, x, y, 1, nil); b[x, y, 4] = full ? Vox(0xFFB42A, 0.85) : Vox(0x5A3414); b[x, y, 2] = b[x, y, 4] } } } }
        }
        single("d_carte", 21, 6, 15, 0.075, pivot: F3(10.5, 1, 7.5)) { b in b.box(0, 0, 0, 20, 0, 14, .leather(0x3A6A8A)); for x in 0..<21 { let h = 1 + Int(3 * sin(abs(Float(x) - 10) / 10 * 3.1)); b.box(x, 1, 1, x, h, 13, Vox(0xF4E8C8, 0.12)) }; b.paint(Vox(0x2A3A7A)) { x, y, z in y > 0 && z % 3 == 1 && abs(x - 10) > 2 && hash(x, z) > 0.25 && x > 1 && x < 19 }; b.box(10, 1, 0, 10, 2, 14, .bronze()) }
        single("d_cadran", 37, 37, 5, 0.075, pivot: F3(18.5, 18.5, 2.5)) { b in
            for y in 0..<37 { for x in 0..<37 { let a = Float(x) - 18, c = Float(y) - 18, r = (a * a + c * c).squareRoot(); if r < 18.4 { if r > 15.6 { b.box(x, y, 0, x, y, 4, .bronze(0xC8923E)) } else { b.box(x, y, 1, x, y, 3, hash(x / 5, y / 5, 3) > 0.85 ? Vox(0x3A3444) : Vox(0xD8CCB4, 0.06)) } } } }
            for k in 0..<12 { let a = Float(k) * 0.5236, r: Float = 13; b.ball(18.5 + r * cos(a), 18.5 + r * sin(a), 4, k % 3 == 0 ? 1.6 : 0.9, k % 3 == 0 ? 1.6 : 0.9, 0.8, Vox(0x2A2434)) }; b.tube(F3(18.5, 18.5, 4), F3(18.5 + 8, 18.5 + 7, 4), 1, 0.6, Vox(0x2A2434)); b.tube(F3(18.5, 18.5, 4), F3(18.5 - 4, 18.5 + 11, 4), 0.8, 0.6, Vox(0xC84A3A)); b.ball(18.5, 18.5, 4, 1.6, 1.6, 1, .bronze(0xFFD070))
        }
        // coastă uriașă, cu un fir de jar stins în ea
        single("d_coasta", 13, 44, 30, 0.09, pivot: F3(6.5, 0, 26)) { b in for k in 0..<60 { let t = Float(k) / 59, a = t * 2.1, r = 3.4 - 2.2 * t; b.ball(6.5, 42 * sin(a * 0.8), 26 - 24 * (1 - cos(a)) * 0.68, r, r, r, k % 9 == 0 ? Vox(0x8A848E, 0, .plain) : Vox(0xC8BEBC, 0, .plain)) }; b.paint(Vox(0xE03A4A, 0.85)) { x, y, z in x == 6 && hash(y / 3, z / 3) > 0.62 } }
        // bășică de spori
        single("d_basica", 15, 11, 15, 0.055, pivot: F3(7.5, 0, 7.5)) { b in b.ball(7.5, 3.5, 7.5, 7, 6.4, 7, Vox(0x9A5AB4, 0.1, .leather)); b.box(0, 0, 0, 14, 0, 14, nil); b.speckle(Vox(0xF08AE0, 0.8), 0.08); b.ball(7.5, 10, 7.5, 2.4, 1.6, 2.4, Vox(0xF8D0F0, 0.6)); b.ball(7.5, 10.4, 7.5, 1.3, 1.6, 1.3, Vox(0x3A1A44)) }
        // grătar cu foc dedesubt
        single("d_gura", 21, 4, 21, 0.055, pivot: F3(10.5, 0, 10.5)) { b in b.box(0, 0, 0, 20, 2, 20, .metal(0x4A4450)); b.box(3, 1, 3, 17, 2, 17, nil); b.box(3, 0, 3, 17, 0, 17, Vox(0xFF5A14, 1)); for k in [5, 9, 13] { b.box(k, 1, 3, k + 1, 2, 17, .metal(0x6A6270)) }; b.box(3, 1, 9, 17, 2, 10, .metal(0x6A6270)); for (x, z) in [(1, 1), (19, 1), (1, 19), (19, 19)] { b[x, 3, z] = .bronze() } }
        // glifă încastrată
        single("d_glifa", 17, 3, 17, 0.055, pivot: F3(8.5, 0, 8.5)) { b in b.plate(8.5, 8.5, 0, 8.4, Vox(0x4A4278)); b.plate(8.5, 8.5, 1, 7.6, Vox(0x5A5090)); b.paint(Vox(0x9AB4FF, 1)) { x, y, z in y == 1 && (abs(x - 8) + abs(z - 8) == 5 || (x == 8 && abs(z - 8) < 3) || (z == 8 && abs(x - 8) < 3)) }; b.ball(8.5, 1.6, 8.5, 1.4, 1.4, 1.4, Vox(0xE0E8FF, 1)) }
        // limba de ceas: lungime 1 pe axa x, se întinde după nevoie
        single("d_limba", 32, 3, 9, 1 / 32, pivot: F3(0, 1.5, 4.5)) { b in for x in 0..<32 { let t = Float(x) / 31, r = x < 4 ? 2 : t < 0.7 ? 1.4 + 2 * t : (1 - t) / 0.3 * 3.6 + 0.4; b.box(x, 0, Int(4.5 - r), x, 2, Int(4.4 + r), x % 8 == 7 ? .bronze(0xF6C870) : .bronze(0xC8923E)) }; b.paint(Vox(0x9AE0FF, 0.9)) { _, y, z in y == 2 && z == 4 } }
        single("d_butuc", 17, 13, 17, 0.055, pivot: F3(8.5, 0, 8.5)) { b in b.plate(8.5, 8.5, 0, 8.4, .bronze(0x8A6A3A)); b.plate(8.5, 8.5, 1, 7.4, .metal(0x4A4658)); for y in 2..<10 { b.plate(8.5, 8.5, y, 3.4, y % 4 == 1 ? .bronze(0xF6C870) : .metal(0x7A7488)) }; b.ball(8.5, 11, 8.5, 2.6, 2, 2.6, Vox(0x9AE0FF, 1)) }
        single("capcana", 13, 5, 13, 0.045, pivot: F3(6.5, 0, 6.5)) { b in b.plate(6.5, 6.5, 0, 6.2, .metal(0x4A4658)); b.plate(6.5, 6.5, 1, 4.6, .bronze(0xD8A24A)); b.ball(6.5, 2, 6.5, 2, 2, 2, Vox(0x8AD0FF, 1)); for k in 0..<6 { let a = Float(k) * 1.0472; b.tube(F3(6.5 + 4.4 * cos(a), 1, 6.5 + 4.4 * sin(a)), F3(6.5 + 6 * cos(a), 4, 6.5 + 6 * sin(a)), 0.7, 0.5, .metal(0xC8C4D4)) } }
        single("carlig", 9, 9, 13, 0.05, pivot: F3(4.5, 4.5, 6.5)) { b in b.tube(F3(4.5, 4.5, 0), F3(4.5, 4.5, 8), 1, 1.4, .metal(0x8A92B0)); for k in 0..<3 { let a = Float(k) * 2.094; b.tube(F3(4.5, 4.5, 9), F3(4.5 + 3.6 * cos(a), 4.5 + 3.6 * sin(a), 8), 0.9, 0.5, Vox(0x3A4A9A, 0.3)); b.tube(F3(4.5 + 3.6 * cos(a), 4.5 + 3.6 * sin(a), 8), F3(4.5 + 3 * cos(a), 4.5 + 3 * sin(a), 4), 0.7, 0.5, .metal(0xD0D8F0)) } }
    }
}
