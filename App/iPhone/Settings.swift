import Foundation
import Metal
import VatraVoxel

/// Setările jucătorului; nu fac parte din progres.
struct GameSettings: Codable, Equatable {
    var quality = 2, reduceEffects = false, haptics = true, shake = 1.0, sound = 0.8, music = 0.5, numbers = true
    /// 60 = cea mai frumoasă imagine; 120 = cea mai fină mișcare.
    var fps = 60, showFPS = false
    static let rates = [60, 120]
    /// Nivelul ales, potrivit cu ritmul.
    var level: Quality { Quality.all[max(0, min(Quality.all.count - 1, quality))].at(fps: fps) }
    init() {}
    /// O setare nouă nu le șterge pe cele alese deja.
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self); func get<T: Decodable>(_ k: CodingKeys, _ v: T) -> T { (try? c.decodeIfPresent(T.self, forKey: k)) ?? v }
        quality = get(.quality, 2); reduceEffects = get(.reduceEffects, false); haptics = get(.haptics, true); shake = get(.shake, 1); sound = get(.sound, 0.8); music = get(.music, 0.5); numbers = get(.numbers, true); showFPS = get(.showFPS, false)
        // setările dinainte de Ultra: cine avea imaginea cea mai bună o primește pe cea nouă
        if c.contains(.fps) { fps = get(.fps, 60) } else if quality == 2, Self.strong { quality = 3 }
    }
    /// Telefoanele de clasa lui iPhone 15 Pro sau mai noi pornesc direct pe Ultra.
    static let strong = MTLCreateSystemDefaultDevice()?.supportsFamily(.apple9) == true
    static func load() -> GameSettings {
        if let d = UserDefaults.standard.data(forKey: "setari"), let s = try? JSONDecoder().decode(GameSettings.self, from: d) { return s }
        var s = GameSettings()
        // telefoanele cu puține nuclee pornesc pe calitate medie
        if strong { s.quality = 3 } else if ProcessInfo.processInfo.processorCount < 6 { s.quality = 1 }
        return s
    }
    func store() { UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: "setari") }
}
