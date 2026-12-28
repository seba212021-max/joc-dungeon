import Foundation

/// Bucle muzicale originale, compuse din câteva reguli: mod, progresie, arpegiu, melodie și percuție.
public enum Track: String, CaseIterable, Sendable {
    case tabara, galerii, cisterne, ocna, forja, bolta, ghetar, stup, arhiva, orologiu, inima, gradina, boss

    struct Style { var bpm: Double, root: Int, mode: [Int], chords: [Int], arp: [Int], melody: [Int?], lead: Synth.Wave, pluck: Synth.Wave, drums: Int, pad: Double, bass: Synth.Wave }
    // melodia: 32 de optimi peste 4 măsuri, trepte ale modului; nil = pauză
    var style: Style {
        let n: Int? = nil
        switch self {
        case .tabara: return Style(bpm: 84, root: 50, mode: [0, 2, 4, 5, 7, 9, 10], chords: [0, 3, 4, 0, 5, 3, 4, 4], arp: [0, 2, 4, 2, 7, 4, 2, 4], melody: [4, n, 5, 4, 2, n, n, n, 3, n, 4, 3, 1, n, n, n, 2, n, 4, 5, 7, n, 5, n, 4, n, 3, 1, 0, n, n, n], lead: .sine, pluck: .triangle, drums: 1, pad: 0.10, bass: .soft)
        case .galerii: return Style(bpm: 104, root: 45, mode: [0, 2, 3, 5, 7, 9, 10], chords: [0, 0, 3, 3, 6, 5, 0, 4], arp: [0, 4, 2, 4, 7, 4, 2, 4], melody: [0, n, 2, 3, 4, n, 3, 2, 5, n, 4, n, 3, n, n, n, 4, n, 6, n, 5, 4, 3, n, 2, n, 1, n, 0, n, n, n], lead: .soft, pluck: .triangle, drums: 2, pad: 0.10, bass: .soft)
        case .cisterne: return Style(bpm: 92, root: 47, mode: [0, 2, 4, 6, 7, 9, 11], chords: [0, 1, 0, 1, 5, 1, 4, 1], arp: [0, 2, 4, 7, 9, 7, 4, 2], melody: [7, n, n, 6, 4, n, n, n, 5, n, n, 4, 1, n, n, n, 4, n, n, 5, 6, n, 7, n, 8, n, 7, n, 4, n, n, n], lead: .sine, pluck: .sine, drums: 1, pad: 0.15, bass: .sine)
        case .ocna: return Style(bpm: 98, root: 43, mode: [0, 1, 4, 5, 7, 8, 10], chords: [0, 1, 0, 6, 3, 1, 6, 0], arp: [0, 2, 4, 5, 4, 2, 1, 2], melody: [4, n, 5, 4, 3, 2, n, n, 1, n, 2, n, 0, n, n, n, 4, 5, 7, n, 5, 4, 3, n, 2, n, 1, n, 0, n, n, n], lead: .triangle, pluck: .soft, drums: 3, pad: 0.10, bass: .triangle)
        case .forja: return Style(bpm: 118, root: 40, mode: [0, 2, 3, 5, 7, 8, 10], chords: [0, 0, 5, 6, 0, 0, 3, 4], arp: [0, 0, 4, 0, 2, 0, 4, 7], melody: [0, n, 0, 2, 3, n, 2, n, 4, n, 3, 2, 0, n, n, n, 5, n, 4, n, 3, 4, 5, n, 4, n, 2, n, 0, n, n, n], lead: .square, pluck: .saw, drums: 4, pad: 0.07, bass: .saw)
        case .bolta: return Style(bpm: 88, root: 42, mode: [0, 2, 3, 6, 7, 8, 11], chords: [0, 5, 3, 4, 0, 5, 6, 4], arp: [0, 4, 7, 9, 7, 4, 2, 4], melody: [7, n, n, n, 6, n, 4, n, 5, n, n, n, 3, n, n, n, 4, n, 5, n, 7, n, 9, n, 8, n, 7, n, 6, n, n, n], lead: .sine, pluck: .triangle, drums: 2, pad: 0.16, bass: .soft)
        case .ghetar: return Style(bpm: 80, root: 49, mode: [0, 2, 3, 5, 7, 8, 10], chords: [0, 5, 2, 6, 0, 3, 5, 4], arp: [0, 4, 7, 11, 9, 7, 4, 2], melody: [7, n, n, n, 9, n, 8, n, 7, n, n, 4, 5, n, n, n, 6, n, n, n, 8, n, 7, n, 4, n, n, n, 2, n, n, n], lead: .sine, pluck: .sine, drums: 1, pad: 0.12, bass: .soft)
        case .stup: return Style(bpm: 112, root: 46, mode: [0, 2, 4, 5, 7, 9, 10], chords: [0, 0, 6, 3, 0, 4, 6, 0], arp: [0, 1, 2, 1, 4, 2, 1, 2], melody: [4, 5, 4, n, 2, n, 4, n, 5, 6, 5, n, 4, n, n, n, 7, n, 6, 5, 4, n, 5, n, 2, 3, 2, 1, 0, n, n, n], lead: .triangle, pluck: .saw, drums: 3, pad: 0.07, bass: .triangle)
        case .arhiva: return Style(bpm: 76, root: 44, mode: [0, 2, 3, 5, 7, 9, 10], chords: [0, 3, 6, 2, 5, 1, 4, 0], arp: [0, 2, 4, 6, 8, 6, 4, 2], melody: [n, n, 4, n, 6, n, 5, n, 4, n, n, n, 2, n, 3, n, n, n, 5, n, 7, n, 6, n, 4, n, 3, n, 1, n, n, n], lead: .triangle, pluck: .sine, drums: 1, pad: 0.13, bass: .soft)
        case .orologiu: return Style(bpm: 120, root: 45, mode: [0, 2, 3, 5, 7, 8, 11], chords: [0, 0, 3, 3, 4, 4, 0, 4], arp: [0, 4, 0, 4, 2, 4, 2, 4], melody: [0, n, 2, n, 4, n, 2, n, 5, n, 4, n, 3, n, n, n, 4, n, 6, n, 7, n, 6, n, 4, 3, 2, 1, 0, n, n, n], lead: .square, pluck: .triangle, drums: 4, pad: 0.06, bass: .triangle)
        case .inima: return Style(bpm: 66, root: 38, mode: [0, 1, 3, 5, 7, 8, 10], chords: [0, 0, 1, 0, 5, 0, 6, 1], arp: [0, 0, 4, 0, 0, 2, 0, 1], melody: [4, n, n, n, 5, n, 4, n, 1, n, n, n, 0, n, n, n, 7, n, n, n, 5, n, 4, 3, 1, n, n, n, 0, n, n, n], lead: .sine, pluck: .soft, drums: 2, pad: 0.15, bass: .saw)
        case .gradina: return Style(bpm: 72, root: 48, mode: [0, 2, 4, 6, 7, 9, 11], chords: [0, 4, 1, 5, 0, 2, 3, 4], arp: [0, 4, 8, 11, 9, 7, 4, 2], melody: [n, n, 9, n, 8, n, n, n, 7, n, 4, n, n, n, 5, n, n, n, 6, n, 8, n, n, n, 7, n, 5, n, 4, n, n, n], lead: .sine, pluck: .triangle, drums: 1, pad: 0.16, bass: .sine)
        case .boss: return Style(bpm: 138, root: 38, mode: [0, 1, 3, 5, 7, 8, 11], chords: [0, 0, 1, 0, 5, 6, 1, 0], arp: [0, 4, 0, 7, 0, 4, 2, 1], melody: [0, 0, n, 3, 4, n, 3, 1, 0, n, 1, n, 3, n, 4, n, 7, n, 6, n, 4, 5, 4, 3, 1, n, 3, 1, 0, n, n, n], lead: .square, pluck: .saw, drums: 5, pad: 0.08, bass: .saw)
        }
    }

    /// Buclă de 16 măsuri, fără cusătură: cozile notelor se întorc la început.
    public func render() -> [Float] {
        let st = style, eighth = 60 / st.bpm / 2, bars = 16, total = Double(bars * 8) * eighth
        var o = [Float](repeating: 0, count: Int((total + 3) * Synth.rate))
        func freq(_ deg: Int, _ oct: Int = 0) -> Double { let n = st.mode.count, k = ((deg % n) + n) % n, s = st.root + st.mode[k] + 12 * (Int((Double(deg) / Double(n)).rounded(.down)) + oct); return 440 * pow(2, Double(s - 69) / 12) }
        for bar in 0..<bars {
            let ch = st.chords[bar % st.chords.count], t0 = Double(bar * 8) * eighth, second = bar >= 8
            for d in [0, 2, 4] { Synth.tone(&o, at: t0, dur: eighth * 9.5, from: freq(ch + d, 1), wave: .soft, amp: st.pad, attack: 0.35, decay: 1.1, vibrato: 0.003); Synth.tone(&o, at: t0, dur: eighth * 9.5, from: freq(ch + d, 1) * 1.004, wave: .sine, amp: st.pad * 0.7, attack: 0.5, decay: 1.0) }
            for (k, l) in (st.drums >= 4 ? [(0, 1.6), (2, 1.0), (3, 1.0), (4, 1.6), (6, 1.0), (7, 1.0)] : [(0, 3.0), (3, 1.0), (4, 3.0), (7, 1.0)]) { Synth.tone(&o, at: t0 + Double(k) * eighth, dur: eighth * l, from: freq(ch + (k == 7 ? 4 : 0), 0), wave: st.bass, amp: 0.24, attack: 0.01, decay: 3) }
            for k in 0..<8 where !(bar < 2 && st.drums < 4 && k % 2 == 1) { Synth.tone(&o, at: t0 + Double(k) * eighth, dur: eighth * 2.2, from: freq(ch + st.arp[k], 2), wave: st.pluck, amp: st.pluck == .saw ? 0.055 : 0.1, decay: 6) }
            if bar >= 4 && !(bar >= 12 && st.drums < 2) {
                for k in 0..<8 { if let m = st.melody[(bar % 4) * 8 + k] { Synth.tone(&o, at: t0 + Double(k) * eighth, dur: eighth * 3.2, from: freq(m, second ? 3 : 2), wave: st.lead, amp: (st.lead == .square ? 0.075 : 0.17) * (second ? 0.7 : 1), attack: 0.015, decay: 3, vibrato: 0.004); Synth.tone(&o, at: t0 + Double(k) * eighth + eighth * 1.5, dur: eighth * 3, from: freq(m, second ? 3 : 2), wave: .sine, amp: 0.045, attack: 0.02, decay: 4) } }
            }
            func kick(_ k: Double, _ a: Double = 0.42) { Synth.tone(&o, at: t0 + k * eighth, dur: 0.2, from: 120, to: 42, wave: .sine, amp: a, decay: 4) }
            func hat(_ k: Double, _ a: Double = 0.07) { Synth.noise(&o, at: t0 + k * eighth, dur: 0.05, from: 8000, q: 2, amp: a, decay: 6, seed: UInt32(bar * 8 + Int(k * 2) + 1)) }
            func snare(_ k: Double, _ a: Double = 0.2) { Synth.noise(&o, at: t0 + k * eighth, dur: 0.14, from: 1900, to: 900, q: 1, amp: a, decay: 6, seed: UInt32(bar + 200)); Synth.tone(&o, at: t0 + k * eighth, dur: 0.1, from: 210, to: 150, amp: a * 0.6) }
            switch st.drums {
            case 1: if bar >= 4 { kick(0, 0.22); hat(4, 0.05); hat(2, 0.03); hat(6, 0.03) }
            case 2: kick(0); kick(5, 0.25); snare(4, 0.12); for k in stride(from: 0.0, to: 8, by: 2) { hat(k + 1) }
            case 3: kick(0); kick(3, 0.3); snare(6, 0.12); snare(4, 0.16); for k in 0..<8 { hat(Double(k), k % 3 == 0 ? 0.08 : 0.04) }
            case 4: kick(0); kick(2, 0.3); kick(4); snare(2, 0.18); snare(6, 0.2); Synth.tone(&o, at: t0 + 6 * eighth, dur: 0.3, from: 1244, wave: .triangle, amp: 0.05, decay: 7); for k in 0..<8 { hat(Double(k), 0.05) }
            default: for k in [0.0, 2, 4, 6] { kick(k) }; snare(2, 0.2); snare(6, 0.2); if bar % 4 == 3 { snare(7, 0.16); snare(7.5, 0.18) }; for k in 0..<8 { hat(Double(k), 0.06) }
            }
        }
        // coada se suprapune peste început
        let n = Int(total * Synth.rate); for i in n..<o.count { o[i - n] += o[i] }
        o.removeLast(o.count - n)
        var m: Float = 0; for v in o { m = max(m, abs(v)) }
        let k = 0.8 / max(m, 0.001); for i in o.indices { o[i] *= k }
        return o
    }
}
