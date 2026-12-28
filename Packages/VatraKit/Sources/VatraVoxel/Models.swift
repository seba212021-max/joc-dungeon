import Foundation
import VatraCore

public enum Role: Sendable { case body, head, armL, armR, legL, legR, wingL, wingR, spin, float, lid, still }
public enum Gait: Sendable { case biped, blob, flyer, floaty, crawler, crystal, still }
public struct Part: Sendable { public var mesh: Int, joint: F3, role: Role }
public struct Model: Sendable {
    public var parts: [Part], gait: Gait, height: Float, hand = F3(0, -0.36, 0.05)
}

/// Toate modelele jocului, sculptate din cod.
public struct ModelLibrary: Sendable {
    public private(set) var meshes: [Mesh] = []
    public private(set) var models: [String: Model] = [:]
    public static let shared = ModelLibrary()
    public func model(_ id: String) -> Model { models[id] ?? models["muced"]! }
    public func mesh(_ id: String) -> Int { models[id]!.parts[0].mesh }

    mutating func add(_ m: Mesh) -> Int { meshes.append(m); return meshes.count - 1 }
    /// Construiește o parte: formă, dimensiune voxel, pivot (în voxeli), articulație (în unități de lume).
    mutating func part(_ role: Role, _ w: Int, _ h: Int, _ d: Int, _ s: Float, pivot: F3, joint: F3, _ f: (inout VoxelBuilder) -> Void) -> Part {
        var b = VoxelBuilder(w, h, d); f(&b)
        return Part(mesh: add(b.mesh(size: s, pivot: pivot)), joint: joint, role: role)
    }
    mutating func single(_ id: String, _ w: Int, _ h: Int, _ d: Int, _ s: Float, pivot: F3? = nil, _ f: (inout VoxelBuilder) -> Void) {
        let p = part(.still, w, h, d, s, pivot: pivot ?? F3(Float(w) / 2, 0, Float(d) / 2), joint: .zero, f)
        models[id] = Model(parts: [p], gait: .still, height: Float(h) * s)
    }

    init() {
        var cube = Mesh(); cube.box(F3(repeating: -0.5), F3(repeating: 0.5), color: F3(1, 1, 1))
        models["cub"] = Model(parts: [Part(mesh: add(cube), joint: .zero, role: .still)], gait: .still, height: 1)
        heroes(); weapons(); mobs(); bosses(); objects(); relics()
    }

    // MARK: Umanoid parametric
    struct Look { var cloth: UInt32, trim: UInt32, skin: UInt32, leg: UInt32, eye: UInt32 = 0xFFE9A8, eyeGlow: Float = 0.9 }
    mutating func humanoid(_ id: String, _ l: Look, size s: Float = 0.07, head: (inout VoxelBuilder) -> Void, torso: ((inout VoxelBuilder) -> Void)? = nil, arm: ((inout VoxelBuilder) -> Void)? = nil, wide: Int = 8) {
        let w = Float(wide)
        let legs = [Role.legL, .legR].map { r in
            part(r, 3, 5, 4, s, pivot: F3(1.5, 5, 2), joint: F3((r == .legL ? 2 : -2) * s, 5 * s, 0)) { b in b.box(0, 0, 0, 2, 4, 2, Vox(l.leg)); b.box(0, 0, 0, 2, 0, 3, Vox(l.trim)) }
        }
        let body = part(.body, wide, 8, 6, s, pivot: F3(w / 2, 0, 3), joint: F3(0, 4.5 * s, 0)) { b in
            b.box(0, 0, 0, wide - 1, 7, 5, Vox(l.cloth))
            for y in 0...7 { for (x, z) in [(0, 0), (0, 5), (wide - 1, 0), (wide - 1, 5)] { b[x, y, z] = nil } }
            b.box(0, 1, 0, wide - 1, 1, 5, Vox(l.trim)); for (x, z) in [(0, 0), (0, 5), (wide - 1, 0), (wide - 1, 5)] { b[x, 1, z] = nil }
            b.speckle(Vox(l.trim), 0.04, seed: wide)
            torso?(&b)
        }
        let hd = part(.head, 10, 11, 10, s, pivot: F3(5, 0, 5), joint: F3(0, 12 * s, 0), head)
        let arms = [Role.armL, .armR].map { r in
            part(r, 4, 7, 4, s, pivot: F3(2, 6.5, 2), joint: F3((r == .armL ? 1 : -1) * (w / 2 + 1.2) * s, 11.4 * s, 0)) { b in
                b.box(1, 0, 1, 3, 6, 3, Vox(l.cloth)); b.box(1, 0, 1, 3, 1, 3, Vox(l.skin)); b.box(1, 2, 1, 3, 2, 3, Vox(l.trim)); arm?(&b)
            }
        }
        models[id] = Model(parts: [body, hd] + arms + legs, gait: .biped, height: 21 * s, hand: F3(0, -5.8 * s, 0.6 * s))
    }

    /// Iscar: glugă, eșarfă și un jar care arde în piept.
    private mutating func heroes() {
        let looks: [(String, Look, UInt32, Int)] = [ // stil, culori, glugă, umeri
            ("cloak", Look(cloth: 0xB5432E, trim: 0xE9B15A, skin: 0x7A4B36, leg: 0x3B2B2F), 0xC9512F, 0),
            ("leather", Look(cloth: 0x7B5436, trim: 0xD9A35C, skin: 0x7A4B36, leg: 0x3A2A22), 0x8E6440, 0),
            ("mail", Look(cloth: 0x8794A3, trim: 0x3F6CA8, skin: 0x7A4B36, leg: 0x39424E), 0x4A79B8, 1),
            ("plate", Look(cloth: 0x4A4650, trim: 0xFF8A3C, skin: 0x55505A, leg: 0x2E2B33), 0x5A5561, 2),
            ("hunter", Look(cloth: 0x3F7A4C, trim: 0xD8C27A, skin: 0x7A4B36, leg: 0x33402F), 0x4C9160, 0),
            ("robe", Look(cloth: 0x4B3A8C, trim: 0x74E0E8, skin: 0x7A4B36, leg: 0x2A2350), 0x5B48A6, 0),
            ("salt", Look(cloth: 0xE8CFCB, trim: 0xE58A9B, skin: 0x9A6B62, leg: 0xA8837E), 0xF3E0DC, 2),
        ]
        for (style, l, hood, pads) in looks {
            humanoid("hero_" + style, l, head: { b in
                b.ball(5, 5, 4.8, 4.9, 5.2, 4.9, Vox(hood))
                b.box(4, 9, 0, 5, 10, 2, Vox(hood)); b.box(4, 8, 0, 5, 8, 1, Vox(hood))      // vârful glugii
                b.box(2, 2, 7, 7, 6, 9, nil); b.box(2, 2, 6, 7, 6, 7, Vox(0x1C1418))         // umbra din glugă
                b.box(3, 4, 7, 3, 5, 7, Vox(0xFFD98A, 1)); b.box(6, 4, 7, 6, 5, 7, Vox(0xFFD98A, 1))
                b.box(1, 0, 1, 8, 1, 8, Vox(l.trim)); b.box(2, 0, 9, 7, 0, 9, nil)
            }, torso: { b in
                b.box(3, 3, 5, 4, 5, 5, Vox(0xFFB347, 1)); b[2, 4, 5] = Vox(0xFF6A2A, 0.9); b[5, 4, 5] = Vox(0xFF6A2A, 0.9)
                b.box(1, 0, 0, 6, 0, 0, Vox(hood)); b.box(2, 2, 0, 5, 7, 0, Vox(hood))
            }, arm: { b in if pads > 0 { b.box(0, 5, 0, 3, 6, 3, Vox(l.trim)) }; if pads > 1 { b.box(0, 4, 0, 3, 4, 3, Vox(l.cloth)) } })
        }
    }

    private mutating func weapons() {
        let s: Float = 0.062, steel = Vox(0xC9D4DE), dark = Vox(0x4B4F5A), wood = Vox(0x6E4A2C), gold = Vox(0xE3AE4C)
        single("w_sword", 5, 17, 2, s, pivot: F3(2.5, 2, 1)) { b in b.box(2, 0, 0, 2, 3, 1, wood); b.box(0, 4, 0, 4, 4, 1, gold); b.box(1, 5, 0, 3, 14, 1, steel); b.box(2, 15, 0, 2, 16, 1, steel); b.box(2, 6, 0, 2, 13, 0, Vox(0xF2F8FF)) }
        single("w_axe", 9, 17, 2, s, pivot: F3(4, 3, 1)) { b in b.box(4, 0, 0, 4, 16, 1, wood); b.box(1, 11, 0, 3, 15, 1, steel); b.box(0, 10, 0, 0, 16, 1, Vox(0xEAF1F7)); b.box(5, 12, 0, 6, 14, 1, dark) }
        single("w_hammer", 9, 17, 6, s, pivot: F3(4.5, 3, 3)) { b in b.box(4, 0, 2, 4, 11, 3, wood); b.box(0, 11, 0, 8, 16, 5, dark); b.box(0, 12, 0, 0, 15, 5, Vox(0xFF9A3C, 0.6)); b.box(8, 12, 0, 8, 15, 5, Vox(0xFF9A3C, 0.6)); b.box(3, 11, 0, 5, 16, 5, gold) }
        single("w_daggers", 3, 10, 2, s, pivot: F3(1.5, 1.5, 1)) { b in b.box(1, 0, 0, 1, 2, 1, wood); b.box(0, 3, 0, 2, 3, 1, gold); b.box(1, 4, 0, 1, 9, 1, steel); b.box(0, 4, 0, 0, 7, 1, steel) }
        single("w_spear", 5, 28, 2, s, pivot: F3(2.5, 10, 1)) { b in b.box(2, 0, 0, 2, 21, 1, wood); b.box(1, 22, 0, 3, 25, 1, steel); b.box(2, 26, 0, 2, 27, 1, steel); b.box(0, 21, 0, 4, 21, 1, Vox(0xC8452F)) }
        single("w_scythe", 13, 22, 2, s, pivot: F3(10, 7, 1)) { b in b.box(10, 0, 0, 10, 20, 1, wood); for k in 0..<10 { let y = 20 - (k * k) / 14; b.box(9 - k, y - 1, 0, 9 - k, y + (k < 6 ? 1 : 0), 1, k > 6 ? Vox(0xEAF7E8) : Vox(0xAFC9A8)) } }
        single("w_greatsword", 7, 24, 2, s, pivot: F3(3.5, 3, 1)) { b in b.box(3, 0, 0, 3, 5, 1, wood); b.box(0, 6, 0, 6, 7, 1, dark); b.box(1, 8, 0, 5, 21, 1, steel); b.box(2, 22, 0, 4, 22, 1, steel); b.box(3, 23, 0, 3, 23, 1, steel); b.box(3, 9, 0, 3, 19, 0, Vox(0x7FA6C9)) }
        single("w_pick", 13, 16, 2, s, pivot: F3(6, 3, 1)) { b in b.box(6, 0, 0, 6, 15, 1, wood); for k in 0..<7 { b.box(6 - k, 14 - k / 2, 0, 6 - k, 15 - k / 2, 1, steel); b.box(6 + k, 14 - k / 2, 0, 6 + k, 15 - k / 2, 1, steel) } }
        single("w_torch", 5, 15, 5, s, pivot: F3(2.5, 2.5, 2.5)) { b in b.box(2, 0, 2, 2, 9, 2, wood); b.box(1, 9, 1, 3, 10, 3, dark); b.box(1, 11, 1, 3, 13, 3, Vox(0xFF7A1E, 1)); b.box(2, 12, 2, 2, 14, 2, Vox(0xFFE07A, 1)) }
        single("w_chain", 5, 22, 5, s, pivot: F3(2.5, 1.5, 2.5)) { b in b.box(2, 0, 2, 2, 2, 2, wood); for y in 3..<17 { b[2, y, y % 2 == 0 ? 2 : 1 + (y / 2 % 2) * 2] = steel; b[2, y, 2] = dark }; b.ball(2.5, 19, 2.5, 2.5, 2.5, 2.5, steel) }
        func bow(_ b: inout VoxelBuilder, _ h: Int, _ c: Vox, _ tip: Vox) { for y in 0..<h { let t = Float(y) / Float(h - 1) * 2 - 1; let z = Int((1 - t * t) * 4); b.box(0, y, z, 1, y, z + 1, abs(t) > 0.8 ? tip : c); b[0, y, 0] = Vox(0xE8E2D0) } }
        single("w_bow", 2, 15, 6, s, pivot: F3(1, 7.5, 5)) { b in bow(&b, 15, Vox(0x7B9A4A), gold) }
        single("w_longbow", 2, 21, 6, s, pivot: F3(1, 10.5, 5)) { b in bow(&b, 21, Vox(0x8A5A34), steel) }
        single("w_crossbow", 11, 3, 11, s, pivot: F3(5.5, 1.5, 3)) { b in b.box(5, 1, 0, 5, 1, 10, wood); b.box(4, 0, 0, 6, 0, 5, wood); for x in 0..<11 { b[x, 1, 9 - abs(x - 5) / 2] = steel } }
        single("w_fan", 2, 17, 6, s, pivot: F3(1, 8.5, 5)) { b in bow(&b, 17, Vox(0x3F8FA8), Vox(0xE86FA0)) }
        single("w_sling", 5, 9, 3, s, pivot: F3(2.5, 2, 1.5)) { b in b.box(2, 0, 1, 2, 4, 1, wood); b.box(0, 5, 1, 0, 8, 1, wood); b.box(4, 5, 1, 4, 8, 1, wood); b.box(1, 5, 1, 3, 5, 1, wood); b.box(1, 7, 1, 3, 8, 2, Vox(0xFF7A1E, 1)) }
        single("w_repeater", 5, 5, 12, s, pivot: F3(2.5, 2, 3)) { b in b.box(1, 1, 0, 3, 2, 11, dark); b.box(0, 3, 3, 4, 4, 7, wood); b.box(2, 2, 11, 2, 2, 11, steel) }
    }

    // MARK: Inamici
    private mutating func mobs() {
        let s: Float = 0.07
        // Muced: ciupercă mică, cu picioare scurte și o pălărie moale
        do {
            let cap = part(.head, 13, 8, 13, s, pivot: F3(6.5, 0, 6.5), joint: F3(0, 7.5 * s, 0)) { b in b.ball(6.5, 0, 6.5, 6.5, 7.5, 6.5, Vox(0x6FA64A)); b.speckle(Vox(0xC8E07A), 0.12); b.box(3, 0, 3, 9, 0, 9, Vox(0xE8DDB0)) }
            let body = part(.body, 8, 8, 8, s, pivot: F3(4, 0, 4), joint: F3(0, 2.5 * s, 0)) { b in b.ball(4, 3.5, 4, 3.8, 4.4, 3.6, Vox(0xE0D2A4)); b.box(2, 3, 6, 2, 4, 7, Vox(0x20160F)); b.box(5, 3, 6, 5, 4, 7, Vox(0x20160F)); b[2, 4, 7] = Vox(0xFFF3A0, 0.8); b[5, 4, 7] = Vox(0xFFF3A0, 0.8); b.box(3, 1, 7, 4, 1, 7, Vox(0x5B2B22)) }
            let legs = [Role.legL, .legR].map { r in part(r, 3, 3, 4, s, pivot: F3(1.5, 3, 1.5), joint: F3((r == .legL ? 2 : -2) * s, 3 * s, 0)) { b in b.box(0, 0, 0, 2, 2, 3, Vox(0xB8A878)) } }
            let arms = [Role.armL, .armR].map { r in part(r, 2, 5, 2, s, pivot: F3(1, 4.5, 1), joint: F3((r == .armL ? 4.4 : -4.4) * s, 7 * s, 0)) { b in b.box(0, 0, 0, 1, 4, 1, Vox(0xCDBD8C)) } }
            models["muced"] = Model(parts: [body, cap] + arms + legs, gait: .biped, height: 1.0)
        }
        // Sporar: balon plin cu spori, gata să plesnească
        do {
            let body = part(.body, 13, 13, 13, s, pivot: F3(6.5, 0, 6.5), joint: F3(0, 2 * s, 0)) { b in b.ball(6.5, 6.5, 6.5, 6.2, 6, 6.2, Vox(0x9C4FB0)); b.speckle(Vox(0xFF7AD0, 0.8), 0.14); b.box(4, 6, 11, 4, 8, 12, Vox(0xF4FFB0, 1)); b.box(8, 6, 11, 8, 8, 12, Vox(0xF4FFB0, 1)); b.box(5, 3, 12, 7, 4, 12, Vox(0x2A0F2E)); b.box(5, 11, 5, 7, 12, 7, Vox(0x5B8A3A)) }
            let legs = [Role.legL, .legR].map { r in part(r, 3, 3, 4, s, pivot: F3(1.5, 3, 1.5), joint: F3((r == .legL ? 3 : -3) * s, 3 * s, 0)) { b in b.box(0, 0, 0, 2, 2, 3, Vox(0x5B8A3A)) } }
            models["sporar"] = Model(parts: [body] + legs, gait: .biped, height: 1.05)
        }
        // Pândar: siluetă subțire din nuiele, cu mască de scoarță
        humanoid("pandar", Look(cloth: 0x5D4A33, trim: 0x8FB35A, skin: 0x8A6B45, leg: 0x443524), size: 0.066, head: { b in
            b.box(2, 0, 2, 7, 8, 7, Vox(0x9A774B)); b.box(1, 7, 1, 8, 8, 8, Vox(0x7FA24E)); b.box(3, 3, 7, 3, 5, 8, Vox(0x9BFF6A, 1)); b.box(6, 3, 7, 6, 5, 8, Vox(0x9BFF6A, 1)); b.box(1, 9, 3, 1, 10, 3, Vox(0x7FA24E)); b.box(8, 9, 5, 8, 10, 5, Vox(0x7FA24E)); b.speckle(Vox(0x6E5333), 0.1)
        }, wide: 6)
        // Ciotar: ciot uriaș cu pumni de rădăcini
        do {
            let z: Float = 0.092
            let body = part(.body, 13, 13, 11, z, pivot: F3(6.5, 0, 5.5), joint: F3(0, 3.5 * z, 0)) { b in b.ball(6.5, 5.5, 5.5, 6.4, 7.6, 5.4, Vox(0x6B4A2E)); b.box(0, 11, 0, 12, 12, 10, nil); b.paint(Vox(0xC79A5E)) { _, y, _ in y == 10 }; b.speckle(Vox(0x4F7A35), 0.16); b.box(3, 6, 9, 4, 7, 10, Vox(0xFFC04A, 1)); b.box(8, 6, 9, 9, 7, 10, Vox(0xFFC04A, 1)); b.box(4, 3, 10, 8, 4, 10, Vox(0x20120A)); b.box(2, 11, 6, 2, 12, 6, Vox(0x5C9A3C)); b.box(9, 11, 3, 10, 12, 4, Vox(0x5C9A3C)) }
            let arms = [Role.armL, .armR].map { r in part(r, 6, 11, 6, z, pivot: F3(3, 10, 3), joint: F3((r == .armL ? 8 : -8) * z, 12 * z, 0)) { b in b.box(2, 4, 2, 4, 10, 4, Vox(0x7A5636)); b.box(0, 0, 0, 5, 4, 5, Vox(0x553A22)); b.speckle(Vox(0x4F7A35), 0.12, seed: 3) } }
            let legs = [Role.legL, .legR].map { r in part(r, 5, 4, 6, z, pivot: F3(2.5, 4, 2.5), joint: F3((r == .legL ? 3.4 : -3.4) * z, 4 * z, 0)) { b in b.box(0, 0, 0, 4, 3, 5, Vox(0x4A321E)) } }
            models["ciotar"] = Model(parts: [body] + arms + legs, gait: .biped, height: 1.6)
        }
        // Licurig: insectă cu abdomen luminos
        do {
            let body = part(.body, 7, 7, 11, s, pivot: F3(3.5, 3.5, 5), joint: F3(0, 0.85, 0)) { b in b.ball(3.5, 3.5, 8, 3, 3, 3, Vox(0x3A2F4A)); b.ball(3.5, 3, 3, 3.2, 3, 3.4, Vox(0xFFD23C, 1)); b[1, 4, 10] = Vox(0xFF5A5A, 1); b[5, 4, 10] = Vox(0xFF5A5A, 1); b.box(2, 6, 9, 2, 6, 10, Vox(0x3A2F4A)); b.box(4, 6, 9, 4, 6, 10, Vox(0x3A2F4A)) }
            let wings = [Role.wingL, .wingR].map { r in part(r, 8, 1, 6, s, pivot: F3(r == .wingL ? 0 : 8, 0.5, 3), joint: F3((r == .wingL ? 1.5 : -1.5) * s, 0.85 + 3 * s, 0)) { b in b.box(0, 0, 1, 7, 0, 4, Vox(0xCFEFFF, 0.35)); b.box(2, 0, 0, 6, 0, 5, Vox(0xCFEFFF, 0.35)) } }
            models["licurig"] = Model(parts: [body] + wings, gait: .flyer, height: 1.3)
        }
        // Mâzgă: picătură gelatinoasă cu un miez
        do {
            let body = part(.body, 14, 11, 14, s, pivot: F3(7, 0, 7), joint: .zero) { b in b.ball(7, 2, 7, 7, 8.6, 7, Vox(0x2FA6C4, 0.12)); b.paint(Vox(0x7FE3F2, 0.3)) { x, y, z in y > 7 || hash(x, y, z) < 0.07 }; b.box(4, 4, 12, 5, 6, 13, Vox(0x0C2A3A)); b.box(8, 4, 12, 9, 6, 13, Vox(0x0C2A3A)); b[4, 6, 13] = Vox(0xFFFFFF, 0.8); b[8, 6, 13] = Vox(0xFFFFFF, 0.8) }
            models["mazga"] = Model(parts: [body], gait: .blob, height: 0.85)
        }
        // Clonțar: crab-broască cu cleștele cât corpul
        do {
            let body = part(.body, 13, 7, 10, s, pivot: F3(6.5, 0, 5), joint: F3(0, 3 * s, 0)) { b in b.ball(6.5, 2, 5, 6.4, 5, 5, Vox(0xD8643C)); b.speckle(Vox(0xF5A45C), 0.12); b.box(3, 5, 8, 4, 6, 9, Vox(0xFFF6C0, 0.9)); b.box(8, 5, 8, 9, 6, 9, Vox(0xFFF6C0, 0.9)); b.box(4, 2, 9, 8, 2, 9, Vox(0x3A140E)) }
            let arms = [Role.armL, .armR].map { r in part(r, 6, 6, 9, s, pivot: F3(3, 3, 1), joint: F3((r == .armL ? 7 : -7) * s, 5 * s, 3 * s)) { b in b.box(2, 2, 0, 3, 3, 3, Vox(0xB34A2C)); b.box(0, 0, 3, 5, 2, 8, Vox(0xE8744A)); b.box(0, 4, 4, 5, 5, 8, Vox(0xE8744A)); b.box(1, 3, 3, 4, 4, 4, Vox(0xE8744A)) } }
            let legs = [Role.legL, .legR].map { r in part(r, 4, 4, 8, s, pivot: F3(2, 4, 4), joint: F3((r == .legL ? 5 : -5) * s, 4 * s, 0)) { b in b.box(1, 0, 0, 2, 3, 1, Vox(0x9A3C22)); b.box(1, 0, 6, 2, 3, 7, Vox(0x9A3C22)); b.box(1, 3, 0, 2, 3, 7, Vox(0x9A3C22)) } }
            models["clontar"] = Model(parts: [body] + arms + legs, gait: .crawler, height: 0.8)
        }
        // Scufar: scafandru ruginit cu scut-hublou
        humanoid("scufar", Look(cloth: 0x3E6E7A, trim: 0xC98A3C, skin: 0x2A4A52, leg: 0x2C4C55), size: 0.076, head: { b in
            b.ball(5, 4.6, 5, 4.8, 4.8, 4.8, Vox(0xC98A3C)); b.box(3, 3, 8, 6, 6, 9, Vox(0x7FF0FF, 1)); b.box(4, 9, 4, 5, 10, 5, Vox(0x8A5A24)); b.speckle(Vox(0x4F9A7A), 0.1); b.box(3, 3, 9, 6, 6, 9, Vox(0x7FF0FF, 1))
        })
        single("scut", 11, 13, 2, 0.07, pivot: F3(5.5, 6, 0)) { b in b.ball(5.5, 6.5, 1, 5.5, 6.5, 3, Vox(0x9A6A30)); b.box(3, 4, 1, 7, 8, 1, Vox(0x7FF0FF, 0.6)); b.box(0, 6, 0, 10, 6, 0, Vox(0x6A4720)) }
        // Meduz: clopot plutitor cu tentacule
        do {
            let bell = part(.float, 13, 9, 13, s, pivot: F3(6.5, 0, 6.5), joint: F3(0, 0.75, 0)) { b in b.ball(6.5, 1, 6.5, 6.4, 7.6, 6.4, Vox(0x8A6CF0, 0.25)); b.box(2, 0, 2, 10, 1, 10, nil); b.ball(6.5, 3, 6.5, 3, 3, 3, Vox(0xE8D0FF, 1)); b.speckle(Vox(0xC8B0FF, 0.6), 0.1); b.box(4, 2, 12, 4, 3, 12, Vox(0xFFFFFF, 1)); b.box(8, 2, 12, 8, 3, 12, Vox(0xFFFFFF, 1)) }
            let tent = [Role.legL, .legR].map { r in part(r, 9, 9, 3, s, pivot: F3(4.5, 9, 1.5), joint: F3(0, 0.8, (r == .legL ? 2 : -2) * s)) { b in for x in [0, 4, 8] { for y in 0..<9 { b[x, y, (y / 2 + x) % 3] = Vox(0xB79CFF, 0.4) } } } }
            models["meduz"] = Model(parts: [bell] + tent, gait: .floaty, height: 1.4)
        }
        // Cârtița de Sare
        do {
            let body = part(.body, 11, 10, 13, s, pivot: F3(5.5, 0, 6), joint: F3(0, 1.5 * s, 0)) { b in b.ball(5.5, 4.5, 6, 5.4, 5, 6.4, Vox(0x7A5B66)); b.box(4, 3, 11, 6, 5, 12, Vox(0xF29AA8)); b.box(3, 6, 10, 3, 6, 11, Vox(0xFFFFFF, 0.8)); b.box(7, 6, 10, 7, 6, 11, Vox(0xFFFFFF, 0.8)); for k in 0..<4 { b.box(4, 8, 1 + k * 2, 6, 9, 2 + k * 2, Vox(0xF6DAD6)) } }
            let arms = [Role.armL, .armR].map { r in part(r, 5, 4, 7, s, pivot: F3(2.5, 2, 1), joint: F3((r == .armL ? 6 : -6) * s, 3.5 * s, 2 * s)) { b in b.box(1, 1, 0, 3, 3, 3, Vox(0x6A4C56)); for x in [0, 2, 4] { b.box(x, 0, 3, x, 1, 6, Vox(0xF6E6D8)) } } }
            models["cartita"] = Model(parts: [body] + arms, gait: .crawler, height: 0.8)
        }
        // Cioplitor: miner de piatră cu un coif-berbec
        humanoid("cioplitor", Look(cloth: 0xB59A94, trim: 0x6E4A52, skin: 0x8A706C, leg: 0x7A605C), size: 0.082, head: { b in
            b.box(1, 0, 1, 8, 7, 8, Vox(0xC9ACA4)); b.box(0, 5, 0, 9, 9, 9, Vox(0x6E4A52)); b.box(3, 4, 9, 6, 8, 9, Vox(0xE8D2B0)); b.box(2, 3, 8, 3, 3, 8, Vox(0xFF6A5A, 1)); b.box(6, 3, 8, 7, 3, 8, Vox(0xFF6A5A, 1)); b.speckle(Vox(0xE6CFC8), 0.08)
        }, wide: 10)
        // Vraci Palid: robă lungă, craniu de sare
        humanoid("vraci", Look(cloth: 0xF0DCD6, trim: 0xD0607A, skin: 0xE8C8C0, leg: 0xB08A86), size: 0.072, head: { b in
            b.ball(5, 4, 5, 4, 4.4, 4, Vox(0xFFF4EC)); b.box(3, 3, 8, 3, 4, 8, Vox(0xC22A5A, 1)); b.box(6, 3, 8, 6, 4, 8, Vox(0xC22A5A, 1)); b.box(1, 7, 4, 1, 10, 5, Vox(0xF7B4B4, 0.4)); b.box(8, 7, 4, 8, 10, 5, Vox(0xF7B4B4, 0.4)); b.box(4, 8, 4, 5, 10, 5, Vox(0xF7B4B4, 0.4))
        }, wide: 7)
        // Tăciunar: cărbune viu cu cap de flacără
        humanoid("taciunar", Look(cloth: 0x2B2226, trim: 0xFF6A22, skin: 0xFF8A3A, leg: 0x211A1D), size: 0.072, head: { b in
            b.ball(5, 4, 5, 4.2, 4.4, 4.2, Vox(0x33282C)); b.ball(5, 8, 4.5, 3, 3, 3, Vox(0xFF7A1E, 1)); b.box(4, 8, 4, 5, 10, 5, Vox(0xFFD85A, 1)); b.box(2, 3, 8, 3, 4, 9, Vox(0xFFC040, 1)); b.box(6, 3, 8, 7, 4, 9, Vox(0xFFC040, 1)); b.speckle(Vox(0xFF5A1A, 0.9), 0.06)
        }, wide: 7)
        // Clopotar: poartă un clopot greu în loc de cap
        humanoid("clopotar", Look(cloth: 0x5A2F2A, trim: 0xD9A03C, skin: 0x8A5A3C, leg: 0x3A2220), size: 0.08, head: { b in
            for y in 0..<9 { let r = Float(y) < 2 ? 4.9 : 4.6 - Float(y) * 0.28; b.ball(5, Float(y) + 0.5, 5, r, 0.7, r, Vox(0xC98E30)) }; b.box(4, 9, 4, 5, 10, 5, Vox(0x8A5F1E)); b.box(3, 3, 8, 6, 4, 9, Vox(0xFF6A22, 1)); b.box(1, 1, 1, 8, 1, 8, Vox(0xF0C060)); b.box(4, 0, 4, 5, 0, 5, Vox(0x4A3010))
        }, wide: 9)
        // Umbrar: mantie goală, gheare de umbră
        humanoid("umbrar", Look(cloth: 0x2A1F4A, trim: 0x8A4FE0, skin: 0x4A2F80, leg: 0x1C1433), size: 0.074, head: { b in
            b.ball(5, 4.6, 4.6, 4.4, 5.2, 4.4, Vox(0x33265C)); b.box(3, 2, 7, 6, 6, 9, nil); b.box(3, 2, 6, 6, 6, 7, Vox(0x08040F)); b.box(3, 4, 7, 3, 4, 7, Vox(0xFF5AF0, 1)); b.box(6, 4, 7, 6, 4, 7, Vox(0xFF5AF0, 1)); b.box(4, 9, 1, 5, 10, 3, Vox(0x33265C))
        }, arm: { b in b[1, 0, 3] = Vox(0xD08AFF, 1); b[3, 0, 3] = Vox(0xD08AFF, 1) }, wide: 7)
        // Prismă: cristal viu care se rotește
        do {
            let core = part(.spin, 9, 15, 9, s, pivot: F3(4.5, 7.5, 4.5), joint: F3(0, 0.85, 0)) { b in for y in 0..<15 { let r = 4.4 * (1 - abs(Float(y) - 7) / 8); b.ball(4.5, Float(y) + 0.5, 4.5, max(0.8, r), 0.7, max(0.8, r), Vox(y > 9 ? 0xE89AFF : 0xA04FE8, 0.45)) }; b.speckle(Vox(0xFFE0FF, 1), 0.1) }
            let base = part(.still, 9, 4, 9, s, pivot: F3(4.5, 0, 4.5), joint: .zero) { b in b.ball(4.5, 0, 4.5, 4.5, 3.6, 4.5, Vox(0x3A3060)) }
            models["prisma"] = Model(parts: [core, base], gait: .crystal, height: 1.4)
        }
        // Manechin de paie
        do {
            let body = part(.body, 11, 17, 7, s, pivot: F3(5.5, 0, 3.5), joint: .zero) { b in b.box(5, 0, 3, 5, 5, 3, Vox(0x6E4A2C)); b.box(3, 5, 1, 7, 10, 5, Vox(0xD9B25A)); b.box(0, 8, 3, 10, 9, 3, Vox(0x6E4A2C)); b.ball(5.5, 13.5, 3.5, 3, 3.2, 3, Vox(0xE6C878)); b.box(3, 7, 5, 7, 7, 5, Vox(0xB5432E)); b.box(4, 13, 6, 4, 14, 6, Vox(0x3A2418)); b.box(6, 13, 6, 6, 14, 6, Vox(0x3A2418)); b.speckle(Vox(0xB8903C), 0.1) }
            models["manechin"] = Model(parts: [body], gait: .still, height: 1.25)
        }
        // Oamenii taberei
        humanoid("fierar", Look(cloth: 0x5A4033, trim: 0xE08A3C, skin: 0xB8754F, leg: 0x3A2C28), size: 0.082, head: { b in b.box(2, 0, 2, 7, 7, 7, Vox(0xC4835C)); b.box(2, 0, 6, 7, 3, 8, Vox(0xD8D0C4)); b.box(1, 7, 1, 8, 8, 8, Vox(0x3A2C28)); b.box(3, 5, 7, 3, 5, 7, Vox(0x20140F)); b.box(6, 5, 7, 6, 5, 7, Vox(0x20140F)) }, wide: 10)
        humanoid("negustor", Look(cloth: 0x2F7F7A, trim: 0xF2C14E, skin: 0xC99068, leg: 0x24504E), size: 0.074, head: { b in b.box(2, 0, 2, 7, 6, 7, Vox(0xC99068)); b.box(0, 6, 0, 9, 7, 9, Vox(0xF2C14E)); b.ball(5, 8, 5, 3.6, 2.8, 3.6, Vox(0xD0544A)); b.box(3, 4, 7, 3, 4, 7, Vox(0x20140F)); b.box(6, 4, 7, 6, 4, 7, Vox(0x20140F)); b.box(3, 1, 7, 6, 2, 8, Vox(0x5A3A28)) })
    }

    // MARK: Boși
    private mutating func bosses() {
        // Gârbovul: movilă de rădăcini cu cocoașă de mușchi
        do {
            let z: Float = 0.115
            let body = part(.body, 21, 18, 17, z, pivot: F3(10.5, 0, 8), joint: F3(0, 4 * z, 0)) { b in b.ball(10.5, 7, 7, 10, 9, 7.4, Vox(0x5A4128)); b.ball(10.5, 12, 5, 9, 6, 5.4, Vox(0x5E8F3A)); b.speckle(Vox(0x9CC856), 0.1); b.speckle(Vox(0x3E2C1A), 0.1, seed: 5); b.box(6, 7, 13, 8, 9, 14, Vox(0xB6FF5A, 1)); b.box(12, 7, 13, 14, 9, 14, Vox(0xB6FF5A, 1)); b.box(7, 3, 13, 13, 4, 14, Vox(0x150D07)); for x in [7, 9, 11, 13] { b[x, 4, 14] = Vox(0xE8DDB0) }; for (x, y) in [(4, 16), (10, 17), (16, 15)] { b.box(x, y - 1, 5, x + 1, y, 6, Vox(0x7AF0C8, 1)) } }
            let arms = [Role.armL, .armR].map { r in part(r, 9, 17, 9, z, pivot: F3(4.5, 15, 4.5), joint: F3((r == .armL ? 12 : -12) * z, 16 * z, 0)) { b in b.box(3, 5, 3, 6, 16, 6, Vox(0x6B4E30)); b.ball(4.5, 4, 4.5, 4.6, 4.6, 4.6, Vox(0x4A3420)); b.speckle(Vox(0x6FA64A), 0.14, seed: 2) } }
            let legs = [Role.legL, .legR].map { r in part(r, 7, 5, 8, z, pivot: F3(3.5, 5, 3.5), joint: F3((r == .legL ? 5.5 : -5.5) * z, 5 * z, 0)) { b in b.box(0, 0, 0, 6, 4, 7, Vox(0x3E2C1A)) } }
            models["garbovul"] = Model(parts: [body] + arms + legs, gait: .biped, height: 2.7)
        }
        // Matca Apelor: coroană de coral pe un corp de apă
        do {
            let z: Float = 0.12
            let body = part(.body, 21, 19, 21, z, pivot: F3(10.5, 0, 10.5), joint: .zero) { b in b.ball(10.5, 4, 10.5, 10.4, 13, 10.4, Vox(0x1F7FB0, 0.12)); b.paint(Vox(0x64D8F0, 0.35)) { x, y, q in y > 12 || hash(x, y, q) < 0.06 }; b.ball(10.5, 8, 17, 3.4, 3.4, 4, Vox(0xF6FBFF, 0.7)); b.ball(10.5, 8, 19, 1.8, 1.8, 2.4, Vox(0x0A1F3A)); b.box(6, 2, 19, 14, 3, 20, Vox(0x0A2A40)) }
            let crown = part(.head, 15, 9, 15, z, pivot: F3(7.5, 0, 7.5), joint: F3(0, 15.4 * z, 0)) { b in for k in 0..<8 { let a = Float(k) * .pi / 4, x = Int(7.5 + 5.5 * cos(a)), q = Int(7.5 + 5.5 * sin(a)); b.box(x, 0, q, x, 5 + k % 3, q, Vox(0xFF7F9A)); b[x, 6 + k % 3, q] = Vox(0xFFE0A0, 1); b[x + 1, 3, q] = Vox(0xFF7F9A) }; b.box(3, 0, 3, 11, 0, 11, Vox(0xD85A7A)) }
            let arms = [Role.armL, .armR].map { r in part(r, 6, 13, 6, z, pivot: F3(3, 12, 3), joint: F3((r == .armL ? 10.5 : -10.5) * z, 11 * z, 0)) { b in b.box(1, 3, 1, 4, 12, 4, Vox(0x2A93C4, 0.15)); b.ball(3, 3, 3, 3, 3, 3, Vox(0x7FE3F2, 0.35)) } }
            models["matca"] = Model(parts: [body, crown] + arms, gait: .blob, height: 2.8)
        }
        // Ocnașul Alb: uriaș de sare cu lanțuri și felinar
        do {
            let z: Float = 0.115
            let body = part(.body, 17, 16, 11, z, pivot: F3(8.5, 0, 5.5), joint: F3(0, 7 * z, 0)) { b in b.box(1, 0, 1, 15, 9, 9, Vox(0xE8D0CA)); b.box(0, 8, 0, 16, 15, 10, Vox(0xF6E4DE)); b.speckle(Vox(0xF2A8B0), 0.09); b.speckle(Vox(0xFFFFFF), 0.08, seed: 9); for k in 0..<12 { b[2 + k, 14 - k, 10] = Vox(0x5A5560); b[3 + k, 14 - k, 10] = Vox(0x7A7580) }; b.box(0, 0, 0, 16, 1, 10, Vox(0x5A3A40)) }
            let head = part(.head, 9, 9, 9, z, pivot: F3(4.5, 0, 4.5), joint: F3(0, 22 * z, 1 * z)) { b in b.box(1, 0, 1, 7, 6, 7, Vox(0xFFF2EC)); b.box(0, 6, 0, 8, 7, 8, Vox(0x6E4A52)); b.box(3, 7, 7, 5, 8, 8, Vox(0xFFC050, 1)); b.box(2, 3, 8, 3, 3, 8, Vox(0xFF3A4A, 1)); b.box(5, 3, 8, 6, 3, 8, Vox(0xFF3A4A, 1)); b.box(2, 3, 7, 6, 3, 7, Vox(0x3A1A20)); b[2, 3, 7] = Vox(0xFF3A4A, 1); b[6, 3, 7] = Vox(0xFF3A4A, 1) }
            let arms = [Role.armL, .armR].map { r in part(r, 7, 16, 7, z, pivot: F3(3.5, 14.5, 3.5), joint: F3((r == .armL ? 11 : -11) * z, 21 * z, 0)) { b in b.box(1, 4, 1, 5, 15, 5, Vox(0xEAD2CC)); b.box(0, 0, 0, 6, 4, 6, Vox(0xD8B4AE)); b.box(0, 5, 0, 6, 6, 6, Vox(0x5A5560)) } }
            let legs = [Role.legL, .legR].map { r in part(r, 7, 8, 7, z, pivot: F3(3.5, 8, 3.5), joint: F3((r == .legL ? 4.5 : -4.5) * z, 8 * z, 0)) { b in b.box(0, 0, 0, 6, 7, 6, Vox(0xC9A09A)); b.box(0, 0, 0, 6, 1, 6, Vox(0x5A3A40)) } }
            models["ocnasul"] = Model(parts: [body, head] + arms + legs, gait: .biped, height: 3.3, hand: F3(0, -12.5 * z, 0))
        }
        // Meșterul Zgură: armură de fontă, vene de lavă
        do {
            let z: Float = 0.118
            let body = part(.body, 19, 17, 13, z, pivot: F3(9.5, 0, 6.5), joint: F3(0, 6 * z, 0)) { b in b.ball(9.5, 8, 6.5, 9.4, 9, 6.5, Vox(0x37303A)); b.speckle(Vox(0xFF6A1E, 1), 0.08); b.box(6, 5, 11, 12, 10, 12, Vox(0x1C171E)); b.box(7, 6, 12, 11, 9, 12, Vox(0xFF8A2A, 1)); b.box(8, 7, 12, 10, 8, 12, Vox(0xFFE07A, 1)); b.box(0, 12, 2, 4, 16, 10, Vox(0x4A424E)); b.box(14, 12, 2, 18, 16, 10, Vox(0x4A424E)) }
            let head = part(.head, 9, 9, 9, z, pivot: F3(4.5, 0, 4.5), joint: F3(0, 21.5 * z, 2 * z)) { b in b.box(1, 0, 1, 7, 6, 7, Vox(0x4A424E)); b.box(2, 3, 8, 6, 4, 8, Vox(0xFFB040, 1)); b.box(2, 3, 7, 6, 4, 7, Vox(0xFFB040, 1)); b.box(0, 5, 3, 0, 8, 4, Vox(0x2A242C)); b.box(8, 5, 3, 8, 8, 4, Vox(0x2A242C)); b.ball(4.5, 7, 4.5, 2.4, 2, 2.4, Vox(0xFF6A1E, 1)) }
            let arms = [Role.armL, .armR].map { r in part(r, 8, 16, 8, z, pivot: F3(4, 14.5, 4), joint: F3((r == .armL ? 12.5 : -12.5) * z, 20 * z, 0)) { b in b.box(2, 4, 2, 5, 15, 5, Vox(0x3C343E)); b.box(0, 0, 0, 7, 5, 7, Vox(0x4A424E)); b.speckle(Vox(0xFF6A1E, 1), 0.07, seed: 4) } }
            let legs = [Role.legL, .legR].map { r in part(r, 7, 7, 8, z, pivot: F3(3.5, 7, 3.5), joint: F3((r == .legL ? 5 : -5) * z, 7 * z, 0)) { b in b.box(0, 0, 0, 6, 6, 7, Vox(0x2A242C)) } }
            models["mesterul"] = Model(parts: [body, head] + arms + legs, gait: .biped, height: 3.4, hand: F3(0, -12.5 * z, 0))
        }
        // Stingătorul: siluetă înaltă, coroană de cristal, felinar stins în piept
        do {
            let z: Float = 0.108
            let body = part(.float, 17, 24, 13, z, pivot: F3(8.5, 0, 6.5), joint: F3(0, 3 * z, 0)) { b in for y in 0..<24 { let t = Float(y) / 23, r = 7.6 - 4.2 * t + (y > 17 ? Float(y - 17) * 0.55 : 0); b.ball(8.5, Float(y) + 0.5, 6.5, r, 0.7, min(6.4, r * 0.8), Vox(y % 7 == 3 ? 0x3E2A78 : 0x1D1438)) }; b.speckle(Vox(0x9A5CFF, 0.9), 0.03); for x in 0..<17 where x % 3 == 1 { b.box(x, 0, 0, x, 1 + x % 2, 12, nil) }; b.ball(8.5, 15, 10, 2, 2.6, 2, Vox(0xE070FF, 1)) }
            let head = part(.head, 13, 14, 11, z, pivot: F3(6.5, 0, 5.5), joint: F3(0, 26.5 * z, 0)) { b in b.ball(6.5, 4, 5.5, 4, 4.4, 4, Vox(0x120B26)); b.box(4, 3, 8, 5, 4, 9, Vox(0xFF7AF6, 1)); b.box(7, 3, 8, 8, 4, 9, Vox(0xFF7AF6, 1)); for (x, h) in [(1, 9), (3, 12), (6, 13), (9, 12), (11, 9)] { b.box(x, 6, 5, x, h, 5, Vox(0xB46CFF, 0.8)); b[x, h, 5] = Vox(0xFFD0FF, 1) }; b.box(1, 6, 4, 11, 7, 6, Vox(0x4A2F8A)) }
            let arms = [Role.armL, .armR].map { r in part(r, 5, 17, 5, z, pivot: F3(2.5, 16, 2.5), joint: F3((r == .armL ? 7.5 : -7.5) * z, 24 * z, 0)) { b in b.box(1, 4, 1, 3, 16, 3, Vox(0x2A1D52)); for x in [0, 2, 4] { b.box(x, 0, 2, x, 4, 2, Vox(0xC88AFF, 0.9)) } } }
            models["stingatorul"] = Model(parts: [body, head] + arms, gait: .floaty, height: 4.0, hand: F3(0, -14 * z, 0))
        }
        single("w_boss_pick", 23, 26, 4, 0.115, pivot: F3(11.5, 6, 2)) { b in b.box(11, 0, 1, 12, 25, 2, Vox(0x5A3A2C)); for k in 0..<11 { b.box(11 - k, 22 - k / 2, 1, 11 - k, 25 - k / 2, 2, Vox(0x9AA4B0)); b.box(12 + k, 22 - k / 2, 1, 12 + k, 25 - k / 2, 2, Vox(0x9AA4B0)) } }
        single("w_boss_hammer", 13, 26, 11, 0.118, pivot: F3(6.5, 6, 5.5)) { b in b.box(6, 0, 5, 7, 18, 6, Vox(0x3A2A28)); b.box(0, 17, 0, 12, 25, 10, Vox(0x2E2830)); b.box(0, 19, 0, 0, 23, 10, Vox(0xFF8A2A, 1)); b.box(12, 19, 0, 12, 23, 10, Vox(0xFF8A2A, 1)); b.speckle(Vox(0xFF6A1E, 1), 0.05) }
    }

    // MARK: Obiecte
    private mutating func objects() {
        let s: Float = 0.07
        func chest(_ id: String, _ wood: UInt32, _ band: UInt32, _ glow: Float) {
            let base = part(.still, 14, 7, 10, s, pivot: F3(7, 0, 5), joint: .zero) { b in b.box(0, 0, 0, 13, 6, 9, Vox(wood)); b.box(1, 3, 1, 12, 6, 8, Vox(0xFFD25A, 0.7)); b.box(1, 6, 1, 12, 6, 8, nil); for x in [0, 13] { b.box(x, 0, 0, x, 6, 0, Vox(band)); b.box(x, 0, 9, x, 6, 9, Vox(band)) }; b.box(0, 0, 0, 13, 0, 9, Vox(band)) }
            let lid = part(.lid, 14, 5, 10, s, pivot: F3(7, 0, 0), joint: F3(0, 7 * s, -5 * s)) { b in b.box(0, 0, 0, 13, 3, 9, Vox(wood)); b.box(0, 4, 1, 13, 4, 8, Vox(wood)); b.box(1, 0, 1, 12, 1, 8, nil); for x in [0, 13] { b.box(x, 0, 0, x, 3, 9, Vox(band)) }; b.box(6, 0, 9, 7, 2, 9, Vox(0xFFE08A, glow)) }
            models[id] = Model(parts: [base, lid], gait: .still, height: 0.8)
        }
        chest("cufar", 0x8A5A30, 0xD9A03C, 0.5); chest("cufar_secret", 0x4A3A7A, 0x7FF0E0, 1)
        single("lada", 11, 11, 11, s) { b in b.box(0, 0, 0, 10, 10, 10, Vox(0x9A6B3C)); b.box(1, 1, 0, 9, 9, 10, Vox(0xB9854C)); b.box(0, 1, 1, 10, 9, 9, Vox(0xB9854C)); for k in 1..<10 { b[k, k, 10] = Vox(0x7A5230); b[k, k, 0] = Vox(0x7A5230); b[10, k, k] = Vox(0x7A5230); b[0, k, k] = Vox(0x7A5230) }; b.box(1, 10, 1, 9, 10, 9, Vox(0xB9854C)); b.box(1, 10, 5, 9, 10, 5, Vox(0x7A5230)) }
        single("vatra", 22, 9, 22, 0.085) { b in
            b.ball(11, 0, 11, 11, 5.5, 11, Vox(0x7A7078)); b.speckle(Vox(0x5C545C), 0.2); b.ball(11, 6, 11, 8, 4.5, 8, nil); b.ball(11, 0, 11, 8, 2.4, 8, Vox(0x2A2024))
            for k in 0..<8 { let a = Float(k) * .pi / 4; let x = Int(11 + 9 * cos(a)), z = Int(11 + 9 * sin(a)); b.box(x - 1, 3, z - 1, x, 6 + k % 2, z, Vox(0x948A92)) }
            b.box(6, 2, 10, 15, 3, 11, Vox(0x5A3A24)); b.box(10, 3, 6, 11, 4, 15, Vox(0x6E4A2C))
        }
        single("jar", 12, 5, 12, 0.085) { b in b.ball(6, 0, 6, 5.6, 4.4, 5.6, Vox(0xFF6A1E, 1)); b.speckle(Vox(0xFFD85A, 1), 0.35) }
        single("portal", 18, 25, 4, 0.085) { b in for k in 0..<40 { let a = Float(k) / 40 * 2 * .pi; let x = Int(9 + 7.6 * cos(a)), y = Int(12.5 + 11 * sin(a)); b.box(x - 1, max(0, y - 1), 0, x, max(0, y), 3, k % 5 == 0 ? Vox(0xFFC45A, 1) : Vox(0x6A5F78)) } }
        single("portal_miez", 14, 21, 1, 0.085, pivot: F3(7, -2, 0.5)) { b in for y in 0..<21 { for x in 0..<14 { let a = (Float(x) - 6.5) / 6.6, c = (Float(y) - 10) / 10; if a * a + c * c < 1 { b[x, y, 0] = Vox(hash(x / 2, y / 2) > 0.5 ? 0xFFB04A : 0xFF7A3A, 1) } } } }
        single("harta", 20, 11, 14, s) { b in for (x, z) in [(1, 1), (18, 1), (1, 12), (18, 12)] { b.box(x, 0, z, x, 7, z, Vox(0x5A3A24)) }; b.box(0, 8, 0, 19, 8, 13, Vox(0x7A5230)); b.box(2, 9, 2, 17, 9, 11, Vox(0xE8D4A0)); for (x, z) in [(4, 4), (7, 8), (11, 5), (14, 9)] { b[x, 10, z] = Vox(0xE0482E, 0.7) }; b.box(5, 9, 5, 13, 9, 5, Vox(0x9A7A4A)) }
        single("nicovala", 14, 9, 8, s) { b in b.box(3, 0, 1, 10, 1, 6, Vox(0x4A4650)); b.box(5, 2, 2, 8, 4, 5, Vox(0x3A3640)); b.box(1, 5, 1, 12, 7, 6, Vox(0x5C5864)); b.box(12, 6, 3, 13, 7, 4, Vox(0x5C5864)); b.box(3, 8, 3, 9, 8, 4, Vox(0xFF8A2A, 1)) }
        single("taraba", 26, 22, 14, 0.08) { b in for x in [0, 25] { for z in [0, 13] { b.box(x, 0, z, x, 18, z, Vox(0x6E4A2C)) } }; b.box(0, 7, 4, 25, 8, 13, Vox(0x9A6B3C)); for x in 0..<26 { let c = Vox(x / 3 % 2 == 0 ? 0xD0544A : 0xF4E6C8); for z in 0..<14 { b[x, 18 + (z < 7 ? z / 3 : (13 - z) / 3), z] = c } }; for (x, c) in [(4, 0x7FE3F2), (10, 0xFFC04A), (16, 0xC77BFF), (21, 0x7FE07A)] as [(Int, UInt32)] { b.box(x, 9, 8, x + 1, 11, 9, Vox(c, 0.6)) } }
        single("cort", 30, 20, 26, 0.09) { b in for z in 0..<26 { for y in 0..<20 { let half = 15 - y * 3 / 4; if half > 0 { b[15 - half, y, z] = Vox(z % 8 < 4 ? 0xC9512F : 0xE8D4A0); b[14 + half, y, z] = Vox(z % 8 < 4 ? 0xC9512F : 0xE8D4A0); if y == 19 { b.box(15 - half, y, z, 14 + half, y, z, Vox(0x8A3A22)) } } } }; for y in 0..<19 { let half = 14 - y * 3 / 4; b.box(15 - half, y, 0, 14 + half, y, 0, Vox(0xB8A070)) } }
        // Pradă
        single("moneda", 6, 6, 2, 0.05, pivot: F3(3, 3, 1)) { b in b.ball(3, 3, 1, 3, 3, 2, Vox(0xFFCF4A, 0.45)); b.box(2, 2, 0, 3, 3, 1, Vox(0xFFF0A0, 0.8)) }
        single("inima", 9, 8, 4, 0.05, pivot: F3(4.5, 4, 2)) { b in b.ball(2.5, 5.5, 2, 2.5, 2.5, 2, Vox(0xFF4A5A, 0.6)); b.ball(6.5, 5.5, 2, 2.5, 2.5, 2, Vox(0xFF4A5A, 0.6)); for y in 0..<5 { b.box(4 - y, y, 1, 4 + y, y, 2, Vox(0xFF4A5A, 0.6)) }; b[2, 6, 3] = Vox(0xFFFFFF, 0.9) }
        single("sageti", 5, 12, 3, 0.05, pivot: F3(2.5, 6, 1.5)) { b in for x in [0, 2, 4] { b.box(x, 1, 1, x, 9, 1, Vox(0xA87A48)); b.box(x, 10, 1, x, 11, 1, Vox(0xDCE6EE)); b.box(x, 0, 0, x, 1, 2, Vox(0xE05A3A)) }; b.box(0, 5, 1, 4, 5, 1, Vox(0x5A3A24)) }
        single("esenta", 4, 5, 4, 0.05, pivot: F3(2, 2.5, 2)) { b in b.ball(2, 2.5, 2, 2, 2.5, 2, Vox(0x7FF0FF, 1)) }
        single("relicva", 9, 11, 9, 0.055, pivot: F3(4.5, 5.5, 4.5)) { b in b.ball(4.5, 5.5, 4.5, 3.4, 3.4, 3.4, Vox(0x7FF0E0, 1)); b.box(1, 1, 4, 7, 1, 4, Vox(0xE3AE4C)); b.box(1, 9, 4, 7, 9, 4, Vox(0xE3AE4C)); b.box(1, 1, 4, 1, 9, 4, Vox(0xE3AE4C)); b.box(7, 1, 4, 7, 9, 4, Vox(0xE3AE4C)); b.box(4, 10, 4, 4, 10, 4, Vox(0xE3AE4C)) }
        for (id, c) in [("comun", 0xC9D4DE), ("rar", 0x5AB0FF), ("unic", 0xFFA02E)] as [(String, UInt32)] {
            single("prada_" + id, 8, 9, 8, 0.055, pivot: F3(4, 4.5, 4)) { b in b.ball(4, 3.5, 4, 4, 3.6, 4, Vox(0x8A5F38)); b.box(3, 6, 3, 4, 8, 4, Vox(0x8A5F38)); b.box(2, 6, 2, 5, 6, 5, Vox(c, 0.8)); b.box(3, 2, 7, 4, 4, 7, Vox(c, 1)) }
        }
        single("sageata", 1, 1, 9, 0.06, pivot: F3(0.5, 0.5, 6)) { b in b.box(0, 0, 0, 0, 0, 6, Vox(0xB98A54)); b.box(0, 0, 7, 0, 0, 8, Vox(0xF0F6FC, 0.6)); b[0, 0, 0] = Vox(0xE05A3A, 0.5) }
        single("sfera", 7, 7, 7, 0.07, pivot: F3(3.5, 3.5, 3.5)) { b in b.ball(3.5, 3.5, 3.5, 3.5, 3.5, 3.5, Vox(0xFFFFFF, 0.9)) }
        single("licar", 7, 9, 7, 0.05, pivot: F3(3.5, 4.5, 3.5)) { b in b.box(1, 1, 1, 5, 6, 5, Vox(0xFFE08A, 1)); b.box(0, 0, 0, 6, 0, 6, Vox(0xE3AE4C)); b.box(0, 7, 0, 6, 7, 6, Vox(0xE3AE4C)); b.box(3, 8, 3, 3, 8, 3, Vox(0xE3AE4C)); b.box(2, 3, 5, 2, 4, 6, Vox(0x3A2418)); b.box(4, 3, 5, 4, 4, 6, Vox(0x3A2418)) }
        single("bariera", 14, 26, 3, 0.0715) { b in for y in 0..<26 { for x in 0..<14 where (x + y) % 4 < 2 { b[x, y, 1] = Vox((x / 2 + y / 3) % 3 == 0 ? 0xFFD07A : 0xFF7A3A, 1) } }; b.box(0, 0, 0, 0, 25, 2, Vox(0x4A424E)); b.box(13, 0, 0, 13, 25, 2, Vox(0x4A424E)) }
    }

    // MARK: Relicve
    private mutating func relics() {
        let s: Float = 0.06, gold = Vox(0xE3AE4C)
        single("r_corn", 14, 11, 5, s) { b in for k in 0..<12 { let r = 0.9 + Float(k) * 0.17, t = Float(k) / 11; b.ball(Float(k) + 1, 8.5 - 5.5 * sin(t * 2.4) * (1 - t * 0.25), 2.5, r, r, r, k % 4 == 2 ? gold : Vox(0xE8DCC0)) }; b.box(12, 3, 1, 13, 8, 3, gold); b.paint(Vox(0x9FFFE8, 0.6)) { x, _, z in x == 13 && z == 2 } }
        single("r_toiag", 9, 16, 5, s) { b in b.box(4, 0, 2, 4, 10, 2, Vox(0x6E4A2C)); b.ball(4.5, 12.5, 2.5, 2.6, 2.6, 2.4, Vox(0x7FA0FF, 1)); for (x, y) in [(1, 9), (0, 11), (0, 13), (1, 15), (7, 9), (8, 11), (8, 13), (7, 15)] { b[x, y, 2] = gold }; b.box(2, 8, 2, 6, 8, 2, gold) }
        single("r_cizme", 13, 11, 7, s) { b in for x in [0, 7] { b.box(x, 0, 0, x + 4, 1, 6, Vox(0x5A3420)); b.box(x, 2, 0, x + 4, 3, 5, Vox(0x9A5A30)); b.box(x, 4, 0, x + 4, 9, 3, Vox(0x9A5A30)); b.box(x, 10, 0, x + 4, 10, 3, gold); b.box(x, 2, 6, x + 4, 2, 6, Vox(0xFFD24A, 1)); b.box(x + 1, 6, 4, x + 3, 7, 4, Vox(0xFFD24A, 1)) } }
        single("r_inima", 11, 10, 6, s) { b in b.ball(3, 6.8, 3, 3, 3, 2.8, Vox(0x9A949E)); b.ball(8, 6.8, 3, 3, 3, 2.8, Vox(0x9A949E)); for y in 0..<6 { b.box(5 - y, y, 1, 5 + y, y, 4, Vox(0x847E8A)) }; for (x, y) in [(5, 2), (5, 3), (4, 4), (5, 5), (6, 6), (5, 7), (3, 6), (2, 7), (7, 7)] { b[x, y, 5] = Vox(0xFFB04A, 1); b[x, y, 4] = Vox(0xFFB04A, 1) } }
        single("r_samanta", 10, 12, 10, s) { b in b.ball(5, 5, 5, 4.8, 5, 4.8, Vox(0x3A2A2A)); b.speckle(Vox(0xFF7A1E, 1), 0.28); b.box(4, 9, 4, 5, 10, 5, Vox(0x6E8A3A)); b.box(5, 11, 4, 7, 11, 5, Vox(0x8AB04A)) }
        single("r_clopot", 11, 12, 11, s) { b in for y in 2..<10 { let r = y < 4 ? 5.4 : 4.6 - Float(y) * 0.2; b.ball(5.5, Float(y) + 0.5, 5.5, r, 0.7, r, y == 3 ? Vox(0xE8FBFF, 0.7) : Vox(0x7FCFE8)) }; b.box(5, 10, 5, 5, 11, 5, gold); b.box(4, 0, 4, 6, 2, 6, Vox(0xD8F6FF, 0.9)) }
        single("r_ceasca", 11, 12, 11, s) { b in b.box(3, 0, 3, 7, 0, 7, gold); b.box(5, 1, 5, 5, 4, 5, gold); b.ball(5.5, 8.5, 5.5, 5, 4.2, 5, gold); b.box(0, 10, 0, 10, 11, 10, nil); b.ball(5.5, 9.4, 5.5, 4, 1.2, 4, Vox(0x6AF08A, 1)); b.box(5, 10, 5, 5, 11, 5, Vox(0xB8FFC8, 1)) }
        single("r_felinar", 9, 14, 9, s) { b in b.box(1, 0, 1, 7, 1, 7, gold); b.box(2, 2, 2, 6, 8, 6, Vox(0xFFD98A, 1)); for (x, z) in [(1, 1), (7, 1), (1, 7), (7, 7)] { b.box(x, 2, z, x, 8, z, Vox(0x5A4030)) }; b.box(1, 9, 1, 7, 10, 7, gold); b.box(3, 11, 4, 5, 13, 4, Vox(0x5A4030)); b[4, 11, 4] = nil; b[4, 12, 4] = nil; b[3, 5, 7] = Vox(0x4A2A14); b[5, 5, 7] = Vox(0x4A2A14); b[3, 5, 6] = Vox(0x4A2A14); b[5, 5, 6] = Vox(0x4A2A14) }
        single("r_tolba", 8, 15, 6, s) { b in b.box(1, 0, 1, 6, 9, 4, Vox(0x7B5436)); b.box(1, 8, 1, 6, 9, 4, gold); b.box(1, 3, 1, 6, 3, 4, Vox(0x5A3A24)); for (x, h) in [(1, 13), (3, 14), (5, 12), (6, 14)] { b.box(x, 10, 2, x, h - 2, 2, Vox(0xC89A60)); b.box(x, h - 2, 2, x, h, 3, Vox(x % 2 == 0 ? 0xE05A3A : 0x8AF05A, 0.4)) } }
        single("r_gheara", 12, 12, 5, s) { b in b.box(1, 0, 1, 10, 3, 4, Vox(0x33265C)); b.box(1, 3, 1, 10, 3, 4, Vox(0x8A4FE0)); for (i, x) in [1, 4, 7, 10].enumerated() { for y in 4..<(10 + (i == 1 || i == 2 ? 2 : 0)) { b[x + (y > 8 ? (i < 2 ? 1 : -1) : 0), y, 2] = Vox(y > 7 ? 0xF0C8FF : 0xB06CFF, 0.8) } } }
        single("r_vartej", 13, 13, 9, s) { b in for y in 0..<13 { let r = 1.2 + Float(y) * 0.42; for k in 0..<40 { let a = Float(k) / 40 * 6.283; if (k + y * 4) % 14 < 9 { b[Int(6.5 + r * cos(a)), y, Int(4.5 + r * 0.65 * sin(a))] = Vox(y % 3 == 0 ? 0xD8C8E0 : 0x8A7A98, y % 3 == 0 ? 0.4 : 0) } } } }
        single("r_potiune", 9, 13, 9, s) { b in b.ball(4.5, 4.5, 4.5, 4.4, 4.6, 4.4, Vox(0xFF4A5E, 0.5)); b.paint(Vox(0xFFB0B8, 0.7)) { x, y, z in y > 6 || (x == 2 && y > 3 && y < 7) }; b.box(3, 8, 3, 5, 10, 5, Vox(0xD8E8F0)); b.box(3, 11, 3, 5, 12, 5, Vox(0x8A5A34)); b.box(3, 9, 3, 5, 9, 5, gold) }
        single("r_ochi", 13, 11, 9, s) { b in b.ball(6.5, 5.5, 4, 6.4, 5.2, 4, Vox(0x3A2A66)); b.ball(6.5, 5.5, 6, 4.4, 3.4, 2.6, Vox(0xF4ECFF, 0.5)); b.ball(6.5, 5.5, 8, 2, 2.2, 1.5, Vox(0xC040FF, 1)); b[6, 5, 8] = Vox(0x10041C); b[6, 6, 8] = Vox(0x10041C) }
    }
}
