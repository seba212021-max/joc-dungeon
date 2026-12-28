import XCTest
@testable import VatraAudio
import VatraCore

final class AudioTests: XCTestCase {
    private func check(_ o: [Float], _ n: String, minRMS: Float) {
        var peak: Float = 0, sum: Float = 0, bad = 0
        for v in o { if !v.isFinite { bad += 1 }; peak = max(peak, abs(v)); sum += v * v }
        XCTAssertEqual(bad, 0, n); XCTAssertLessThanOrEqual(peak, 1, n); XCTAssertGreaterThan(peak, 0.4, n); XCTAssertGreaterThan((sum / Float(o.count)).squareRoot(), minRMS, n)
    }
    func testEffects() { for s in SFX.allCases { let o = s.render(); check(o, s.rawValue, minRMS: 0.02); XCTAssertLessThan(Double(o.count) / Synth.rate, 2.6, s.rawValue) } }
    func testMusicA() { for t in [Track.tabara, .galerii, .cisterne] { check(t.render(), t.rawValue, minRMS: 0.05) } }
    func testMusicB() { for t in [Track.ocna, .forja, .bolta, .boss] { check(t.render(), t.rawValue, minRMS: 0.05) } }
    func testMusicLoopHasNoClick() { let o = Track.tabara.render(); XCTAssertLessThan(abs(o[0] - o[o.count - 1]), 0.2) }
    func testEveryZoneHasMusic() { for z in GameData.shared.zones { XCTAssertNotNil(Track(rawValue: z.id)) } }
}
