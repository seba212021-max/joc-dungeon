import Foundation

/// Paleta unui personaj: haina, garnitura, pielea, pantalonii.
struct Look { var cloth: Vox, trim: Vox, skin: Vox, leg: Vox }

extension VoxelBuilder {
    /// Segment gros între două puncte.
    mutating func tube(_ a: F3, _ b: F3, _ r0: Float, _ r1: Float, _ c: Vox) {
        let n = max(1, Int(length(b - a) * 1.5))
        for k in 0...n { let t = Float(k) / Float(n), p = mix(a, b, t), r = max(0.55, mix(r0, r1, t)); ball(p.x, p.y, p.z, r, r, r, c) }
    }
    /// Disc orizontal plin.
    mutating func plate(_ cx: Float, _ cz: Float, _ y: Int, _ r: Float, _ c: Vox?) { for z in 0..<d { for x in 0..<w { let a = Float(x) + 0.5 - cx, b = Float(z) + 0.5 - cz; if a * a + b * b <= r * r { self[x, y, z] = c } } } }
    /// Umbrire verticală: culori alternate pe rânduri, ca materialul să pară lucrat.
    mutating func shadeRows(_ from: Int, _ to: Int, _ k: Float, where f: (Vox) -> Bool = { _ in true }) { for y in from...max(from, to) { for z in 0..<d { for x in 0..<w { if let c = self[x, y, z], f(c) { self[x, y, z] = c.dim(k) } } } } }
    /// Doi ochi luminoși, cu sprâncene care le dau expresie. `slant` > 0 = furios.
    mutating func eyes(_ cx: Int, _ y: Int, _ z: Int, gap: Int, w ew: Int = 2, h eh: Int = 3, _ c: Vox, slant: Int = 0, pupil: Vox? = nil) {
        for s in [-1, 1] { for i in 0..<ew { let x = cx + (s < 0 ? -gap - i : gap + i - 1), cut = slant > 0 ? (i == 0 ? slant : 0) : slant < 0 ? (i == ew - 1 ? -slant : 0) : 0
            for j in 0..<(eh - min(eh - 1, cut)) { self[x, y + j, z] = c }
            if let p = pupil, i == 0 { self[x, y + eh / 2, z] = p } } }
    }
}
extension Vox { func dim(_ k: Float) -> Vox { func q(_ s: UInt32) -> UInt32 { UInt32(min(255, Float((c >> s) & 255) * k)) << s }; return Vox(q(16) | q(8) | q(0), e, m) } }

extension ModelLibrary {
    /// Umanoid cu voxeli fini. `s` = latura unui voxel; toate măsurile sunt în voxeli.
    mutating func figure(_ id: String, _ l: Look, size s: Float = 0.05, wide: Int = 12, legs hasLegs: Bool = true, bulk: Int = 5,
                         head: (inout VoxelBuilder) -> Void, torso: (inout VoxelBuilder) -> Void = { _ in }, arm: (inout VoxelBuilder, Bool) -> Void = { _, _ in }, leg: (inout VoxelBuilder) -> Void = { _ in },
                         extra: (inout ModelLibrary) -> [Part] = { _ in [] }) {
        let w = Float(wide), lx: Float = max(2.6, w * 0.24)
        var parts: [Part] = []
        parts.append(part(.body, wide, 13, 9, s, pivot: F3(w / 2, 0, 4.5), joint: F3(0, 6 * s, 0)) { b in
            for y in 0..<13 { let r: Float = y < 2 ? 0.5 : y > 10 ? 0.7 : 0.2; b.box(0, y, 0, wide - 1, y, 8, l.cloth); if r > 0.1 { for (x, z) in [(0, 0), (0, 8), (wide - 1, 0), (wide - 1, 8)] { b[x, y, z] = nil } } }
            b.shadeRows(0, 2, 0.8); b.box(0, 3, 0, wide - 1, 4, 8, l.trim); for (x, z) in [(0, 0), (0, 8), (wide - 1, 0), (wide - 1, 8)] { b[x, 3, z] = nil; b[x, 4, z] = nil }
            torso(&b)
        })
        parts.append(part(.head, 19, 22, 19, s, pivot: F3(9.5, 0, 9.5), joint: F3(0, 17 * s, 0), head))
        for r in [Role.armL, .armR] {
            let a = Float(bulk), left = r == .armL
            parts.append(part(r, bulk + 4, 13, bulk + 4, s, pivot: F3(a / 2 + 2, 10, a / 2 + 2), joint: F3((left ? 1 : -1) * (w / 2 + a * 0.32) * s, 16.4 * s, 0)) { b in
                b.box(2, 1, 2, bulk + 1, 10, bulk + 1, l.cloth); b.box(2, 1, 2, bulk + 1, 3, bulk + 1, l.skin); b.box(2, 4, 2, bulk + 1, 4, bulk + 1, l.trim); b.shadeRows(5, 6, 0.85)
                arm(&b, left)
            })
        }
        if hasLegs { for r in [Role.legL, .legR] { parts.append(part(r, 5, 7, 7, s, pivot: F3(2.5, 7, 2.5), joint: F3((r == .legL ? lx : -lx) * s, 7 * s, 0)) { b in b.box(0, 3, 0, 4, 6, 4, l.leg); b.box(0, 0, 0, 4, 2, 5, Vox.leather(0x4A3428)); b.box(0, 0, 0, 4, 0, 6, Vox.leather(0x32231C)); b.box(0, 3, 0, 4, 3, 4, l.trim); leg(&b) }) } }
        parts += extra(&self)
        models[id] = Model(parts: parts, gait: .biped, height: 30 * s, hand: F3(0, -7.6 * s, 0.6 * s))
    }
    /// Pelerină care flutură; se prinde de umeri și atârnă pe spate.
    mutating func cape(_ s: Float, _ w: Int, _ h: Int, _ c: Vox, _ trim: Vox, y: Float = 17.5, ragged: Bool = false) -> Part {
        part(.cape, w, h, 3, s, pivot: F3(Float(w) / 2, Float(h), 2), joint: F3(0, y * s, -4.2 * s)) { b in
            for yy in 0..<h { let k = yy > h - 4 ? h - 4 - yy + 4 : 0, inset = max(0, 3 - (h - 1 - yy) / 2) + (k > 0 ? 0 : 0); b.box(inset, yy, yy < h / 2 ? 0 : 1, w - 1 - inset, yy, yy < h / 2 ? 0 : 1, yy < 2 ? trim : (yy / 3) % 2 == 0 ? c : c.dim(0.9)) }
            for x in 0..<w where ragged ? hash(x, h, 3) > 0.45 : x % 4 == 3 { b.box(x, 0, 0, x, ragged ? 1 + Int(hash(x, 5) * 3) : 0, 2, nil) }
            b.box(1, h - 1, 0, w - 2, h - 1, 2, trim)
        }
    }

    /// Iscar: chip ascuns în umbră, doi ochi de jar și o inimă care arde în piept. Fiecare armură îi schimbă silueta.
    mutating func heroes() {
        let dark = Vox(0x1A1216), eye = Vox(0xFFD98A, 1), ember = Vox(0xFF8A2A, 1), core = Vox(0xFFE48A, 1), skin = Vox.skin(0x8A563E)
        func hood(_ b: inout VoxelBuilder, _ c: Vox, _ trim: Vox, tip: Int) {
            b.ball(9.5, 7.5, 9, 7.6, 8, 7.6, c)
            for k in 0..<tip { let t = Float(k) / Float(max(1, tip)); b.ball(9.5, 14.4 + 4.2 * t, 7.5 - 6 * t, 3.6 - 2.6 * t, 2.6 - 1.4 * t, 3.4 - 2.2 * t, c.dim(1 - 0.12 * t)) }
            b.box(0, 0, 0, 18, 0, 18, nil); b.ball(9.5, 7, 15.4, 5.2, 5.6, 4, nil); b.box(5, 2, 11, 13, 12, 13, dark)
            b.paint(trim) { x, y, z in let dx = (Float(x) + 0.5 - 9.5) / 5.9, dy = (Float(y) + 0.5 - 7) / 6.4; let q = dx * dx + dy * dy; return z >= 12 && q > 0.72 && q < 1.2 && y > 1 }
            b.box(4, 1, 2, 14, 2, 15, trim); b.box(5, 1, 14, 13, 2, 15, trim)
        }
        func heart(_ b: inout VoxelBuilder, _ cx: Int) { b.box(cx - 2, 6, 8, cx + 1, 9, 8, .bronze()); b.box(cx - 1, 6, 8, cx, 9, 8, ember); b.box(cx - 2, 7, 8, cx + 1, 8, 8, ember); b.box(cx - 1, 7, 8, cx, 8, 8, core) }
        func buckle(_ b: inout VoxelBuilder, _ cx: Int) { b.box(cx - 1, 3, 8, cx, 4, 8, .bronze(0xF0B860)) }

        // Straiele de Iscar: glugă ascuțită, eșarfă, pelerină zdrențuită
        let red = Vox.cloth(0xC24A2C), gold = Vox.bronze(0xE8AE54)
        figure("hero_cloak", Look(cloth: .cloth(0x9A3A26), trim: .leather(0x7A4E2C), skin: skin, leg: .cloth(0x3E2E34)), head: { b in hood(&b, red, gold, tip: 9); b.eyes(9, 5, 13, gap: 2, eye) }, torso: { b in
            heart(&b, 6); buckle(&b, 6); b.box(1, 11, 0, 10, 12, 8, Vox.cloth(0xE0A03C)); b.box(8, 6, 8, 10, 11, 8, Vox.cloth(0xE0A03C)); b.box(8, 5, 8, 9, 5, 8, Vox.cloth(0xB87A28)); b.box(0, 1, 6, 2, 4, 8, .leather(0x8A5A34)); b[1, 3, 8] = gold
        }, arm: { b, _ in b.box(2, 8, 2, 6, 11, 6, red); b.box(1, 9, 1, 7, 10, 7, red); b.box(1, 9, 1, 7, 9, 7, gold); b.box(2, 1, 2, 6, 3, 6, .leather(0x5A3A28)) }, extra: { q in [q.cape(0.05, 15, 15, red, gold, ragged: true)] })
        // Pielea de Cârtiță: glugă cu bot și urechi, guler de blană, gheare pe umeri
        let hide = Vox.leather(0x6E5340), fur = Vox(0xC9A878, 0, .fur), claw = Vox(0xF2E6D0)
        figure("hero_leather", Look(cloth: hide, trim: .leather(0xC08A4C), skin: skin, leg: .leather(0x4A372C)), head: { b in
            hood(&b, hide, fur, tip: 0); b.eyes(9, 5, 13, gap: 2, eye)
            b.ball(9.5, 13.4, 13, 3.4, 2.4, 4, hide.dim(1.1)); b.ball(9.5, 13.6, 17, 1.8, 1.5, 1.4, Vox.skin(0xE88A92)); b.box(6, 15, 11, 6, 15, 12, core.dim(0.4)); b.box(12, 15, 11, 12, 15, 12, core.dim(0.4))
            for x: Float in [3, 16] { b.ball(x, 14.5, 6, 2, 2.6, 1.6, hide.dim(0.85)); b.ball(x, 14.5, 7, 1.1, 1.6, 1.1, Vox.skin(0xD88A80)) }
        }, torso: { b in heart(&b, 6); buckle(&b, 6); b.box(0, 11, 0, 11, 12, 8, fur); for k in 0..<5 { b[2 + k * 2, 10, 8] = fur }; b.box(1, 5, 0, 10, 10, 0, .leather(0x9A6A40)); for y in 5...10 { b[10 - (y - 5), y, 8] = .leather(0xC08A4C) } }, arm: { b, _ in b.box(1, 9, 1, 7, 11, 7, fur); for z in [2, 4, 6] { b.box(3, 11, z, 5, 12, z, claw) }; b.box(2, 1, 2, 6, 2, 6, hide.dim(0.7)) }, extra: { q in [q.part(.cape, 9, 11, 5, 0.05, pivot: F3(4.5, 10, 5), joint: F3(0, 16.5 * 0.05, -4.2 * 0.05)) { b in b.box(0, 0, 0, 8, 9, 4, .leather(0x8A6038)); b.box(0, 6, 0, 8, 6, 4, .leather(0x4A3222)); b.box(3, 5, 0, 5, 7, 0, .bronze()); b.box(1, 9, 1, 7, 10, 3, Vox.cloth(0xA84A32)) }] })
        // Zalele de Straje: coif deschis cu creastă, tabard albastru, scut mic pe spate
        let chain = Vox.metal(0x9AA8B8), blue = Vox.cloth(0x2F66B0)
        figure("hero_mail", Look(cloth: chain, trim: .leather(0x5A4030), skin: .metal(0x7A8898), leg: .metal(0x6E7C8C)), head: { b in
            b.ball(9.5, 7.5, 9, 7.2, 8, 7.4, chain); b.box(0, 0, 0, 18, 0, 18, nil); b.ball(9.5, 6, 15.6, 5, 5, 4, nil); b.box(5, 1, 11, 13, 10, 13, dark); b.paint(.bronze()) { x, y, z in z >= 13 && y >= 10 && y <= 11 }; b.box(9, 3, 14, 9, 11, 15, .bronze()); b.eyes(9, 5, 13, gap: 2, eye); b.paint(.bronze()) { x, y, _ in y == 15 }
            for z in 1...15 { let h = 16 + Int(3.6 * sin(Float(z) / 16 * 3.1)); b.box(9, 14, z, 9, h, z, blue); b.box(8, 14, z, 10, h - 2, z, blue.dim(z % 3 == 0 ? 0.75 : 1)) }
        }, torso: { b in b.box(3, 0, 8, 8, 10, 8, blue); b.box(3, 0, 0, 8, 10, 0, blue); heart(&b, 6); buckle(&b, 6); b.box(2, 11, 0, 9, 12, 8, .metal(0xC2CEDA)) }, arm: { b, _ in b.ball(4.5, 10, 4.5, 4.6, 2.9, 4.6, .metal(0xC2CEDA)); b.box(1, 8, 1, 7, 8, 7, .bronze()); b.box(1, 7, 1, 7, 7, 7, nil); b.box(2, 1, 2, 6, 3, 6, .metal(0x7A8898)) }, extra: { q in [q.cape(0.05, 13, 14, blue, .bronze())] })
        // Plăcile de Forjă: cuptor cu picioare, umeri pătrați cu nituri, horn cu jar
        let plate = Vox.metal(0x6A6474), hot = Vox(0xFF6A1E, 1)
        figure("hero_plate", Look(cloth: plate, trim: .bronze(0xB8763A), skin: .metal(0x4E4956), leg: .metal(0x4E4956)), wide: 14, bulk: 6, head: { b in
            b.box(3, 0, 3, 15, 13, 15, plate); for (x, z) in [(3, 3), (15, 3), (3, 15), (15, 15)] { b.box(x, 0, z, x, 13, z, nil) }; b.box(4, 14, 4, 14, 14, 14, plate.dim(1.15)); b.box(8, 0, 15, 10, 15, 16, .bronze(0xD0894A)); b.box(8, 14, 3, 10, 15, 15, .bronze(0xD0894A))
            b.box(4, 6, 15, 7, 8, 15, dark); b.box(11, 6, 15, 14, 8, 15, dark); b.box(5, 6, 15, 7, 7, 15, eye); b.box(11, 6, 15, 13, 7, 15, eye); for x in [5, 7, 11, 13] { b.box(x, 1, 15, x, 3, 15, hot) }; b.box(3, 11, 3, 15, 11, 15, .bronze(0xB8763A)); for (x, z) in [(3, 3), (15, 3), (3, 15), (15, 15)] { b[x, 11, z] = nil }
        }, torso: { b in b.box(3, 5, 8, 10, 11, 8, .bronze(0xD0894A)); b.box(4, 6, 8, 9, 10, 8, dark); b.box(4, 6, 8, 9, 7, 8, ember); b.box(5, 8, 8, 8, 8, 8, ember); b.box(5, 6, 8, 8, 6, 8, core); for x in [5, 8] { b.box(x, 6, 8, x, 10, 8, .metal(0x4E4956)) } }, arm: { b, _ in b.box(0, 7, 0, 9, 12, 9, plate.dim(1.12)); b.box(0, 7, 0, 9, 7, 9, .bronze(0xB8763A)); for (x, z) in [(1, 9), (8, 9), (9, 1), (9, 8), (0, 1), (0, 8)] { b[x, 11, z] = .bronze(0xF0B860) }; b.box(3, 12, 3, 6, 12, 6, hot); b.box(1, 0, 1, 8, 3, 8, .metal(0x4E4956)) }, extra: { q in [q.part(.body, 5, 12, 5, 0.05, pivot: F3(2.5, 0, 2.5), joint: F3(3 * 0.05, 14 * 0.05, -5 * 0.05)) { b in b.box(0, 0, 0, 4, 9, 4, .metal(0x4E4956)); b.box(0, 8, 0, 4, 10, 4, .bronze(0xB8763A)); b.box(1, 10, 1, 3, 10, 3, hot); b.box(1, 9, 1, 3, 10, 3, hot) }] })
        // Haina Vânătorului: pălărie lată cu pană, tolbă plină, mantie scurtă pe un umăr
        let green = Vox.cloth(0x3E7A46), felt = Vox.cloth(0x5A6E38)
        figure("hero_hunter", Look(cloth: green, trim: .leather(0x7A5230), skin: skin, leg: .leather(0x54402C)), head: { b in
            b.ball(9.5, 6.5, 9, 6.2, 7, 6.2, .cloth(0x2E5A3A)); b.box(0, 0, 0, 18, 0, 18, nil); b.box(5, 2, 12, 13, 9, 14, dark); b.box(4, 1, 5, 14, 3, 14, Vox.cloth(0xC87A34)); b.eyes(9, 5, 14, gap: 2, h: 3, eye)
            b.plate(9.5, 9.5, 10, 9.3, felt); b.plate(9.5, 9.5, 11, 9.3, felt.dim(1.12)); b.plate(9.5, 9.5, 11, 8, felt); for y in 11...15 { b.plate(9.5, 9, y, 5.4 - Float(y - 11) * 0.45, felt) }; b.plate(9.5, 9, 12, 5.6, Vox.leather(0x7A5230))
            for k in 0..<9 { b.box(15 - k / 4, 12 + k, 7 - k / 2, 15 - k / 4, 13 + k, 8 - k / 3, Vox.cloth(k > 5 ? 0xF4E0B0 : 0xE0562E)) }
        }, torso: { b in heart(&b, 6); buckle(&b, 6); for y in 5...12 { b.box(max(0, 12 - y), y, 8, max(0, 13 - y), y, 8, .leather(0x8A5E36)) } }, arm: { b, left in if left { b.box(1, 6, 1, 7, 11, 7, felt.dim(0.9)); b.box(1, 6, 1, 7, 6, 7, .bronze()) } else { b.box(1, 9, 1, 7, 11, 7, .leather(0x7A5230)) }; b.box(2, 1, 2, 6, 4, 6, .leather(0x6A4A2E)) }, extra: { q in [q.part(.cape, 7, 19, 5, 0.05, pivot: F3(3.5, 13, 4), joint: F3(-1.5 * 0.05, 17 * 0.05, -4.2 * 0.05)) { b in b.box(0, 0, 0, 6, 12, 4, .leather(0x8A5E36)); b.box(0, 11, 0, 6, 12, 4, .bronze()); b.box(0, 3, 0, 6, 3, 4, .leather(0x54381F)); for (x, z, h) in [(1, 1, 17), (3, 3, 18), (5, 1, 16), (4, 1, 18), (1, 3, 16)] { b.box(x, 13, z, x, h, z, .bark(0xC89A60)); b.box(x, h - 2, z, x, h, z, Vox.cloth(x % 2 == 0 ? 0xE0562E : 0xF4E0B0)) } }, q.cape(0.05, 10, 10, felt, .bronze(), y: 16.5)] })
        // Mantia Vraciului: tichie înaltă, robă până la pământ, cioburi care îl ocolesc
        let violet = Vox.cloth(0x4E3A9C), teal = Vox(0x74F0E8, 0.9)
        figure("hero_robe", Look(cloth: violet, trim: .bronze(0xC8A85A), skin: skin, leg: .cloth(0x2A2350)), wide: 11, legs: false, head: { b in
            hood(&b, violet, .bronze(0xC8A85A), tip: 0); for k in 0..<8 { let t = Float(k) / 7; b.ball(9.5, 14 + Float(k), 8.5, 5.4 - 4.2 * t, 1, 5.4 - 4.2 * t, violet.dim(1 - 0.1 * t)) }; b.eyes(9, 5, 13, gap: 2, Vox(0xA8FFF4, 1)); b.box(9, 12, 15, 9, 15, 16, teal); b.box(8, 13, 15, 10, 14, 15, teal)
        }, torso: { b in heart(&b, 5); b.box(0, 11, 0, 10, 12, 8, .bronze(0xC8A85A)); b.box(1, 9, 8, 1, 10, 8, teal); b.box(9, 9, 8, 9, 10, 8, teal) }, arm: { b, _ in b.box(1, 3, 1, 7, 6, 7, violet.dim(0.92)); b.box(1, 3, 1, 7, 3, 7, .bronze(0xC8A85A)); b.box(1, 9, 1, 7, 10, 7, violet.dim(1.12)) }, extra: { q in [q.part(.robe, 17, 8, 15, 0.05, pivot: F3(8.5, 0, 7.5), joint: .zero) { b in for y in 0..<8 { let r = 7.6 - Float(y) * 0.34; b.ball(8.5, Float(y) + 0.5, 7.5, r + 0.6, 0.7, r - 0.4, y == 1 ? .bronze(0xC8A85A) : violet.dim(0.82 + 0.03 * Float(y))) }; for x in stride(from: 1, to: 17, by: 4) { b.box(x, 0, 0, x, 0, 14, nil) }; b.box(7, 2, 14, 9, 7, 14, violet.dim(1.2)); b[8, 4, 14] = teal }, q.part(.orbit, 25, 5, 25, 0.05, pivot: F3(12.5, 2.5, 12.5), joint: F3(0, 19 * 0.05, 0)) { b in for (x, z) in [(1, 12), (18, 2), (18, 22)] { b.ball(Float(x) + 1.5, 2.5, Float(z) + 0.5, 1.2, 2.5, 1, teal) } }] })
        // Armura de Sare: cristale crescute pe coif și umeri
        let salt = Vox(0xFFDCD8, 0.05, .crystal), pink = Vox(0xFF9FB4, 0.35, .crystal), rock = Vox(0xD8B8B4)
        figure("hero_salt", Look(cloth: rock, trim: .metal(0x8A6068), skin: rock.dim(0.85), leg: rock.dim(0.75)), wide: 13, bulk: 6, head: { b in
            b.ball(9.5, 7, 9, 7, 7.6, 7.2, rock); b.box(0, 0, 0, 18, 0, 18, nil); b.box(4, 4, 13, 14, 9, 16, nil); b.box(4, 4, 12, 14, 9, 13, dark); b.box(9, 1, 14, 9, 6, 15, rock.dim(1.1)); b.eyes(9, 5, 13, gap: 2, h: 3, Vox(0xFFB0C0, 1))
            for (x, z, h, r) in [(9.5, 8, 21, 2.2), (5.5, 7, 17.5, 1.7), (13.5, 7, 18.5, 1.7), (8, 3.5, 17, 1.6), (12, 4, 15.5, 1.4)] as [(Float, Float, Float, Float)] { b.tube(F3(x, 12, z), F3(x + (x - 9.5) * 0.35, h, z - 1), r, 0.6, h > 18 ? pink : salt) }
        }, torso: { b in heart(&b, 6); buckle(&b, 6); b.box(1, 10, 8, 11, 12, 8, rock.dim(1.15)); b.box(1, 6, 8, 2, 9, 8, pink); b.box(10, 5, 8, 11, 8, 8, salt) }, arm: { b, left in b.box(0, 8, 0, 9, 10, 9, rock.dim(1.1)); for (x, z, h) in [(3, 3, 12), (6, 5, 12), (4, 7, 11)] { b.box(x, 10, z, x + 1, h, z + 1, left ? pink : salt) }; b.box(1, 0, 1, 8, 3, 8, rock.dim(0.9)) }, extra: { q in [q.part(.body, 11, 11, 6, 0.05, pivot: F3(5.5, 0, 6), joint: F3(0, 11 * 0.05, -4 * 0.05)) { b in b.tube(F3(5.5, 0, 5), F3(5.5, 10, 1), 2, 0.6, pink); b.tube(F3(3, 0, 5), F3(1, 7, 2), 1.6, 0.6, salt); b.tube(F3(8, 0, 5), F3(10, 6, 2), 1.6, 0.6, salt) }] })
    }

    mutating func weapons() {
        let s: Float = 0.045, steel = Vox.metal(0xC4D0DC), edge = Vox.metal(0xF4FAFF), dark = Vox.metal(0x565A68), wood = Vox.bark(0x7A5232), wrap = Vox.leather(0x6A3A2A), gold = Vox.bronze(0xE8B050), ember = Vox(0xFF8A2A, 1)
        single("w_sword", 9, 27, 3, s, pivot: F3(4.5, 3, 1.5)) { b in b.box(4, 1, 1, 4, 5, 1, wrap); b.box(3, 0, 0, 5, 1, 2, gold); b.box(1, 6, 0, 7, 7, 2, gold); b.box(0, 7, 1, 0, 8, 1, gold); b.box(8, 7, 1, 8, 8, 1, gold); b.box(3, 8, 1, 5, 22, 1, steel); b.box(2, 9, 1, 2, 20, 1, edge); b.box(6, 9, 1, 6, 20, 1, edge); b.box(4, 8, 0, 4, 19, 2, dark); b.box(3, 23, 1, 5, 24, 1, edge); b.box(4, 25, 1, 4, 26, 1, edge); b[4, 6, 2] = ember; b[4, 6, 0] = ember }
        single("w_axe", 17, 26, 4, s, pivot: F3(7.5, 5, 2)) { b in b.box(7, 0, 1, 8, 25, 2, wood); b.box(7, 3, 1, 8, 7, 2, wrap); for y in 14...25 { let k = abs(Float(y) - 19.5), out = Int(6.4 - k * 0.35); b.box(max(0, 6 - out), y, 1, 6, y, 2, steel); b[max(0, 6 - out), y, 1] = edge; b[max(0, 6 - out), y, 2] = edge }; b.box(4, 13, 1, 6, 14, 2, nil); b.box(6, 17, 0, 9, 22, 3, gold); for y in 17...22 { b.box(10, y, 1, 10 + (y - 17) % 6 / 2 + 1, y, 2, dark) }; b[7, 19, 3] = ember; b[8, 19, 3] = ember; b[7, 20, 3] = ember; b[8, 20, 3] = ember }
        single("w_hammer", 17, 27, 11, s, pivot: F3(8.5, 5, 5.5)) { b in b.box(8, 0, 5, 8, 17, 5, wood); b.box(7, 0, 5, 9, 1, 5, gold); b.box(8, 3, 4, 8, 7, 6, wrap); b.box(1, 16, 1, 15, 25, 9, dark); b.box(0, 17, 2, 0, 24, 8, .metal(0x8A8E9C)); b.box(16, 17, 2, 16, 24, 8, .metal(0x8A8E9C)); b.box(3, 16, 0, 5, 25, 10, gold); b.box(11, 16, 0, 13, 25, 10, gold); b.box(7, 18, 10, 9, 23, 10, ember); b.box(7, 18, 0, 9, 23, 0, ember); b.box(7, 26, 4, 9, 26, 6, gold); b.box(1, 25, 1, 15, 25, 9, .metal(0x6A6E7C)); b.box(3, 25, 1, 5, 25, 9, gold); b.box(11, 25, 1, 13, 25, 9, gold) }
        single("w_daggers", 7, 17, 3, s, pivot: F3(3.5, 2.5, 1.5)) { b in b.box(3, 1, 1, 3, 4, 1, wrap); b.box(2, 0, 0, 4, 0, 2, gold); b.box(1, 5, 0, 5, 5, 2, gold); for y in 6..<17 { let c = y < 12 ? 0 : (y - 11) / 2; b.box(2 + c / 2, y, 1, 4 - c + c / 2, y, 1, steel); b[4 - c + c / 2, y, 1] = edge }; b.box(3, 6, 1, 3, 11, 1, dark); b[3, 5, 2] = Vox(0x7AF0C8, 1) }
        single("w_spear", 9, 42, 3, s, pivot: F3(4.5, 15, 1.5)) { b in b.box(4, 0, 1, 4, 32, 1, wood); b.box(4, 11, 0, 4, 18, 2, wrap); b.box(3, 0, 0, 5, 1, 2, gold); b.box(3, 31, 0, 5, 32, 2, gold); for y in 33..<42 { let r = y < 36 ? y - 32 : (41 - y) / 2; b.box(4 - r, y, 1, 4 + r, y, 1, steel); b[4 - r, y, 1] = edge; b[4 + r, y, 1] = edge }; b.box(2, 27, 1, 3, 31, 1, .cloth(0xC8452F)); b.box(5, 28, 1, 6, 31, 1, .cloth(0xE86A3F)) }
        single("w_scythe", 22, 34, 3, s, pivot: F3(17, 11, 1.5)) { b in b.box(17, 0, 1, 17, 32, 1, wood); b.box(17, 9, 0, 17, 13, 2, wrap); b.box(16, 28, 0, 18, 32, 2, gold); for k in 0..<17 { let y = 31 - Int(Float(k * k) / 22), h = max(1, 5 - k / 4); b.box(16 - k, max(0, y - h), 1, 16 - k, y, 1, .metal(0xAFC9B8)); b[16 - k, max(0, y - h), 1] = edge }; b.box(17, 30, 2, 17, 31, 2, Vox(0x9CF05A, 1)); b.box(18, 26, 1, 19, 29, 1, Vox(0x5C9A3C, 0, .fur)) }
        single("w_greatsword", 13, 38, 3, s, pivot: F3(6.5, 5, 1.5)) { b in b.box(6, 1, 1, 6, 8, 1, wrap); b.box(5, 0, 0, 7, 1, 2, dark); b.box(1, 9, 0, 11, 10, 2, dark); b.box(0, 8, 0, 0, 11, 2, gold); b.box(12, 8, 0, 12, 11, 2, gold); b.box(3, 11, 1, 9, 33, 1, steel); b.box(2, 13, 1, 2, 31, 1, edge); b.box(10, 13, 1, 10, 31, 1, edge); b.box(4, 34, 1, 8, 35, 1, edge); b.box(5, 36, 1, 7, 36, 1, edge); b[6, 37, 1] = edge; b.box(6, 11, 0, 6, 30, 2, dark); for y in stride(from: 14, to: 30, by: 5) { b.box(6, y, 0, 6, y + 1, 2, Vox(0x8AB8FF, 1)) }; b.box(3, 11, 1, 3, 12, 1, nil); b.box(9, 11, 1, 9, 12, 1, nil) }
        single("w_pick", 23, 25, 4, s, pivot: F3(11.5, 5, 2)) { b in b.box(11, 0, 1, 12, 23, 2, wood); b.box(11, 3, 1, 12, 7, 2, wrap); for k in 0..<11 { let y = 22 - k * k / 18, t = k > 7 ? 0 : 1; b.box(11 - k, y - 1 - t, 1, 11 - k, y, 2, k > 8 ? edge : steel); b.box(12 + k, y - 1 - t, 1, 12 + k, y, 2, k > 8 ? edge : steel) }; b.box(9, 19, 0, 14, 23, 3, gold); b.box(11, 20, 3, 12, 22, 3, Vox(0xFF9FB4, 1)) }
        single("w_torch", 9, 24, 9, s, pivot: F3(4.5, 4, 4.5)) { b in b.box(4, 0, 4, 4, 14, 4, wood); b.box(3, 0, 3, 5, 1, 5, gold); b.box(4, 3, 4, 4, 6, 4, wrap); b.box(2, 13, 2, 6, 14, 6, dark); for (x, z) in [(2, 2), (6, 2), (2, 6), (6, 6)] { b.box(x, 14, z, x, 18, z, dark) }; b.ball(4.5, 17.5, 4.5, 2.6, 3.6, 2.6, Vox(0xFF6A1E, 1)); b.ball(4.5, 19, 4.5, 1.6, 4, 1.6, Vox(0xFFD85A, 1)) }
        single("w_chain", 11, 34, 11, s, pivot: F3(5.5, 2.5, 5.5)) { b in b.box(5, 0, 5, 5, 5, 5, wrap); b.box(4, 0, 4, 6, 0, 6, gold); b.box(4, 6, 4, 6, 6, 6, gold); for y in 7..<24 { let k = (y - 7) % 4, a = (y - 7) / 4 % 2 == 0; if k < 3 { if a { b[4, y, 5] = steel; b[6, y, 5] = steel; if k != 1 { b[5, y, 5] = steel } } else { b[5, y, 4] = steel; b[5, y, 6] = steel; if k != 1 { b[5, y, 5] = steel } } } }; b.ball(5.5, 28, 5.5, 3.6, 3.6, 3.6, dark); for (x, y, z) in [(5, 32, 5), (1, 28, 5), (9, 28, 5), (5, 28, 1), (5, 28, 9), (5, 24, 5)] { b[x, y, z] = edge; b[x == 5 ? 5 : x < 5 ? 2 : 8, y == 28 ? 28 : y > 28 ? 31 : 25, z == 5 ? 5 : z < 5 ? 2 : 8] = steel }; b.paint(Vox(0x4FC8F0, 0.9)) { x, y, z in y == 28 && hash(x, z) > 0.45 } }
        func bow(_ b: inout VoxelBuilder, _ h: Int, _ depth: Float, _ c: Vox, _ tip: Vox, _ grip: Vox) {
            for y in 0..<h { let t = Float(y) / Float(h - 1) * 2 - 1, z = 1 + Int((1 - t * t) * depth + (abs(t) > 0.86 ? (abs(t) - 0.86) * 14 : 0)); b.box(0, y, z, 2, y, z + (abs(t) < 0.55 ? 1 : 0), abs(t) > 0.78 ? tip : c.dim(y % 5 == 0 ? 0.85 : 1)); if y > 1, y < h - 2 { b[1, y, 0] = Vox(0xF4ECD8, 0.15) } }
            b.box(0, h / 2 - 2, 1 + Int(depth), 2, h / 2 + 2, 2 + Int(depth), grip)
        }
        single("w_bow", 3, 23, 8, s, pivot: F3(1.5, 11.5, 6)) { b in bow(&b, 23, 4.6, .bark(0x8AA04E), gold, wrap); b[1, 17, 5] = Vox(0x9CF05A, 0.9) }
        single("w_longbow", 3, 33, 9, s, pivot: F3(1.5, 16.5, 7)) { b in bow(&b, 33, 5.6, .bark(0xA86A3A), steel, .leather(0x3A2A24)); b.box(0, 24, 5, 2, 25, 5, gold); b.box(0, 7, 5, 2, 8, 5, gold) }
        // arbaleta: coadă de lemn, arc de oțel în față, scăriță, săgeată încărcată
        single("w_crossbow", 21, 7, 23, s, pivot: F3(10.5, 3, 6)) { b in
            b.box(9, 2, 0, 11, 4, 20, wood); b.box(9, 0, 0, 11, 3, 4, .bark(0x5A3A24)); b.box(9, 0, 7, 11, 1, 8, dark); b.box(10, 5, 5, 10, 5, 22, .bark(0xD8B070)); b.box(9, 5, 21, 11, 5, 22, edge); b.box(9, 5, 4, 11, 6, 5, gold)
            for k in 0..<10 { let z = 19 - k * k / 16; b.box(10 - k, 3, z - 1, 10 - k, 4, z, k > 7 ? gold : steel); b.box(10 + k, 3, z - 1, 10 + k, 4, z, k > 7 ? gold : steel) }
            for k in 0..<10 { let z = 14 - (10 - k); b[10 - k, 4, max(5, z)] = Vox(0xF4ECD8, 0.2); b[10 + k, 4, max(5, z)] = Vox(0xF4ECD8, 0.2) }
        }
        single("w_fan", 3, 27, 9, s, pivot: F3(1.5, 13.5, 7)) { b in bow(&b, 27, 5, .metal(0x4FA0B8), Vox(0xE86FA0, 0.4), gold); for (y, z) in [(13, 8), (9, 7), (17, 7)] { b.box(1, y, 1, 1, y, z, .bark(0xD8B070)); b[1, y, z] = edge } }
        single("w_sling", 9, 17, 5, s, pivot: F3(4.5, 4, 2.5)) { b in b.box(4, 0, 2, 4, 8, 2, wood); b.box(4, 2, 1, 4, 5, 3, wrap); b.tube(F3(4.5, 8, 2.5), F3(1, 15, 2.5), 0.9, 0.8, wood); b.tube(F3(4.5, 8, 2.5), F3(8, 15, 2.5), 0.9, 0.8, wood); b.box(0, 14, 2, 1, 15, 2, gold); b.box(7, 14, 2, 8, 15, 2, gold); b.box(2, 13, 1, 6, 13, 1, wrap); b.ball(4.5, 13.5, 2, 1.8, 1.8, 1.8, Vox(0xFF7A1E, 1)) }
        single("w_repeater", 11, 11, 24, s, pivot: F3(5.5, 4, 7)) { b in b.box(4, 2, 0, 6, 5, 21, dark); b.box(4, 0, 2, 6, 2, 4, .bark(0x5A3A24)); b.box(3, 6, 6, 7, 10, 13, wood); b.box(3, 8, 6, 7, 8, 13, gold); for k in 0..<5 { b.box(5 - k, 3, 19 - k / 2, 5 - k, 4, 20 - k / 2, steel); b.box(5 + k, 3, 19 - k / 2, 5 + k, 4, 20 - k / 2, steel) }; for x in [4, 6] { b.box(x, 5, 20, x, 5, 23, edge) }; b.box(7, 4, 8, 9, 4, 8, gold); b.box(9, 4, 8, 9, 7, 8, gold) }
    }

    /// Semnele renașterilor: cioburi de jar în arc deasupra capului, apoi pe umeri. Fiecare viață adaugă unul, până la cinci.
    func honors(_ n: Int, _ parts: [Affine], _ time: Float) -> [(String, Affine, F4)] {
        guard n > 0, parts.count > 3 else { return [] }
        let k = min(5, n), c = heroRim(n), tint = F4(c.x, c.y, c.z, 0.35)
        var o: [(String, Affine, F4)] = (0..<k).map { i in
            let a = (Float(i) - Float(k - 1) / 2) * 0.46, bob = 0.02 * sin(time * 2 + Float(i) * 1.3)
            return ("d_ciobjar", parts[1] * .move(sin(a) * 0.62, 0.52 + cos(a) * 0.62 + bob, -0.3) * .rotZ(-a) * .scale(i * 2 == k - 1 ? 1.25 : 1), tint)
        }
        if n >= 2 { for (i, s) in [(2, Float(1)), (3, -1)] { o.append(("d_ciobjar", parts[i] * .move(s * 0.09, 0.2, 0) * .rotZ(-s * 0.45) * .scale(1.15), tint)); if n >= 4 { o.append(("d_ciobjar", parts[i] * .move(s * 0.16, 0.12, -0.1) * .rotZ(-s * 0.95) * .scale(0.85), tint)) } } }
        return o
    }
    mutating func rebirthPieces() {
        single("d_ciobjar", 5, 13, 5, 0.03, pivot: F3(2.5, 3, 2.5)) { b in for y in 0..<13 { let r: Float = y < 4 ? 0.9 + Float(y) * 0.4 : 2.4 * (1 - Float(y - 4) / 9.5); b.plate(2.5, 2.5, y, max(0.6, r), Vox(y > 8 ? 0xFFF6DC : y > 3 ? 0xFFC46A : 0xFF8A30, 1)) } }
        single("d_menhir", 11, 25, 7, 0.05, pivot: F3(5.5, 0, 3.5)) { b in
            let rock = Vox(0x7C7486), hot = Vox(0xFFB04A, 1)
            for y in 0..<25 { let i = y < 3 ? 0 : y < 19 ? 1 : 1 + (y - 18) / 2; b.box(min(4, i), y, y < 3 ? 0 : 1, 10 - min(5, i + (y > 20 ? 1 : 0)), y, y < 3 ? 6 : 5, rock.dim(0.9 + 0.2 * hash(y / 4, 2))) }
            b.speckle(rock.dim(0.7), 0.12); b.box(5, 7, 5, 5, 17, 5, hot); for (x, y) in [(3, 15), (4, 16), (6, 16), (7, 15), (3, 10), (4, 9), (6, 9), (7, 10), (4, 12), (6, 12)] { b[x, y, 5] = hot }
        }
    }
}
