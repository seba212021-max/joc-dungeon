import Foundation

/// Sintetizator minimal: totul e calculat din formule, fără fișiere audio.
public enum Synth {
    public static let rate = 32000.0
    public enum Wave { case sine, triangle, square, saw, soft }

    struct Noise { var s: UInt32; init(_ s: UInt32) { self.s = s | 1 }; mutating func next() -> Float { s ^= s << 13; s ^= s >> 17; s ^= s << 5; return Float(Int32(bitPattern: s)) / Float(Int32.max) } }
    static func osc(_ w: Wave, _ p: Double) -> Double {
        let x = p - p.rounded(.down)
        switch w {
        case .sine: return sin(2 * .pi * x)
        case .triangle: return 4 * abs(x - 0.5) - 1
        case .square: return tanh(sin(2 * .pi * x) * 3)
        case .saw: return tanh((2 * x - 1) * 1.4) * (1 - pow(x, 24))
        case .soft: return sin(2 * .pi * x) + 0.35 * sin(4 * .pi * x) + 0.12 * sin(6 * .pi * x)
        }
    }
    /// Ton cu frecvență care alunecă, atac scurt și stingere exponențială.
    static func tone(_ o: inout [Float], at: Double = 0, dur: Double, from f0: Double, to f1: Double? = nil, wave: Wave = .sine, amp: Double = 0.5, attack: Double = 0.004, decay: Double = 5, vibrato: Double = 0) {
        let a = Int(at * rate), n = Int(dur * rate), f1 = f1 ?? f0
        var ph = 0.0
        for i in 0..<n where a + i < o.count {
            let t = Double(i) / Double(n), s = Double(i) / rate
            let f = f0 * pow(f1 / f0, t) * (1 + vibrato * sin(s * 34))
            ph += f / rate
            let env = min(1, s / attack) * exp(-decay * t) * min(1, (1 - t) * 12)
            o[a + i] += Float(osc(wave, ph) * env * amp)
        }
    }
    /// Zgomot filtrat trece-bandă, cu frecvență care alunecă.
    static func noise(_ o: inout [Float], at: Double = 0, dur: Double, from f0: Double, to f1: Double? = nil, q: Double = 1.2, amp: Double = 0.5, attack: Double = 0.003, decay: Double = 5, seed: UInt32 = 7) {
        let a = Int(at * rate), n = Int(dur * rate), f1 = f1 ?? f0
        var g = Noise(seed), low = 0.0, band = 0.0
        for i in 0..<n where a + i < o.count {
            let t = Double(i) / Double(n), s = Double(i) / rate
            let f = 2 * sin(.pi * min(0.16, f0 * pow(f1 / f0, t) / rate))
            let x = Double(g.next()), high = x - low - band / q
            band += f * high; low += f * band
            let env = min(1, s / attack) * exp(-decay * t) * min(1, (1 - t) * 12)
            o[a + i] += Float(band * env * amp)
        }
    }
    static func finish(_ o: inout [Float], peak: Float = 0.9) {
        // elimină componenta continuă, apoi normalizează
        var x1: Float = 0, y1: Float = 0
        for i in o.indices { let y = o[i] - x1 + 0.997 * y1; x1 = o[i]; y1 = y; o[i] = y }
        let m = o.reduce(0) { max($0, abs($1)) }
        if m > 0.0001 { let k = peak / m; for i in o.indices { o[i] *= k } }
        let f = min(160, o.count / 4); for i in 0..<f { o[o.count - 1 - i] *= Float(i) / Float(f) }
    }
    static func empty(_ d: Double) -> [Float] { Array(repeating: 0, count: Int(d * rate)) }
}

public enum SFX: String, CaseIterable, Sendable {
    case swing1, swing2, swing3, hit, hitHeavy, crit, bow, hurt, roll, dodge, potion, heal, coin, arrows, item, itemRare, itemUnique, relicFound
    case relicWind, relicStorm, relicFire, relicIce, relicHoly, relicShadow, explosion, thunder, shock, block, chest, crate, wall, hearth, gate
    case enemyDie, bossRoar, bossPhase, bossDie, warn, denied, tap, back, upgrade, recycle, buy, rune, levelUp, victory, defeat, wave, summon, blink, heroDie, enemyShoot

    /// Volum relativ, pentru că toate sunt normalizate.
    public var gain: Float {
        switch self {
        case .swing1, .swing2: 0.28; case .swing3: 0.38; case .hit: 0.42; case .coin, .arrows: 0.25; case .tap, .back: 0.3; case .warn: 0.4; case .dodge, .roll: 0.35; case .enemyShoot, .bow: 0.4
        case .explosion, .bossRoar, .bossPhase, .bossDie, .hearth, .victory, .levelUp: 0.85; case .denied: 0.3; case .enemyDie: 0.45; default: 0.6
        }
    }
    public func render() -> [Float] {
        var o: [Float]
        func N(_ d: Double) -> [Float] { Synth.empty(d) }
        typealias S = Synth
        switch self {
        case .swing1: o = N(0.2); S.noise(&o, dur: 0.18, from: 900, to: 3200, q: 1.6, attack: 0.04, decay: 3)
        case .swing2: o = N(0.2); S.noise(&o, dur: 0.18, from: 3000, to: 1000, q: 1.6, attack: 0.03, decay: 3, seed: 21)
        case .swing3: o = N(0.34); S.noise(&o, dur: 0.3, from: 500, to: 2600, q: 2, attack: 0.09, decay: 2.5); S.tone(&o, at: 0.05, dur: 0.22, from: 180, to: 80, wave: .triangle, amp: 0.3)
        case .hit: o = N(0.16); S.noise(&o, dur: 0.1, from: 2400, to: 500, amp: 0.7, decay: 7); S.tone(&o, dur: 0.14, from: 210, to: 90, wave: .triangle, amp: 0.7, decay: 6)
        case .hitHeavy: o = N(0.3); S.noise(&o, dur: 0.2, from: 1600, to: 200, amp: 0.8, decay: 6); S.tone(&o, dur: 0.28, from: 150, to: 42, wave: .soft, amp: 0.9, decay: 5)
        case .crit: o = N(0.36); S.noise(&o, dur: 0.12, from: 4200, to: 900, amp: 0.7, decay: 6); S.tone(&o, dur: 0.24, from: 190, to: 55, wave: .soft, amp: 0.8); S.tone(&o, dur: 0.34, from: 1480, to: 1470, wave: .triangle, amp: 0.3, decay: 5); S.tone(&o, dur: 0.3, from: 2217, wave: .sine, amp: 0.2, decay: 6)
        case .bow: o = N(0.22); S.tone(&o, dur: 0.12, from: 420, to: 160, wave: .saw, amp: 0.4, decay: 7); S.noise(&o, at: 0.01, dur: 0.18, from: 1800, to: 4200, amp: 0.4, decay: 5)
        case .enemyShoot: o = N(0.2); S.tone(&o, dur: 0.18, from: 620, to: 240, wave: .triangle, amp: 0.5, decay: 5); S.noise(&o, dur: 0.12, from: 1500, to: 700, amp: 0.3)
        case .hurt: o = N(0.32); S.tone(&o, dur: 0.28, from: 260, to: 110, wave: .square, amp: 0.4, decay: 5, vibrato: 0.05); S.noise(&o, dur: 0.16, from: 900, to: 250, amp: 0.7, decay: 6)
        case .roll: o = N(0.26); S.noise(&o, dur: 0.24, from: 350, to: 1100, q: 0.9, attack: 0.03, decay: 3.5)
        case .dodge: o = N(0.24); S.noise(&o, dur: 0.2, from: 2000, to: 5000, q: 2.5, attack: 0.02, decay: 4); S.tone(&o, dur: 0.2, from: 900, to: 1500, amp: 0.2)
        case .potion: o = N(0.62); for k in 0..<4 { S.tone(&o, at: Double(k) * 0.09, dur: 0.12, from: 300 + Double(k) * 60, to: 620 + Double(k) * 90, wave: .sine, amp: 0.5, decay: 4) }; S.tone(&o, at: 0.36, dur: 0.26, from: 784, to: 1046, wave: .triangle, amp: 0.3)
        case .heal: o = N(0.5); for (k, f) in [523.25, 659.25, 783.99].enumerated() { S.tone(&o, at: Double(k) * 0.07, dur: 0.32, from: f, wave: .soft, amp: 0.3, attack: 0.02) }
        case .coin: o = N(0.2); S.tone(&o, dur: 0.07, from: 1318, wave: .triangle, amp: 0.5, decay: 3); S.tone(&o, at: 0.05, dur: 0.15, from: 1975, wave: .triangle, amp: 0.5, decay: 5)
        case .arrows: o = N(0.16); for k in 0..<3 { S.noise(&o, at: Double(k) * 0.035, dur: 0.05, from: 2600 + Double(k) * 500, q: 4, amp: 0.6, decay: 6, seed: UInt32(30 + k)) }
        case .item: o = N(0.4); for (k, f) in [440.0, 659.25].enumerated() { S.tone(&o, at: Double(k) * 0.08, dur: 0.3, from: f, wave: .soft, amp: 0.4) }
        case .itemRare: o = N(0.7); for (k, f) in [523.25, 659.25, 783.99, 1046.5].enumerated() { S.tone(&o, at: Double(k) * 0.075, dur: 0.44, from: f, wave: .soft, amp: 0.35) }
        case .itemUnique: o = N(1.3); for (k, f) in [392.0, 523.25, 659.25, 783.99, 1046.5, 1318.5].enumerated() { S.tone(&o, at: Double(k) * 0.08, dur: 0.85, from: f, wave: .soft, amp: 0.32, decay: 4, vibrato: 0.004) }; S.noise(&o, at: 0.1, dur: 1, from: 6000, to: 9000, q: 3, amp: 0.12, attack: 0.3)
        case .relicFound: o = N(1.2); for (k, f) in [329.63, 493.88, 739.99, 987.77].enumerated() { S.tone(&o, at: Double(k) * 0.12, dur: 0.8, from: f, wave: .triangle, amp: 0.4, decay: 4, vibrato: 0.006) }
        case .relicWind: o = N(0.7); S.tone(&o, dur: 0.6, from: 220, to: 330, wave: .saw, amp: 0.35, attack: 0.05, decay: 2.5); S.tone(&o, dur: 0.6, from: 331, to: 495, wave: .saw, amp: 0.25, attack: 0.05, decay: 2.5); S.noise(&o, dur: 0.65, from: 500, to: 2500, amp: 0.6, attack: 0.05, decay: 3)
        case .relicStorm, .thunder: o = N(0.6); for k in 0..<5 { S.noise(&o, at: Double(k) * 0.045, dur: 0.09, from: 5200 - Double(k) * 700, to: 1500, amp: 0.8, decay: 6, seed: UInt32(k * 13 + 3)) }; S.tone(&o, dur: 0.5, from: 110, to: 45, wave: .square, amp: 0.4, decay: 4, vibrato: 0.2)
        case .relicFire: o = N(0.7); S.noise(&o, dur: 0.65, from: 300, to: 1400, q: 0.8, amp: 0.9, attack: 0.08, decay: 3); S.tone(&o, dur: 0.4, from: 90, to: 160, wave: .soft, amp: 0.4)
        case .relicIce: o = N(0.9); for (k, f) in [1568.0, 2093, 2637, 3136].enumerated() { S.tone(&o, at: Double(k) * 0.05, dur: 0.6, from: f, to: f * 0.985, wave: .sine, amp: 0.3, decay: 5) }; S.noise(&o, dur: 0.5, from: 7000, to: 3000, q: 3, amp: 0.35)
        case .relicHoly: o = N(0.9); for f in [261.63, 392.0, 523.25, 659.25] { S.tone(&o, dur: 0.85, from: f, wave: .soft, amp: 0.25, attack: 0.08, decay: 3, vibrato: 0.004) }
        case .relicShadow: o = N(0.6); S.noise(&o, dur: 0.5, from: 3000, to: 250, q: 2, amp: 0.7, attack: 0.02, decay: 4); S.tone(&o, dur: 0.55, from: 330, to: 82, wave: .saw, amp: 0.35, decay: 4, vibrato: 0.03)
        case .explosion: o = N(0.8); S.noise(&o, dur: 0.75, from: 900, to: 70, q: 0.8, amp: 1, decay: 5); S.tone(&o, dur: 0.6, from: 120, to: 32, wave: .soft, amp: 0.9, decay: 4)
        case .shock: o = N(0.45); S.tone(&o, dur: 0.42, from: 95, to: 38, wave: .soft, amp: 0.9); S.noise(&o, dur: 0.35, from: 500, to: 120, amp: 0.6)
        case .block: o = N(0.3); for f in [880.0, 1310, 2077] { S.tone(&o, dur: 0.26, from: f, wave: .triangle, amp: 0.3, decay: 8) }; S.noise(&o, dur: 0.05, from: 4000, amp: 0.5)
        case .chest: o = N(0.9); S.noise(&o, dur: 0.18, from: 300, to: 700, q: 3, amp: 0.8, attack: 0.04); for (k, f) in [392.0, 493.88, 587.33, 783.99].enumerated() { S.tone(&o, at: 0.16 + Double(k) * 0.07, dur: 0.5, from: f, wave: .soft, amp: 0.35) }
        case .crate: o = N(0.3); for k in 0..<4 { S.noise(&o, at: Double(k) * 0.03, dur: 0.12, from: 900 - Double(k) * 120, to: 300, q: 2, amp: 0.8, decay: 7, seed: UInt32(50 + k)) }
        case .wall: o = N(0.9); for k in 0..<7 { S.noise(&o, at: Double(k) * 0.07, dur: 0.22, from: 420 - Double(k) * 35, to: 120, amp: 0.9, decay: 6, seed: UInt32(70 + k)) }; S.tone(&o, dur: 0.6, from: 70, to: 35, wave: .soft, amp: 0.7)
        case .hearth: o = N(1.6); S.noise(&o, dur: 1.4, from: 250, to: 1300, q: 0.7, amp: 0.7, attack: 0.15, decay: 3); for (k, f) in [196.0, 293.66, 392.0, 493.88, 587.33].enumerated() { S.tone(&o, at: Double(k) * 0.09, dur: 1.1, from: f, wave: .soft, amp: 0.3, attack: 0.03, decay: 3) }
        case .gate: o = N(0.9); S.tone(&o, dur: 0.8, from: 62, to: 48, wave: .saw, amp: 0.7, attack: 0.05, decay: 2.5, vibrato: 0.04); S.noise(&o, dur: 0.8, from: 240, to: 480, q: 2, amp: 0.7, attack: 0.1, decay: 3); S.tone(&o, at: 0.62, dur: 0.26, from: 130, to: 50, amp: 0.9)
        case .enemyDie: o = N(0.34); S.noise(&o, dur: 0.24, from: 1500, to: 300, amp: 0.6, decay: 6); S.tone(&o, dur: 0.3, from: 340, to: 70, wave: .square, amp: 0.35, decay: 5)
        case .bossRoar: o = N(1.4); for (f, a) in [(64.0, 0.6), (97.0, 0.4), (131.0, 0.3)] { S.tone(&o, dur: 1.3, from: f * 1.5, to: f * 0.75, wave: .saw, amp: a, attack: 0.12, decay: 2.2, vibrato: 0.06) }; S.noise(&o, dur: 1.2, from: 700, to: 180, q: 1.5, amp: 0.8, attack: 0.1, decay: 2.5)
        case .bossPhase: o = N(1.2); S.tone(&o, dur: 1.1, from: 55, to: 220, wave: .saw, amp: 0.6, attack: 0.4, decay: 1.5, vibrato: 0.03); S.noise(&o, at: 0.6, dur: 0.55, from: 2000, to: 150, amp: 1)
        case .bossDie: o = N(2.2); for k in 0..<6 { S.noise(&o, at: Double(k) * 0.16, dur: 0.6, from: 900 - Double(k) * 100, to: 60, amp: 0.8, seed: UInt32(90 + k)) }; S.tone(&o, dur: 2, from: 160, to: 28, wave: .saw, amp: 0.5, decay: 2.5, vibrato: 0.05); for (k, f) in [392.0, 523.25, 783.99].enumerated() { S.tone(&o, at: 1 + Double(k) * 0.1, dur: 1, from: f, wave: .soft, amp: 0.25) }
        case .warn: o = N(0.22); S.tone(&o, dur: 0.09, from: 740, wave: .square, amp: 0.4, decay: 2); S.tone(&o, at: 0.1, dur: 0.11, from: 740, wave: .square, amp: 0.4, decay: 3)
        case .denied: o = N(0.16); S.tone(&o, dur: 0.14, from: 170, to: 140, wave: .square, amp: 0.4, decay: 3)
        case .tap: o = N(0.07); S.tone(&o, dur: 0.06, from: 660, to: 880, wave: .triangle, amp: 0.5, decay: 4)
        case .back: o = N(0.08); S.tone(&o, dur: 0.07, from: 700, to: 480, wave: .triangle, amp: 0.5, decay: 4)
        case .upgrade: o = N(0.8); for k in 0..<2 { let t = Double(k) * 0.22; S.tone(&o, at: t, dur: 0.3, from: 1244, wave: .triangle, amp: 0.45, decay: 7); S.tone(&o, at: t, dur: 0.24, from: 1865, amp: 0.3, decay: 8); S.noise(&o, at: t, dur: 0.05, from: 3500, amp: 0.7) }; S.tone(&o, at: 0.44, dur: 0.34, from: 784, to: 1046, wave: .soft, amp: 0.4)
        case .recycle: o = N(0.6); S.noise(&o, dur: 0.4, from: 2500, to: 400, q: 1.5, amp: 0.6, attack: 0.03, decay: 3); for k in 0..<3 { S.tone(&o, at: 0.25 + Double(k) * 0.06, dur: 0.16, from: 1318 + Double(k) * 250, wave: .triangle, amp: 0.35) }
        case .buy: o = N(0.4); for k in 0..<4 { S.tone(&o, at: Double(k) * 0.05, dur: 0.14, from: 1318 + Double(k % 2) * 330, wave: .triangle, amp: 0.4) }
        case .rune: o = N(0.8); for (k, f) in [440.0, 554.37, 659.25, 880].enumerated() { S.tone(&o, at: Double(k) * 0.05, dur: 0.6, from: f, wave: .sine, amp: 0.35, decay: 4, vibrato: 0.01) }; S.noise(&o, dur: 0.6, from: 5000, to: 8000, q: 4, amp: 0.2, attack: 0.2)
        case .levelUp: o = N(1.4); for (k, f) in [523.25, 659.25, 783.99, 1046.5, 1318.5].enumerated() { S.tone(&o, at: Double(k) * 0.1, dur: 0.85, from: f, wave: .soft, amp: 0.35, decay: 4); S.tone(&o, at: Double(k) * 0.1, dur: 0.6, from: f / 2, wave: .triangle, amp: 0.2) }
        case .victory: o = N(2.4); for (t, f) in [(0.0, 392.0), (0.18, 523.25), (0.36, 659.25), (0.54, 783.99), (0.9, 698.46), (1.08, 783.99), (1.26, 1046.5)] { S.tone(&o, at: t, dur: 1.1, from: f, wave: .soft, amp: 0.35, decay: 4); S.tone(&o, at: t, dur: 0.9, from: f / 2, wave: .triangle, amp: 0.25, decay: 4) }
        case .defeat: o = N(2); for (t, f) in [(0.0, 392.0), (0.3, 349.23), (0.6, 311.13), (0.95, 261.63)] { S.tone(&o, at: t, dur: 1, from: f, to: f * 0.985, wave: .soft, amp: 0.4, attack: 0.03, decay: 3.5); S.tone(&o, at: t, dur: 1, from: f / 2, wave: .triangle, amp: 0.3, decay: 3) }
        case .heroDie: o = N(0.9); S.tone(&o, dur: 0.8, from: 392, to: 65, wave: .triangle, amp: 0.6, decay: 3, vibrato: 0.03); S.noise(&o, dur: 0.6, from: 1200, to: 120, amp: 0.6)
        case .wave: o = N(0.8); for (k, f) in [293.66, 392.0].enumerated() { S.tone(&o, at: Double(k) * 0.14, dur: 0.6, from: f, wave: .saw, amp: 0.35, attack: 0.02, decay: 3.5) }
        case .summon: o = N(0.5); S.tone(&o, dur: 0.45, from: 120, to: 420, wave: .soft, amp: 0.5, attack: 0.05, decay: 2.5, vibrato: 0.05); S.noise(&o, dur: 0.4, from: 400, to: 1200, amp: 0.4, attack: 0.05)
        case .blink: o = N(0.35); S.tone(&o, dur: 0.16, from: 300, to: 1600, wave: .triangle, amp: 0.45, decay: 2); S.tone(&o, at: 0.14, dur: 0.18, from: 1600, to: 500, wave: .triangle, amp: 0.4)
        }
        Synth.finish(&o)
        return o
    }
}
