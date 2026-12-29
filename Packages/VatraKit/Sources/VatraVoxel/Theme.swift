import Foundation
import VatraCore

/// Identitatea vizuală a unei zone: materiale, culori de lumină, ceață și gradare.
public struct Theme: Sendable {
    /// Culori medii, pentru particule, hărți și decor nou.
    public var floor: F3, floorAlt: F3, wall: F3, wallTop: F3
    public var accent: F3, light: F3, liquid: F3
    public var base: Layer, patch: Layer, path: Layer, walls: Layer, wallsAlt: Layer, top: Layer, trim: Layer
    public var trimTint: F3, liquidLayer = Layer.liquid
    public var sun: F3, sunPower: Float, sky: F3, ground: F3
    public var fog: F3, fogDensity: Float, abyss: F3, mist: F3, mistAmount: Float
    public var shade: F3, glow: F3, caustics: Float = 0, heat: Float = 0
    public var liquidGlow: Float, wallHeight: Float, patchiness: Float = 0.5
    /// Culoarea steagurilor și a covoarelor.
    public var cloth: UInt32 = 0x9C3A2C, clothTrim: UInt32 = 0xE0A850

    /// Zonele poveștii, în ordine.
    public static let zones = ["galerii", "cisterne", "ocna", "forja", "bolta", "ghetar", "stup", "arhiva", "orologiu", "inima"]
    public static func of(_ zone: String) -> Theme {
        switch zone {
        case "galerii":
            Theme(floor: hex(0x86785C), floorAlt: hex(0x5C8456), wall: hex(0x74807A), wallTop: hex(0x567E5C), accent: hex(0x7AF0C8), light: hex(0x6FF2C0), liquid: hex(0x37A58C),
                  base: .flagstone, patch: .moss, path: .dirt, walls: .stone, wallsAlt: .ivy, top: .moss, trim: .stone, trimTint: F3(1, 1, 0.94),
                  sun: hex(0xFFE4A8), sunPower: 0.95, sky: hex(0x4C7C88), ground: hex(0x2A3A30), fog: hex(0x2A5248), fogDensity: 0.72, abyss: hex(0x0E2621), mist: hex(0x7FB8A0), mistAmount: 0.42,
                  shade: F3(0.80, 1.0, 1.02), glow: F3(1.06, 1.02, 0.90), liquidGlow: 0.25, wallHeight: 2.6, patchiness: 0.52, cloth: 0xB0602C, clothTrim: 0xF0D080)
        case "cisterne":
            Theme(floor: hex(0x72909C), floorAlt: hex(0x587E92), wall: hex(0x5A7688), wallTop: hex(0x86AAB6), accent: hex(0x5CE0FF), light: hex(0x55CFFF), liquid: hex(0x1FA8E0),
                  base: .tiles, patch: .algae, path: .cobble, walls: .wetBrick, wallsAlt: .brick, top: .tiles, trim: .brick, trimTint: F3(1.0, 1.0, 1.0),
                  sun: hex(0xD4EEFF), sunPower: 0.95, sky: hex(0x4C82AC), ground: hex(0x1E4458), fog: hex(0x15405A), fogDensity: 0.8, abyss: hex(0x061C2B), mist: hex(0x5FA8C8), mistAmount: 0.45,
                  shade: F3(0.78, 0.94, 1.14), glow: F3(0.98, 1.03, 1.02), caustics: 1.0, liquidGlow: 0.55, wallHeight: 2.8, patchiness: 0.42, cloth: 0x1F5C86, clothTrim: 0xBFE8F0)
        case "ocna":
            Theme(floor: hex(0x7A5A6C), floorAlt: hex(0x8A6C7C), wall: hex(0x745468), wallTop: hex(0x94788A), accent: hex(0xFF9FB4), light: hex(0xFFAE5C), liquid: hex(0x4FC9C0),
                  base: .salt, patch: .dirt, path: .planks, walls: .saltBrick, wallsAlt: .saltBrick, top: .salt, trim: .planks, trimTint: F3(1, 1, 1),
                  sun: hex(0xFFD8BC), sunPower: 0.98, sky: hex(0x8070A8), ground: hex(0x6A4450), fog: hex(0x5E3A54), fogDensity: 0.72, abyss: hex(0x24122A), mist: hex(0xC898A8), mistAmount: 0.36,
                  shade: F3(0.92, 0.88, 1.12), glow: F3(1.05, 1.0, 0.94), liquidGlow: 0.35, wallHeight: 3.0, patchiness: 0.35, cloth: 0xA84A58, clothTrim: 0xF4DCD0)
        case "forja":
            Theme(floor: hex(0x645862), floorAlt: hex(0x524A56), wall: hex(0x564A56), wallTop: hex(0x746470), accent: hex(0xFF7A2A), light: hex(0xFF8A34), liquid: hex(0xFF6A1E),
                  base: .basalt, patch: .slag, path: .iron, walls: .slag, wallsAlt: .iron, top: .basalt, trim: .iron, trimTint: F3(1.15, 1.05, 1.0), liquidLayer: .lava,
                  sun: hex(0xD8D2F0), sunPower: 0.9, sky: hex(0x6A6C92), ground: hex(0x4A2A2A), fog: hex(0x3E1C20), fogDensity: 0.8, abyss: hex(0x1C0A0C), mist: hex(0x8A4A3C), mistAmount: 0.34,
                  shade: F3(0.90, 0.92, 1.14), glow: F3(1.05, 0.99, 0.92), heat: 1, liquidGlow: 1, wallHeight: 2.8, patchiness: 0.4, cloth: 0x7A2A1E, clothTrim: 0xF0A23C)
        case "bolta":
            Theme(floor: hex(0x5C587E), floorAlt: hex(0x716A98), wall: hex(0x504A74), wallTop: hex(0x7C72A8), accent: hex(0xD68AFF), light: hex(0xC070FF), liquid: hex(0x7A3AF0),
                  base: .nightSlab, patch: .nightBrick, path: .carpet, walls: .nightBrick, wallsAlt: .nightBrick, top: .nightSlab, trim: .nightSlab, trimTint: F3(1.2, 1.15, 1.2),
                  sun: hex(0xE8DCF0), sunPower: 0.95, sky: hex(0x5E5C92), ground: hex(0x322A4C), fog: hex(0x33246A), fogDensity: 0.78, abyss: hex(0x0E0824), mist: hex(0x7A68B0), mistAmount: 0.4,
                  shade: F3(0.94, 0.92, 1.08), glow: F3(1.03, 1.0, 1.0), liquidGlow: 0.5, wallHeight: 3.0, patchiness: 0.3, cloth: 0x4A2A8A, clothTrim: 0xD8A8FF)
        case "ghetar":
            Theme(floor: hex(0x86A2B6), floorAlt: hex(0xB4CADA), wall: hex(0x5F90B4), wallTop: hex(0xC4D8E4), accent: hex(0x9CEBFF), light: hex(0xFFB866), liquid: hex(0x1C5C96),
                  base: .frost, patch: .snow, path: .cobble, walls: .iceBrick, wallsAlt: .iceBrick, top: .snow, trim: .iceBrick, trimTint: F3(1.12, 1.12, 1.12),
                  sun: hex(0xDCEBFF), sunPower: 0.86, sky: hex(0x5C8CC4), ground: hex(0x2C4A6C), fog: hex(0x2C5480), fogDensity: 0.74, abyss: hex(0x0A1C34), mist: hex(0x9CC4E4), mistAmount: 0.5,
                  shade: F3(0.80, 0.94, 1.16), glow: F3(1.04, 1.0, 0.95), caustics: 0.25, liquidGlow: 0.3, wallHeight: 3.0, patchiness: 0.55, cloth: 0x8A2E3E, clothTrim: 0xE8E4F0)
        case "stup":
            Theme(floor: hex(0x6E3E34), floorAlt: hex(0x8A5E28), wall: hex(0xA8742C), wallTop: hex(0xC89848), accent: hex(0xFFC23A), light: hex(0xFFB03C), liquid: hex(0xF09A18),
                  base: .wax, patch: .comb, path: .cobble, walls: .combWall, wallsAlt: .combWall, top: .wax, trim: .wax, trimTint: F3(1.05, 1.0, 0.95),
                  sun: hex(0xFFE2A6), sunPower: 0.86, sky: hex(0x76608A), ground: hex(0x4A2C30), fog: hex(0x5C3414), fogDensity: 0.76, abyss: hex(0x261204), mist: hex(0xD89A4C), mistAmount: 0.42,
                  shade: F3(1.02, 0.90, 0.88), glow: F3(1.06, 1.0, 0.86), liquidGlow: 0.6, wallHeight: 2.8, patchiness: 0.34, cloth: 0x4A2A5C, clothTrim: 0xFFCE5A)
        case "arhiva":
            Theme(floor: hex(0x6A9290), floorAlt: hex(0x4A7A72), wall: hex(0x5C5048), wallTop: hex(0x4E7078), accent: hex(0x59E8C4), light: hex(0xFFC070), liquid: hex(0x24408C),
                  base: .marble, patch: .algae, path: .carpet, walls: .shelves, wallsAlt: .shelves, top: .tealStone, trim: .tealStone, trimTint: F3(1.15, 1.15, 1.15),
                  sun: hex(0xDFF2E4), sunPower: 0.84, sky: hex(0x4E7C8E), ground: hex(0x24383C), fog: hex(0x144246), fogDensity: 0.8, abyss: hex(0x061A20), mist: hex(0x62B0A8), mistAmount: 0.42,
                  shade: F3(0.84, 0.98, 1.06), glow: F3(1.05, 1.0, 0.92), caustics: 0.6, liquidGlow: 0.35, wallHeight: 3.1, patchiness: 0.3, cloth: 0x7A2430, clothTrim: 0xE8C878)
        case "orologiu":
            Theme(floor: hex(0x9A7A48), floorAlt: hex(0x5E5862), wall: hex(0x6E4034), wallTop: hex(0x9A7A48), accent: hex(0x8AD4FF), light: hex(0xFFCF7E), liquid: hex(0xA8B4C8),
                  base: .brass, patch: .iron, path: .carpet, walls: .clockWall, wallsAlt: .clockWall, top: .iron, trim: .brass, trimTint: F3(1.1, 1.05, 1.0),
                  sun: hex(0xF6E6CC), sunPower: 0.86, sky: hex(0x5C6890), ground: hex(0x3A2A2C), fog: hex(0x2C2A44), fogDensity: 0.78, abyss: hex(0x100E1E), mist: hex(0x8A86A8), mistAmount: 0.34,
                  shade: F3(0.90, 0.92, 1.14), glow: F3(1.04, 1.0, 0.94), liquidGlow: 0.3, wallHeight: 3.1, patchiness: 0.34, cloth: 0x24406A, clothTrim: 0xF0C870)
        case "inima":
            Theme(floor: hex(0x827A82), floorAlt: hex(0xB4A8A4), wall: hex(0x443A42), wallTop: hex(0x7E767E), accent: hex(0xFF4A5E), light: hex(0xFFE2C8), liquid: hex(0xC01E34),
                  base: .ash, patch: .bone, path: .ash, walls: .charWall, wallsAlt: .charWall, top: .charWall, trim: .bone, trimTint: F3(0.95, 0.92, 0.95), liquidLayer: .liquid,
                  sun: hex(0xE8E4F0), sunPower: 0.86, sky: hex(0x5E5A72), ground: hex(0x3A2830), fog: hex(0x34141E), fogDensity: 0.8, abyss: hex(0x18060C), mist: hex(0x9A6070), mistAmount: 0.3,
                  shade: F3(0.94, 0.90, 1.06), glow: F3(1.05, 0.98, 0.95), liquidGlow: 0.6, wallHeight: 3.2, patchiness: 0.36, cloth: 0x2A2630, clothTrim: 0xFF7A6A)
        case "gradina":
            Theme(floor: hex(0x8296A4), floorAlt: hex(0xA8A0C4), wall: hex(0x35606C), wallTop: hex(0x5A8088), accent: hex(0xD8B8FF), light: hex(0xFFE2A0), liquid: hex(0x5A8AD8),
                  base: .petals, patch: .marble, path: .cobble, walls: .hedge, wallsAlt: .hedge, top: .hedge, trim: .marble, trimTint: F3(1.15, 1.12, 1.25),
                  sun: hex(0xDCE4FF), sunPower: 0.92, sky: hex(0x7A7EC0), ground: hex(0x3A3E60), fog: hex(0x3A3A70), fogDensity: 0.74, abyss: hex(0x12122E), mist: hex(0xB0A8E0), mistAmount: 0.5,
                  shade: F3(0.88, 0.92, 1.16), glow: F3(1.05, 1.01, 0.97), caustics: 0.3, liquidGlow: 0.55, wallHeight: 2.4, patchiness: 0.3, cloth: 0x6A5AA8, clothTrim: 0xFFE2A0)
        default:
            Theme(floor: hex(0x8A7660), floorAlt: hex(0x5F8258), wall: hex(0x767C88), wallTop: hex(0x5A7C62), accent: hex(0xFFC46B), light: hex(0xFFB862), liquid: hex(0x2F8AC0),
                  base: .grass, patch: .dirt, path: .cobble, walls: .stone, wallsAlt: .ivy, top: .moss, trim: .planks, trimTint: F3(1, 1, 1),
                  sun: hex(0xFFDDB4), sunPower: 1.0, sky: hex(0x5470A8), ground: hex(0x33423A), fog: hex(0x26406A), fogDensity: 0.6, abyss: hex(0x0E1A30), mist: hex(0x7C96C0), mistAmount: 0.34,
                  shade: F3(0.86, 0.94, 1.16), glow: F3(1.07, 1.0, 0.90), liquidGlow: 0.3, wallHeight: 1.9, patchiness: 0.5, cloth: 0xB5432E, clothTrim: 0xF0C060)
        }
    }
}
public extension Theme { static func fogColor(_ zone: String) -> (Double, Double, Double) { let f = of(zone).abyss; return (Double(f.x.squareRoot()), Double(f.y.squareRoot()), Double(f.z.squareRoot())) } }

extension Theme {
    /// Cât din podea stă sub bălți sau e lustruit, pe Ultra.
    static func wet(_ zone: String, camp: Bool) -> Float {
        if camp { return 0.35 }
        switch zone { case "cisterne": return 0.85; case "galerii": return 0.5; case "ghetar": return 0.6; case "bolta": return 0.5; case "inima": return 0.55; case "stup": return 0.4; case "orologiu": return 0.45; case "arhiva": return 0.35; case "gradina": return 0.4; case "forja": return 0.25; default: return 0.2 }
    }
}
