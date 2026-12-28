import Foundation
import VatraVoxel

/// Setările jucătorului; nu fac parte din progres.
struct GameSettings: Codable, Equatable {
    var quality = 2, reduceEffects = false, haptics = true, shake = 1.0, sound = 0.8, music = 0.5, numbers = true
    var level: Quality { Quality.all[max(0, min(Quality.all.count - 1, quality))] }
    static func load() -> GameSettings {
        if let d = UserDefaults.standard.data(forKey: "setari"), let s = try? JSONDecoder().decode(GameSettings.self, from: d) { return s }
        var s = GameSettings()
        // telefoanele cu puține nuclee pornesc pe calitate medie
        if ProcessInfo.processInfo.processorCount < 6 { s.quality = 1 }
        return s
    }
    func store() { UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: "setari") }
}
