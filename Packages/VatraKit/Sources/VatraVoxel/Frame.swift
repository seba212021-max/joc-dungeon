import Foundation

/// Datele unei instanțe, copiate direct în bufferul GPU (80 de octeți).
public struct Instance: Sendable {
    public var m: Affine
    public var tint: F4 = F4(1, 1, 1, 0) // rgb × culoare, a = strălucire în plus
    public var fx: F4 = F4(0, 0, 0, 0)   // x flash, y dizolvare, z contur (negativ = rece), w vrajă (negativ = rară)
    public init(_ m: Affine, tint: F4 = F4(1, 1, 1, 0), fx: F4 = .zero) { self.m = m; self.tint = tint; self.fx = fx }
}
/// Vârf pentru efecte plate: dâre, raze, zone de avertizare, cifre.
public struct FXVertex: Sendable {
    public var p: F4 // w = tip, vezi FX
    public var c: F4
    public var uv: F4 // xy uv, z și w parametri
    public init(_ p: F3, _ c: F4, _ u: Float = 0, _ v: Float = 0, kind: Float = 0, z: Float = 0, w: Float = 0) { self.p = F4(p.x, p.y, p.z, kind); self.c = c; uv = F4(u, v, z, w) }
}
public struct PointLight: Sendable {
    public var p: F4, c: F4 // p.w = rază
    public init(_ pos: F3, radius: Float, color: F3, intensity: Float) { p = F4(pos.x, pos.y, pos.z, radius); c = F4(color.x * intensity, color.y * intensity, color.z * intensity, intensity) }
}
/// Uniforme identice cu structura din shader.
public struct Uniforms: Sendable {
    public var viewProj: Mat4, shadow: Mat4
    public var eye: F4      // w = timp
    public var sun: F4      // direcția spre soare; w = intensitate
    public var sunColor: F4 // w = numărul de lumini
    public var sky: F4, ground: F4
    public var fog: F4      // rgb; w = densitate
    public var focus: F4    // poziția eroului; w = pulsul de rănire
    public var params: F4   // x umbre pornite, y expunere, z bloom, w saturație
    public var mist: F4 = .zero               // ceața de la sol: rgb; w = cantitate
    public var shade = F4(1, 1, 1, 0)         // nuanța umbrelor; w = caustice
    public var glow = F4(1, 1, 1, 0)          // nuanța luminilor; w = distorsiune de căldură
    public var abyss: F4 = .zero              // culoarea adâncului; w rezervat
}
/// Tipurile de efecte plate, aceleași în shader și în rasterizor.
public enum FX {
    static let flat: Float = 0, disc: Float = 1, band: Float = 2, streak: Float = 3, circle: Float = 4, cone: Float = 5, rect: Float = 6, slash: Float = 7, shaft: Float = 8, fog: Float = 9, sigil: Float = 10, flame: Float = 11, dome: Float = 12
}

public struct Batch: Sendable { public var mesh: Int, instances: [Instance], castsShadow: Bool }

public struct RenderFrame: Sendable {
    public var uniforms: Uniforms
    public var chunks: [Int] = []           // indecși în lista de bucăți a lumii
    public var batches: [Batch] = []
    public var silhouettes: [Batch] = []    // eroul și dușmanii, vizibili ca siluetă prin pereți
    public var outlines: [Batch] = []       // conturul luminos al personajelor
    public var lights: [PointLight] = []
    public var blended: [FXVertex] = [], additive: [FXVertex] = [] // triunghiuri
    public var torches: [Torch] = []        // torțele cu umbre, doar pe Ultra
    public var wet: Float = 0               // cât de udă e podeaua, doar pe Ultra
    public var instanceCount: Int { batches.reduce(0) { $0 + $1.instances.count } }
}

/// Buget pe nivel de calitate (E3).
public struct Quality: Sendable, Equatable {
    public var name: String, scale: Float, lights: Int, particles: Int, shadowSize: Int, shadows: Bool, bloom: Bool, maxInstances: Int
    /// Rezoluția se mișcă singură între aceste limite, ca ritmul să rămână stabil.
    public var minScale: Float = 1, maxScale: Float = 1
    // doar pe Ultra: relief, reflexii, aer luminat, umbre moi, torțe care aruncă umbre
    public var ultra = false, torches = 0, air = 0, occlusion = 0, soft = 0, sharpen: Float = 0
    /// Cât de gros e praful luminat din aer. Mai mult de atât ar spăla culorile.
    public var haze: Float = 0.35
    public static let low = Quality(name: "Scăzută", scale: 0.55, lights: 6, particles: 260, shadowSize: 1024, shadows: false, bloom: false, maxInstances: 1600)
    public static let medium = Quality(name: "Medie", scale: 0.75, lights: 12, particles: 600, shadowSize: 1536, shadows: true, bloom: true, maxInstances: 2600)
    public static let high = Quality(name: "Ridicată", scale: 1.0, lights: 20, particles: 1100, shadowSize: 2048, shadows: true, bloom: true, maxInstances: 4000, minScale: 0.7, maxScale: 1)
    public static let ultra = Quality(name: "Ultra", scale: 1.0, lights: 32, particles: 2600, shadowSize: 4096, shadows: true, bloom: true, maxInstances: 8000, minScale: 0.8, maxScale: 1.3, ultra: true, torches: 4, air: 20, occlusion: 12, soft: 16, sharpen: 0.35)
    /// Ultra la 120 de cadre: aceleași efecte, cu mai puține probe, ca să încapă în jumătate din timp.
    public static let swift = Quality(name: "Ultra", scale: 0.9, lights: 24, particles: 1800, shadowSize: 3072, shadows: true, bloom: true, maxInstances: 6000, minScale: 0.6, maxScale: 1, ultra: true, torches: 2, air: 10, occlusion: 6, soft: 9, sharpen: 0.5)
    public static let all = [low, medium, high, ultra]
    /// Același nivel, cu toate probele de pe Ultra.
    public var enriched: Quality { var q = self; let u = Quality.ultra; if ultra { q.torches = u.torches; q.air = u.air; q.occlusion = u.occlusion; q.soft = u.soft }; return q }
    /// Nivelul potrivit pentru ritmul ales.
    public func at(fps: Int) -> Quality { ultra && fps > 60 ? .swift : self }
}

/// Limita bufferului de efecte de pe GPU.
public enum FXBudget { public static let vertices = 60_000 }
