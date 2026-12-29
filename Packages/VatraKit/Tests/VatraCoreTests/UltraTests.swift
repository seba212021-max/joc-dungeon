import XCTest
@testable import VatraCore
@testable import VatraVoxel

final class UltraTests: XCTestCase {
    /// Razele trimise plăcii video refac exact punctul din lume, din locul de pe ecran și adâncime.
    func testRaysRebuildTheWorld() {
        let (s, c) = Demo.scene("lupta", zone: "cisterne"); c.quality = .ultra
        for f in [c.frame(s, aspect: 2.17)] {
            let u = f.uniforms, x = UltraUniforms(f, quality: .ultra, width: 2622, height: 1206), e = F3(u.eye.x, u.eye.y, u.eye.z)
            for d in [F3(0, 0, 0), F3(3, 0.5, -2), F3(-4, 1.7, 3)] {
                let p = F3(u.focus.x, 0, u.focus.z) + d, q = u.viewProj * F4(p.x, p.y, p.z, 1), n = SIMD2(q.x / q.w, q.y / q.w)
                func v(_ a: F4) -> F3 { F3(a.x, a.y, a.z) }
                XCTAssertLessThan(length(e + (v(x.ray0) + v(x.rayX) * n.x + v(x.rayY) * n.y) * q.w - p), 0.01)
            }
            XCTAssertEqual(x.size.x, 2622); XCTAssertEqual(MemoryLayout<UltraUniforms>.stride, 480)
        }
    }
    /// Torțele: cele mai apropiate, fără salturi bruște, și doar pe Ultra.
    func testTorchesFadeInAndOut() {
        var p = TorchPicker(); let l: [(p: F3, c: F3, r: Float)] = (0..<8).map { (F3(Float($0) * 4, 1, 0), F3(1, 0.6, 0.3), 5.5) }
        for _ in 0..<60 { p.step(1.0 / 60, l, focus: .zero, limit: 2) }
        XCTAssertEqual(Set(p.on.map(\.p.x)), [0, 4]); XCTAssertTrue(p.on.allSatisfy { $0.strength == 1 })
        p.step(1.0 / 60, l, focus: F3(28, 0, 0), limit: 2); XCTAssertEqual(p.on.count, 2); XCTAssertTrue(p.on.allSatisfy { $0.strength > 0.9 })
        for _ in 0..<90 { p.step(1.0 / 60, l, focus: F3(28, 0, 0), limit: 2) }; XCTAssertEqual(Set(p.on.map(\.p.x)), [24, 28])
        p.step(1, l, focus: .zero, limit: 0); XCTAssertTrue(p.on.isEmpty)
        let (s, c) = Demo.scene("lupta"); c.quality = .high; c.update(0.1, s); XCTAssertTrue(c.frame(s, aspect: 2).torches.isEmpty)
        c.quality = .ultra; c.update(0.1, s); XCTAssertFalse(c.frame(s, aspect: 2).torches.isEmpty)
    }
    /// Harta torței vede podeaua din jurul ei.
    func testTorchMapCoversTheFloor() {
        let t = Torch(p: F3(3, 0.9, 5), c: F3(1, 1, 1), r: 5.5, strength: 1)
        for d in [F3(0, 0, 0), F3(1.8, 0, 0), F3(0, 0, -1.8)] { let q = t.viewProj * F4(3 + d.x, 0, 5 + d.z, 1), n = F3(q.x, q.y, q.z) / q.w; XCTAssertTrue(abs(n.x) < 1 && abs(n.y) < 1 && n.z > 0 && n.z < 1, "\(d) \(n)") }
    }
    /// Rezoluția urcă doar cât are loc, coboară înainte de sacadări și nu oscilează.
    func testGovernorHoldsTheRate() {
        func run(_ q: Quality, _ fps: Int, _ cost: Double, _ heat: Float = 0) -> ScaleGovernor { var g = ScaleGovernor(q, fps: fps); for _ in 0..<8000 { _ = g.sample(cost * Double(g.scale * g.scale) * (g.rich ? 1.6 : 1), heat: heat) }; return g }
        let light = run(.ultra, 60, 3); XCTAssertEqual(light.scale, 1.3, accuracy: 0.01)
        let heavy = run(.ultra, 60, 18); XCTAssertLessThan(heavy.scale, 0.95); XCTAssertLessThan(18 * Double(heavy.scale * heavy.scale), 1000.0 / 60)
        let fast = run(.swift, 120, 9); XCTAssertLessThan(9 * Double(fast.scale * fast.scale), 1000.0 / 120); XCTAssertFalse(fast.rich)
        XCTAssertTrue(run(.swift, 120, 2).rich); XCTAssertEqual(run(.ultra, 60, 3, 1).scale, 0.8, accuracy: 0.01)
        XCTAssertEqual(run(.low, 60, 40).scale, Quality.low.scale)
        XCTAssertEqual(Quality.ultra.at(fps: 60), .ultra); XCTAssertEqual(Quality.ultra.at(fps: 120), .swift); XCTAssertEqual(Quality.high.at(fps: 120), .high)
    }
    /// La 120 de cadre se nasc cam tot atâtea scântei pe secundă ca la 60.
    func testSparksDoNotDependOnFrameRate() {
        func count(_ fps: Int) -> Int { let (s, c) = Demo.scene("lupta", zone: "forja"); c.quality = .high; var n = 0; for _ in 0..<fps * 6 { c.update(1 / Double(fps), s); n += c.frame(s, aspect: 2).instanceCount / fps }; return n }
        let a = count(60), b = count(120); XCTAssertLessThan(abs(a - b), max(a, b) / 5, "\(a) \(b)")
    }
}
