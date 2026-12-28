import Foundation
import VatraCore

public enum Role: Sendable { case body, head, armL, armR, legL, legR, wingL, wingR, spin, float, lid, still, cape, robe, orbit, tentacle }
public enum Gait: Sendable { case biped, blob, flyer, floaty, crawler, crystal, still }
public struct Part: Sendable { public var mesh: Int, joint: F3, role: Role, from = 0, to = 9 }
public struct Model: Sendable {
    public var parts: [Part], gait: Gait, height: Float, hand = F3(0, -0.36, 0.05)
}

/// Toate modelele jocului, sculptate din cod.
public struct ModelLibrary: Sendable {
    public private(set) var meshes: [Mesh] = []
    public internal(set) var models: [String: Model] = [:]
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
        heroes(); weapons(); mobs(); bosses(); objects(); relics(); scenery(); symbols(); alcove(); rebirthPieces(); gearWeapons(); gearHeroes(); gearRelics(); depths(); secretPieces(); secretFolk()
    }

    // MARK: Relicve
    private mutating func relics() {
        let s: Float = 0.06, gold = Vox.bronze(0xE8B050)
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
