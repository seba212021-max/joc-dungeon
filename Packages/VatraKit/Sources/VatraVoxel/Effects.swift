import Foundation
import VatraCore

/// Efecte cu trei timpi: pregătire, impact, rest. Fiecare element are forma lui, nu doar culoarea lui.
extension SceneComposer {
    /// Semn plat sau vertical care se naște, crește și se stinge.
    struct Mark { var kind: Float, p: F3, r0: Float, r1: Float, dur: Float, c: F3, a: Float = 1, z: Float = 0, w: Float = 0, spin: Float = 0, add = true, height: Float = 0, delay: Float = 0, hold: Float = 0.5, t: Float = 0 }
    /// Bucată solidă care iese din pământ: cristal de gheață, piatră, ciot.
    struct Spike { var mesh: Int, p: F3, yaw: Float, tilt: Float, scale: Float, tint: F4, dur: Float, delay: Float = 0, t: Float = 0 }

    static let right = normalize(F3(1, 0, -1)), viewDir = normalize(F3(1, 1.28, 1)), up = cross(right, -viewDir)

    func mark(_ m: Mark) { if marks.count < (reduceEffects ? 34 : 90) { marks.append(m) } }
    func spike(_ mesh: String, _ p: F3, _ scale: Float, _ tint: F4, dur: Float, delay: Float = 0) { if spikes.count < 60 { spikes.append(Spike(mesh: lib.mesh(mesh), p: p, yaw: r(0, 6.28), tilt: r(-0.25, 0.25), scale: scale, tint: tint, dur: dur, delay: delay)) } }
    func ringMark(_ p: Vec2, _ c: F3, _ r1: Float, dur: Float = 0.4, a: Float = 1, delay: Float = 0) { mark(Mark(kind: -1, p: w3(p, 0.09), r0: r1 * 0.15, r1: r1, dur: dur, c: c, a: a, delay: delay, hold: 0.2)) }

    static func weaponColor(_ style: String) -> F3 {
        switch style { case "torch": F3(1, 0.5, 0.12); case "scythe": F3(0.62, 1, 0.42); case "chain": F3(0.3, 0.82, 1); case "pick": F3(1, 0.62, 0.72); case "greatsword": F3(0.5, 0.7, 1); case "daggers": F3(0.45, 1, 0.8); case "hammer": F3(1, 0.7, 0.28); case "axe": F3(1, 0.56, 0.32); case "spear": F3(1, 0.86, 0.6); default: F3(1, 0.72, 0.36) }
    }

    /// Scoate efectele rămase; folosit la capturi.
    func clearEffects() { marks.removeAll(); spikes.removeAll(); rings.removeAll(); bolts.removeAll(); particles.removeAll(); slashes.removeAll(); flashes.removeAll(); popups.removeAll() }

    /// Impactul unui element. `r` = raza; `strong` lasă și un rest pe podea.
    func impact(_ el: Element, _ p: Vec2, _ rad: Float, strong: Bool) {
        let c = elementColor(el), n = strong ? 1 : 0
        switch el {
        case .fire:
            for k in 0..<(strong ? 4 + Int(rad * 2) : 2) { let a = r(0, 6.283), q = rad * r(0, 0.75), s = strong ? r(0.8, 1.5) : r(0.4, 0.6); mark(Mark(kind: FX.flame, p: w3(p, 0) + F3(cos(a) * q, 0, sin(a) * q), r0: 0.28 * s, r1: 0.46 * s, dur: r(0.4, 0.7), c: F3(1, 0.36, 0.05), a: 0.95, z: r(0, 20), height: 1.25 * s, delay: Float(k) * 0.02)) }
            if n > 0 { ringMark(p, F3(1, 0.55, 0.15), rad); mark(Mark(kind: FX.fog, p: w3(p, 0.032), r0: rad * 0.9, r1: rad * 1.15, dur: 4, c: F3(0.03, 0.015, 0.01), a: 0.9, z: r(0, 9), add: false, hold: 0.55)); for _ in 0..<6 { let a = r(0, 6.283), q = rad * r(0.1, 0.75); mark(Mark(kind: FX.disc, p: w3(p, 0.04) + F3(cos(a) * q, 0, sin(a) * q), r0: 0.12, r1: 0.05, dur: r(1.4, 2.8), c: F3(1, 0.4, 0.08), a: 0.8)) } }
        case .frost:
            for _ in 0..<(strong ? 5 + Int(rad * 3) : 2) { let a = r(0, 6.283), q = rad * r(strong ? 0.35 : 0, 0.95); spike("d_cristal", w3(p, -0.05) + F3(cos(a) * q, 0, sin(a) * q), strong ? r(0.28, 0.5) : r(0.12, 0.2), F4(0.30, 1.0, 1.55, 0.22), dur: strong ? r(0.9, 1.4) : 0.45, delay: strong ? q * 0.07 : 0) }
            if n > 0 { mark(Mark(kind: FX.sigil, p: w3(p, 0.05), r0: rad * 0.5, r1: rad, dur: 2.2, c: F3(0.45, 0.85, 1), a: 0.75, z: 1, spin: 0.15)); mark(Mark(kind: FX.disc, p: w3(p, 0.034), r0: rad * 0.6, r1: rad, dur: 2.6, c: F3(0.62, 0.92, 1), a: 0.7, add: false)); mark(Mark(kind: FX.fog, p: w3(p, 0.06), r0: rad * 0.8, r1: rad * 1.35, dur: 1.8, c: F3(0.75, 0.95, 1), a: 0.8, z: r(0, 9), add: false)) }
            for _ in 0..<(strong ? 16 : 3) { mote(w3(p, 0.3) + F3(r(-rad, rad) * 0.7, r(0, 0.8), r(-rad, rad) * 0.7), F3(0.8, 0.97, 1), size: 0.05, life: 1, up: -0.25) }
        case .poison:
            for k in 0..<(strong ? 9 : 2) { let a = r(0, 6.283), q = rad * r(0, 0.85); mark(Mark(kind: FX.dome, p: w3(p, r(0.1, 0.5)) + F3(cos(a) * q, 0, sin(a) * q), r0: 0.03, r1: r(0.13, 0.3), dur: r(0.4, 0.8), c: F3(0.55, 1, 0.2), a: 0.95, w: 1, height: r(0.2, 0.6), delay: Float(k) * 0.05, hold: 0.85)) }
            if n > 0 { mark(Mark(kind: FX.fog, p: w3(p, 0.05), r0: rad * 0.5, r1: rad * 1.25, dur: 3, c: F3(0.32, 0.62, 0.08), a: 0.95, z: r(0, 9), add: false)); mark(Mark(kind: FX.fog, p: w3(p, 0.5), r0: rad * 0.5, r1: rad * 1.3, dur: 1.4, c: F3(0.5, 0.95, 0.15), a: 0.55, z: r(0, 9))) }
        case .lightning:
            if n > 0 || rng.chance(0.4) { let q = w3(p, 0.1); bolts.append(Bolt(pts: [q + F3(r(-0.6, 0.6), strong ? 5 : 2.4, r(-0.6, 0.6)), q], t: 0, dur: strong ? 0.34 : 0.2, c: F3(0.55, 0.72, 1), width: strong ? 0.17 : 0.06, jag: 0.35)) }
            mark(Mark(kind: FX.sigil, p: w3(p, 0.05), r0: rad * 0.3, r1: rad * (strong ? 1 : 0.7), dur: strong ? 0.9 : 0.35, c: F3(0.6, 0.72, 1), a: 0.9, z: 1, spin: 6))
            if n > 0 { mark(Mark(kind: FX.fog, p: w3(p, 0.032), r0: rad * 0.7, r1: rad * 0.8, dur: 2.6, c: F3(0.02, 0.02, 0.06), a: 0.85, z: r(0, 9), add: false)) }
        case .shadow:
            mark(Mark(kind: FX.dome, p: w3(p, 0.5), r0: rad * (strong ? 1.1 : 0.6), r1: 0.05, dur: 0.35, c: F3(0.75, 0.3, 1), a: 0.9)); if n > 0 { mark(Mark(kind: FX.sigil, p: w3(p, 0.05), r0: rad * 1.1, r1: rad * 0.7, dur: 1.2, c: F3(0.78, 0.35, 1), a: 0.85, z: 2, spin: -1.6)); mark(Mark(kind: FX.fog, p: w3(p, 0.045), r0: rad, r1: rad * 0.6, dur: 2, c: F3(0.12, 0.03, 0.22), a: 1, z: r(0, 9), add: false)) }
        case .light:
            mark(Mark(kind: FX.sigil, p: w3(p, 0.06), r0: rad * 0.4, r1: rad, dur: 0.9, c: c, a: 0.95, z: 0, spin: 1.2)); if n > 0 { for k in 0..<3 { mark(Mark(kind: FX.shaft, p: w3(p, 0) + F3(r(-0.4, 0.4) * rad, 0, r(-0.4, 0.4) * rad), r0: 0.25, r1: 0.45, dur: 0.7, c: c, a: 0.7, z: r(0, 9), height: 3.4, delay: Float(k) * 0.06)) } }
        case .physical:
            if n > 0 { ringMark(p, F3(0.95, 0.68, 0.36), rad, dur: 0.35); mark(Mark(kind: FX.fog, p: w3(p, 0.12), r0: rad * 0.5, r1: rad * 1.3, dur: 0.8, c: mix(theme.floor, F3(1, 1, 1), 0.3), a: 0.7, z: r(0, 9), add: false)); for k in 0..<5 { let a = Float(k) * 1.257 + r(0, 0.6), u = F3(cos(a), 0, sin(a)); mark(Mark(kind: FX.flat, p: w3(p, 0.036), r0: 0.04, r1: rad * r(0.6, 0.95), dur: 2.4, c: F3(0.05, 0.03, 0.03), a: 0.6, w: atan2(u.z, u.x), add: false, hold: 0.6)) } }
        }
    }
    /// Vindecare: spirale verzi care urcă și un semn blând sub picioare.
    func healing(_ p: Vec2, _ rad: Float) {
        mark(Mark(kind: FX.sigil, p: w3(p, 0.05), r0: rad * 0.5, r1: rad, dur: 1.2, c: F3(0.35, 1, 0.5), a: 0.85, z: 2, spin: 0.9))
        ringMark(p, F3(0.4, 1, 0.55), rad * 1.15, dur: 0.6); for k in 0..<5 { let a = Float(k) * 1.2566; mark(Mark(kind: FX.shaft, p: w3(p, 0) + F3(cos(a), 0, sin(a)) * rad * 0.55, r0: 0.16, r1: 0.3, dur: 1, c: F3(0.35, 1, 0.45), a: 0.8, z: Float(k), height: 1.9, delay: Float(k) * 0.05)) }
        flashes.append(Flash(p: w3(p, 1), c: F3(0.35, 1, 0.5), r: 4.5, t: 0, dur: 0.6, power: 1.8))
        for k in 0..<14 { let a = Float(k) * 0.9, q = rad * 0.55; mote(w3(p, 0.1 + Float(k) * 0.07) + F3(cos(a) * q, 0, sin(a) * q), F3(0.45, 1, 0.55), size: 0.075, life: 1, up: 1.3) }
    }

    /// Fiecare relicvă are gestul ei.
    func relicFX(_ id: String, _ p: Vec2, _ rad: Float, _ s: GameSim) {
        castT = 0.55; let R = max(1.2, rad)
        switch id {
        case "corn": for k in 0..<3 { ringMark(p, F3(0.12, 0.62, 0.52), R * (0.4 + 0.3 * Float(k)), dur: 0.5, delay: Float(k) * 0.07) }; mark(Mark(kind: FX.sigil, p: w3(p, 0.05), r0: 0.4, r1: R * 0.6, dur: 1, c: F3(0.12, 0.62, 0.52), z: 0, spin: 1)); burst(w3(p, 0.2), theme.floor * 1.2, 26, speed: R * 1.6, size: 0.08, life: 0.5, up: 1.4, e: 0)
        case "toiag": mark(Mark(kind: FX.sigil, p: w3(p, 0.05), r0: 0.3, r1: 1.4, dur: 0.8, c: F3(0.6, 0.72, 1), z: 1, spin: 5)); impact(.lightning, p, 1.1, strong: true)
        case "cizme": for k in 0..<6 { mark(Mark(kind: FX.flame, p: w3(p, 0) + F3(r(-0.5, 0.5), 0, r(-0.5, 0.5)), r0: 0.2, r1: 0.3, dur: 0.5, c: F3(1, 0.8, 0.2), z: r(0, 9), height: 0.8, delay: Float(k) * 0.05)) }; ringMark(p, F3(1, 0.85, 0.3), 1.6)
        case "inima": for k in 0..<9 { let a = Float(k) * 0.698; spike("d_piatra", w3(p, -0.1) + F3(cos(a) * 0.95, 0, sin(a) * 0.95), 0.7, F4(1, 1, 1, 0), dur: 0.9, delay: Float(k % 3) * 0.05) }; mark(Mark(kind: FX.dome, p: w3(p, 0.7), r0: 0.3, r1: 1.2, dur: 0.6, c: F3(0.85, 0.85, 1), a: 0.9))
        case "samanta": impact(.fire, p, R, strong: true); spike("d_piatra", w3(p, -0.1), 0.9, F4(1, 0.5, 0.3, 0.3), dur: 0.7)
        case "clopot": impact(.frost, p, R, strong: true); for k in 0..<2 { ringMark(p, F3(0.6, 0.95, 1), R, dur: 0.55, delay: Float(k) * 0.12) }
        case "ceasca": healing(p, max(1.6, R)); for k in 0..<3 { mark(Mark(kind: FX.shaft, p: w3(p, 0) + F3(r(-0.6, 0.6), 0, r(-0.6, 0.6)), r0: 0.3, r1: 0.4, dur: 0.9, c: F3(0.4, 1, 0.5), a: 0.6, z: r(0, 9), height: 2.6, delay: Float(k) * 0.08)) }
        case "felinar": impact(.light, p, max(1.6, R * 0.6), strong: true)
        case "tolba": mark(Mark(kind: FX.sigil, p: w3(p, 0.05), r0: 0.4, r1: 1.5, dur: 0.9, c: F3(0.7, 1, 0.4), z: 0, spin: -3)); for k in 0..<8 { let a = Float(k) * 0.785; mark(Mark(kind: FX.shaft, p: w3(p, 0.1) + F3(cos(a), 0, sin(a)) * 0.9, r0: 0.06, r1: 0.1, dur: 0.5, c: F3(0.8, 1, 0.5), a: 1, height: 1.5, delay: Float(k) * 0.03)) }
        case "gheara": impact(.shadow, p, max(1.6, R * 0.7), strong: true)
        case "vartej": mark(Mark(kind: FX.sigil, p: w3(p, 0.05), r0: R, r1: R * 0.8, dur: 1.4, c: F3(0.72, 0.5, 0.95), z: 2, spin: -7)); ringMark(p, F3(0.8, 0.6, 1), R)
        case "oglinda": mark(Mark(kind: FX.dome, p: w3(p, 0.8), r0: 0.4, r1: 1.4, dur: 0.6, c: F3(0.8, 0.95, 1), a: 1)); ringMark(p, F3(0.75, 0.92, 1), 1.6)
        case "ghem": impact(.poison, p, R, strong: true); for k in 0..<10 { let a = Float(k) * 0.628; spike("d_piatra", w3(p, -0.15) + F3(cos(a), 0, sin(a)) * R * 0.7, 0.6, F4(0.45, 0.8, 0.3, 0.1), dur: 1.4, delay: Float(k % 4) * 0.05) }
        case "ulcior": for k in 0..<18 { let a = Float(k) * 0.35; mote(w3(p, r(0.1, 1.2)) + F3(cos(a), 0, sin(a)) * 0.5, F3(0.75, 0.88, 1), size: 0.12, life: 1.1, up: 0.5) }; ringMark(p, F3(0.7, 0.85, 1), 1.5)
        case "toba": mark(Mark(kind: FX.sigil, p: w3(p, 0.05), r0: 0.5, r1: R, dur: 1.4, c: F3(0.6, 0.72, 1), z: 2, spin: 0)); ringMark(p, F3(0.65, 0.78, 1), R)
        case "carlig": for k in 0..<3 { mark(Mark(kind: -1, p: w3(p, 0.06), r0: R * (1 - 0.2 * Float(k)), r1: 0.6, dur: 0.45, c: F3(0.3, 0.85, 0.95), delay: Float(k) * 0.06)) }
        case "nisip": mark(Mark(kind: FX.sigil, p: w3(p, 0.05), r0: 0.6, r1: 3, dur: 2, c: F3(1, 0.85, 0.45), z: 1, spin: -0.6))
        case "totem": impact(.fire, p, 1.2, strong: false)
        case "pana": impact(.lightning, p, 1.6, strong: true)
        case "potir": mark(Mark(kind: FX.sigil, p: w3(p, 0.05), r0: 0.3, r1: 1.7, dur: 1, c: F3(1, 0.12, 0.16), z: 0, spin: 4)); burst(w3(p, 0.7), F3(0.9, 0.08, 0.12), 26, speed: 2.4, size: 0.08, life: 0.7, up: 2.6, e: 0.6)
        case "zaruri": mark(Mark(kind: FX.sigil, p: w3(p, 0.05), r0: 0.4, r1: 1.5, dur: 0.7, c: F3(0.95, 0.9, 0.7), z: 3, spin: 9)); burst(w3(p, 1), F3(0.95, 0.9, 0.8), 14, speed: 2, size: 0.13, life: 0.6, up: 3, e: 0.2)
        case "steaua": for k in 0..<6 { mark(Mark(kind: FX.shaft, p: w3(p, 0) + F3(r(-3, 3), 0, r(-3, 3)), r0: 0.12, r1: 0.25, dur: 0.6, c: F3(1, 0.65, 0.25), a: 0.9, height: 4, delay: Float(k) * 0.12)) }; ringMark(p, F3(1, 0.7, 0.3), 2.2)
        case "scoica": let u = F3(Float(cos(s.hero.facing)), 0, Float(sin(s.hero.facing))); for k in 1...5 { ringMark(p + Vec2.fromAngle(s.hero.facing) * (Double(k) * 1.1), F3(0.4, 0.85, 1), 0.5 + 0.35 * Float(k), dur: 0.45, delay: Float(k) * 0.05); burst(w3(p, 0.2) + u * (Float(k) * 1.1), F3(0.75, 0.95, 1), 7, speed: 2, size: 0.09, life: 0.5, up: 3, e: 0.3) }
        case "fluier": impact(.light, p, 1.6, strong: false); for k in 0..<3 { ringMark(p, F3(1, 0.9, 0.55), 1 + Float(k) * 0.6, dur: 0.5, delay: Float(k) * 0.1) }
        case "panza": impact(.frost, p, R, strong: false)
        case "lumanare": mark(Mark(kind: FX.flame, p: w3(p, 0), r0: 0.5, r1: 0.7, dur: 0.9, c: F3(1, 0.75, 0.3), z: r(0, 9), height: 2)); healing(p, 1.1)
        case "coroana": for k in 0..<9 { let a = Float(k) * 0.698; spike("d_piatra", w3(p, -0.1) + F3(cos(a), 0, sin(a)) * 1.1, 0.5, F4(1, 0.5, 0.35, 0.25), dur: 0.8, delay: Float(k % 3) * 0.05) }
        default: impact(.shadow, p, R, strong: true)
        }
        flashes.append(Flash(p: w3(p, 1), c: Self.relicColor(id), r: 6, t: 0, dur: 0.4, power: 2.6)); addShake(0.2)
    }
    static func relicColor(_ id: String) -> F3 { switch id { case "corn": F3(0.25, 0.9, 0.75); case "toiag": F3(0.6, 0.75, 1); case "cizme": F3(1, 0.85, 0.3); case "inima": F3(0.8, 0.75, 0.7); case "samanta": F3(1, 0.45, 0.12); case "clopot": F3(0.45, 0.9, 1); case "ceasca": F3(0.4, 1, 0.5); case "felinar": F3(1, 0.85, 0.4); case "tolba": F3(0.7, 1, 0.45); case "oglinda", "ulcior": F3(0.7, 0.88, 1); case "ghem": F3(0.6, 1, 0.3); case "toba", "pana": F3(0.6, 0.75, 1); case "carlig", "scoica", "panza": F3(0.4, 0.85, 1); case "nisip", "fluier", "zaruri": F3(1, 0.88, 0.5); case "totem", "steaua", "lumanare", "coroana": F3(1, 0.55, 0.2); case "potir": F3(1, 0.15, 0.2); default: F3(0.8, 0.4, 1) } }

    /// Nivel nou: coroană runică, coloană de lumină, eroul ridică brațele.
    public func celebrate(_ s: GameSim) {
        let p = s.hero.pos, gold = F3(1, 0.74, 0.28); castT = 0.9
        mark(Mark(kind: FX.sigil, p: w3(p, 0.06), r0: 0.3, r1: 2.3, dur: 2, c: gold, a: 1, z: 2, spin: 0.8, hold: 0.7)); mark(Mark(kind: FX.sigil, p: w3(p, 0.07), r0: 0.2, r1: 1.3, dur: 2, c: F3(1, 0.92, 0.6), a: 0.8, z: 1, spin: -1.3, hold: 0.7))
        for k in 0..<7 { let a = Float(k) * 0.8976; mark(Mark(kind: FX.shaft, p: w3(p, 0) + F3(cos(a), 0, sin(a)) * 1.5, r0: 0.16, r1: 0.26, dur: 1.5, c: gold, a: 0.8, z: Float(k), height: 3.2, delay: Float(k) * 0.05, hold: 0.6)) }
        mark(Mark(kind: FX.shaft, p: w3(p, 0), r0: 0.5, r1: 0.9, dur: 1.5, c: gold, a: 0.65, height: 5, hold: 0.6))
        for k in 0..<3 { ringMark(p, gold, 2.4 + Float(k) * 0.8, dur: 0.8, delay: Float(k) * 0.12) }
        for k in 0..<40 { let a = Float(k) * 0.5; mote(w3(p, 0.1 + Float(k) * 0.03) + F3(cos(a), 0, sin(a)) * 0.9, mix(gold, F3(1, 1, 1), r(0, 0.6)), size: 0.09, life: 1.6, up: 1.8) }
        flashes.append(Flash(p: w3(p, 1.4), c: gold, r: 9, t: 0, dur: 1.2, power: 3.4)); addShake(0.15)
    }
    /// Vatra aprinsă: flăcări în coroană, unde de căldură, scântei care urcă.
    func hearthMoment(_ p: Vec2) {
        let c = F3(1, 0.5, 0.12)
        for k in 0..<10 { let a = Float(k) * 0.628; mark(Mark(kind: FX.flame, p: w3(p, 0.1) + F3(cos(a), 0, sin(a)) * 0.95, r0: 0.3, r1: 0.5, dur: 1.1, c: F3(1, 0.36, 0.05), z: Float(k) * 3, height: 1.9, delay: Float(k) * 0.03, hold: 0.55)) }
        mark(Mark(kind: FX.sigil, p: w3(p, 0.06), r0: 0.6, r1: 3.4, dur: 2.2, c: c, a: 0.95, z: 2, spin: 0.5, hold: 0.6)); mark(Mark(kind: FX.shaft, p: w3(p, 0), r0: 0.8, r1: 1.3, dur: 1.5, c: c, a: 0.7, height: 6, hold: 0.5))
        for k in 0..<3 { ringMark(p, F3(1, 0.62, 0.25), 4 + Float(k) * 2, dur: 1, delay: Float(k) * 0.14) }
        burst(w3(p, 0.6), F3(1, 0.55, 0.15), 60, speed: 3.4, size: 0.12, life: 1.3, up: 6.5, e: 1); flashes.append(Flash(p: w3(p, 1.5), c: F3(1, 0.6, 0.25), r: 13, t: 0, dur: 1.1, power: 4)); addShake(0.3)
    }
    /// Cufăr deschis: capacul sare, un semn de raritate se desenează pe sol și lumina iese în evantai.
    func chestMoment(_ p: Vec2, _ rar: Rarity?) {
        let c = rar.map(rarityColor) ?? F3(1, 0.78, 0.3), big = (rar ?? .comun) >= .unic
        mark(Mark(kind: FX.sigil, p: w3(p, 0.05), r0: 0.3, r1: big ? 2 : 1.5, dur: 2, c: c, a: 0.95, z: big ? 2 : rar == .rar ? 1 : 0, spin: 0.9, hold: 0.65))
        for k in 0..<(big ? 7 : 5) { let t = Float(k) / Float(big ? 6 : 4) - 0.5; mark(Mark(kind: FX.shaft, p: w3(p, 0.35), r0: 0.1, r1: 0.3, dur: 1.5, c: c, a: 0.85, z: Float(k) * 2.7, w: t * 1.5, height: big ? 3.6 : 2.7, delay: 0.1 + abs(t) * 0.15, hold: 0.55)) }
        ringMark(p, c, 2.2, dur: 0.5); burst(w3(p, 0.7), c, big ? 36 : 22, speed: 1.8, size: 0.09, life: 1.1, up: 6, e: 1); for _ in 0..<22 { mote(w3(p, 0.5) + F3(r(-0.3, 0.3), 0, r(-0.3, 0.3)), mix(c, F3(1, 1, 1), r(0, 0.5)), size: 0.08, life: 1.5, up: 2) }
        flashes.append(Flash(p: w3(p, 1), c: c, r: 6, t: 0, dur: 1, power: 3.2))
    }
    func bossMoment(_ id: String, _ p: Vec2, _ phase: Int) {
        let c = Self.bossTone(id), intro = phase == 0
        mark(Mark(kind: FX.sigil, p: w3(p, 0.06), r0: 0.8, r1: intro ? 4.6 : 3.8, dur: intro ? 2.6 : 1.8, c: c, a: 0.95, z: 2, spin: intro ? 0.7 : 2.4, hold: 0.65)); for k in 0..<3 { ringMark(p, c, 4 + Float(k) * 2, dur: 0.8, delay: Float(k) * 0.12) }
        for k in 0..<10 { let a = Float(k) * 0.628, q = F3(cos(a), 0, sin(a)) * 2.7; mark(Mark(kind: id == "mesterul" || id == "garbovul" ? FX.flame : FX.shaft, p: w3(p, 0) + q, r0: 0.25, r1: 0.5, dur: 1.2, c: c, a: id == "mesterul" || id == "garbovul" ? 0.85 : 0.42, z: Float(k) * 2, height: 2.4, delay: Float(k) * 0.04)); if !intro { spike(["ocnasul", "stingatorul", "matca", "crivatul"].contains(id) ? "d_cristal" : "d_piatra", w3(p, -0.1) + q * 0.85, r(0.7, 1.1), id == "matca" || id == "crivatul" ? F4(0.5, 0.95, 1.4, 0.1) : id == "stingatorul" ? F4(0.42, 0.24, 0.85, 0) : id == "ocnasul" ? F4(0.72, 0.6, 0.7, 0) : F4(1, 1, 1, 0), dur: 1.3, delay: Float(k) * 0.03) } }
        burst(w3(p, 0.5), theme.floor * 1.1, 50, speed: 5, size: 0.15, life: 1.1, up: 4.5, e: 0, spread: 1); burst(w3(p, 1.5), c, 40, speed: 6, size: 0.13, life: 1, up: 5, e: 0.9); flashes.append(Flash(p: w3(p, 2), c: c, r: 11, t: 0, dur: 0.7, power: 2.4))
    }
    static func bossTone(_ id: String) -> F3 { switch id { case "garbovul": F3(0.55, 1, 0.3); case "matca": F3(0.3, 0.85, 1); case "ocnasul": F3(1, 0.62, 0.7); case "mesterul": F3(1, 0.45, 0.1); case "crivatul": F3(0.55, 0.88, 1); case "regina": F3(1, 0.72, 0.2); case "arhivarul": F3(0.35, 0.95, 0.8); case "ceasornicareasa": F3(0.95, 0.8, 0.45); case "dintaiul": F3(1, 0.3, 0.34); case "gradinarul": F3(0.85, 0.72, 1); default: F3(0.78, 0.4, 1) } }

    func tickEffects(_ dt: Float) {
        castT = max(0, castT - dt)
        for i in marks.indices.reversed() { marks[i].t += dt; if marks[i].t > marks[i].dur + marks[i].delay { marks.swapAt(i, marks.count - 1); marks.removeLast() } }
        for i in spikes.indices.reversed() { spikes[i].t += dt; if spikes[i].t > spikes[i].dur + spikes[i].delay { spikes.swapAt(i, spikes.count - 1); spikes.removeLast() } }
    }
    func drawEffects(_ put: (Int, Affine, F4, F4) -> Void, _ blend: inout [FXVertex], _ add: inout [FXVertex]) {
        for m in marks where m.t >= m.delay {
            let k = (m.t - m.delay) / m.dur, e = 1 - (1 - k) * (1 - k), rad = mix(m.r0, m.r1, e), a = m.a * min(1, k * 9) * (1 - smooth(m.hold, 1, k)), c = F4(m.c.x, m.c.y, m.c.z, a)
            func out(_ f: (inout [FXVertex]) -> Void) { if m.add { f(&add) } else { f(&blend) } }
            switch m.kind {
            case -1: out { ringFlat(&$0, m.p, rad, 0.30 * (1 - k) + 0.04, c) }
            case FX.flat: let u = F3(cos(m.w), 0, sin(m.w)), n = F3(-u.z, 0, u.x) * 0.07; out { tri(&$0, m.p + u * 0.15 - n, m.p + u * 0.15 + n, m.p + u * m.r1 * min(1, k * 14), c) }
            case FX.flame, FX.shaft: // panou vertical întors spre cameră; w = înclinare
                let h = m.height * (m.kind == FX.flame ? 0.6 + 0.4 * min(1, k * 5) : min(1, k * 7)), side = Self.right * rad, u = normalize(F3(0, 1, 0) + Self.right * m.w) * h
                out { quadUV(&$0, m.p - side, m.p + side, m.p + u + side * (m.kind == FX.shaft ? 1.7 : 1), m.p + u - side * (m.kind == FX.shaft ? 1.7 : 1), c, m.kind, v0: 0, v1: 1, z: m.z) }
            case FX.dome: let x = Self.right * rad, y = Self.up * rad, p = m.p + F3(0, m.height * k, 0); out { quadUV(&$0, p - x - y, p + x - y, p + x + y, p - x + y, c, m.kind, v0: -1, v1: 1) }
            default: let x = F3(rad, 0, 0), z = F3(0, 0, rad); out { quadUV(&$0, m.p - x - z, m.p + x - z, m.p + x + z, m.p - x + z, c, m.kind, v0: -1, v1: 1, z: m.kind == FX.disc ? 0 : m.z, w: m.w + m.spin * m.t) }
            }
        }
        for s in spikes where s.t >= s.delay { let k = (s.t - s.delay) / s.dur, g = min(1, k * 7), over = 1 + 0.25 * sin(min(1, k * 7) * .pi), sink = smooth(0.72, 1, k); put(s.mesh, .move(s.p - F3(0, sink * s.scale * 0.8, 0)) * .rotY(s.yaw) * .rotX(s.tilt) * .scale(s.scale * (0.6 + 0.4 * g), s.scale * g * over, s.scale * (0.6 + 0.4 * g)), s.tint, F4(0, sink * 0.7, 0.4, 0)) }
    }
    func quadUV(_ o: inout [FXVertex], _ a: F3, _ b: F3, _ c: F3, _ d: F3, _ k: F4, _ kind: Float, v0: Float, v1: Float, z: Float = 0, w: Float = 0) { let v = [FXVertex(a, k, -1, v0, kind: kind, z: z, w: w), FXVertex(b, k, 1, v0, kind: kind, z: z, w: w), FXVertex(c, k, 1, v1, kind: kind, z: z, w: w), FXVertex(d, k, -1, v1, kind: kind, z: z, w: w)]; o += [v[0], v[1], v[2], v[0], v[2], v[3]] }

    /// Dâra tăieturii: strat larg în culoarea armei, miez dens, muchie albă; runa echipată adaugă o a doua dâră.
    func drawSlashes(_ add: inout [FXVertex], _ blend: inout [FXVertex]) {
        for l in slashes {
            let k = l.t / l.dur, h = Animator.ease(k), fade = 1 - smooth(0.5, 0.95, k), p = w3(l.pos), rev: Float = l.combo == 1 ? 1 : -1
            if k < 0.1 { continue }
            if l.style == "spear" { // împunsătură: con lung, cu inele de șoc
                let u = F3(cos(l.angle), 0, sin(l.angle)), n = F3(-u.z, 0, u.x), b = p + u * 0.25 + F3(0, 0.62, 0), tip = b + u * (l.range * min(1.05, h * 1.2))
                for (w, c, a) in [(Float(0.42), l.c, Float(0.6)), (0.2, l.c, 0.9), (0.07, F3(1, 1, 1), 1)] { let v = [FXVertex(b - n * w, F4(c.x, c.y, c.z, 0), 0, -1, kind: 2), FXVertex(tip - n * w * 0.5, F4(c.x, c.y, c.z, a * fade), 1, -1, kind: 2), FXVertex(tip + n * w * 0.5, F4(c.x, c.y, c.z, a * fade), 1, 1, kind: 2), FXVertex(b + n * w, F4(c.x, c.y, c.z, 0), 0, 1, kind: 2)]; add += [v[0], v[1], v[2], v[0], v[2], v[3]] }
                for q: Float in [0.45, 0.75, 1] where h > q * 0.8 { let c = mix(b, tip, q), s = 0.34 * (1.25 - q) * (0.6 + 0.8 * k), y = F3(0, 1, 0); var pv = c + n * s; for i in 1...12 { let a = Float(i) / 12 * 6.2832, nx = c + n * (s * cos(a)) + y * (s * sin(a)); band(&add, pv, nx, u * 0.035, F4(l.c.x, l.c.y, l.c.z, 0.9 * fade)); pv = nx } }
                continue
            }
            let big: Float = l.combo == 2 ? 1.15 : 1, arcA = l.arc * big, n = reduceEffects ? 12 : 22
            let start = l.angle - rev * arcA / 2, sweep = rev * arcA * h, tail = max(0, h - 0.85)
            func ribbon(_ out: inout [FXVertex], _ ri: Float, _ ro: Float, _ c: F3, _ a: Float, _ seed: Float, lift: Float) {
                func at(_ f: Float, _ rr: Float) -> F3 { let an = start + sweep * f; return p + F3(cos(an) * rr, 0.55 + lift + (l.combo == 2 ? 0.42 * (1 - f) : 0.16 * rev * (f - 0.5)), sin(an) * rr) }
                let k4 = F4(c.x, c.y, c.z, a * fade)
                for q in 0..<n { let x0 = Float(q) / Float(n), x1 = Float(q + 1) / Float(n), f0 = tail + (1 - tail) * x0, f1 = tail + (1 - tail) * x1
                    let v = [FXVertex(at(f0, ri), k4, x0, 0, kind: FX.slash, z: seed), FXVertex(at(f1, ri), k4, x1, 0, kind: FX.slash, z: seed), FXVertex(at(f1, ro), k4, x1, 1, kind: FX.slash, z: seed), FXVertex(at(f0, ro), k4, x0, 1, kind: FX.slash, z: seed)]; out += [v[0], v[1], v[2], v[0], v[2], v[3]] }
            }
            let ro = l.range * big, seed = Float(l.combo) * 7 + l.angle
            ribbon(&blend, ro * 0.35, ro * 1.0, l.c * 0.5, 0.75, seed + 3, lift: -0.03) // umbră colorată, ca dâra să se vadă și pe podea deschisă
            ribbon(&add, ro * 0.35, ro * 1.02, l.c, 0.7, seed, lift: 0)
            ribbon(&add, ro * 0.72, ro * 0.98, mix(l.c, F3(1, 1, 1), 0.25), 0.5, seed + 11, lift: 0.05)
            if let e = l.rune { ribbon(&add, ro * 0.55, ro * 1.14, e, 0.85, seed + 23, lift: 0.12) }
        }
    }
}
