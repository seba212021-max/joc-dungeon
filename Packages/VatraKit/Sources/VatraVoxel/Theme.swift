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
        default:
            Theme(floor: hex(0x8A7660), floorAlt: hex(0x5F8258), wall: hex(0x767C88), wallTop: hex(0x5A7C62), accent: hex(0xFFC46B), light: hex(0xFFB862), liquid: hex(0x2F8AC0),
                  base: .grass, patch: .dirt, path: .cobble, walls: .stone, wallsAlt: .ivy, top: .moss, trim: .planks, trimTint: F3(1, 1, 1),
                  sun: hex(0xFFDDB4), sunPower: 1.0, sky: hex(0x5470A8), ground: hex(0x33423A), fog: hex(0x26406A), fogDensity: 0.6, abyss: hex(0x0E1A30), mist: hex(0x7C96C0), mistAmount: 0.34,
                  shade: F3(0.86, 0.94, 1.16), glow: F3(1.07, 1.0, 0.90), liquidGlow: 0.3, wallHeight: 1.9, patchiness: 0.5, cloth: 0xB5432E, clothTrim: 0xF0C060)
        }
    }
}
public extension Theme { static func fogColor(_ zone: String) -> (Double, Double, Double) { let f = of(zone).abyss; return (Double(f.x.squareRoot()), Double(f.y.squareRoot()), Double(f.z.squareRoot())) } }
