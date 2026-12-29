import Foundation
import VatraCore

/// O torță care aruncă umbre: harta ei privește de sus în jos, din dreptul flăcării.
public struct Torch: Sendable, Equatable {
    public var p: F3, c: F3, r: Float, strength: Float
    static let spread: Float = 2.6 // tangenta unghiului: cât de departe de verticală vede harta
    public var viewProj: Mat4 { Mat4.perspective(fovY: 2 * atan(Self.spread), aspect: 1, near: max(0.18, r * 0.05), far: r * 1.5) * Mat4.look(from: p, to: p - F3(0, 1, 0), up: F3(1, 0, 0)) }
}

/// Ce primește placa video în plus pe calitatea Ultra. Aceeași așezare ca `struct Ultra` din shadere.
public struct UltraUniforms: Sendable {
    public static let torches = 4
    /// Raza din ochi prin fiecare punct al ecranului, pentru o unitate de adâncime. `ray0.w` = adâncimea eroului.
    public var ray0 = F4.zero, rayX = F4.zero, rayY = F4.zero
    public var size = F4.zero   // lățime, înălțime, inversele lor
    public var knobs = F4.zero  // torțe, pași prin aer, probe de ocluzie, cât de udă e podeaua
    public var more = F4.zero   // probe pentru umbre moi, adâncimea reliefului, claritate, praful din aer
    public var p0 = F4.zero, p1 = F4.zero, p2 = F4.zero, p3 = F4.zero // poziție, rază
    public var c0 = F4.zero, c1 = F4.zero, c2 = F4.zero, c3 = F4.zero // culoare, putere
    public var m0 = Mat4.zero, m1 = Mat4.zero, m2 = Mat4.zero, m3 = Mat4.zero

    public init(_ f: RenderFrame, quality q: Quality, width: Int, height: Int) {
        let m = f.uniforms.viewProj, x = F3(m.c0.x, m.c1.x, m.c2.x), y = F3(m.c0.y, m.c1.y, m.c2.y), w = F3(m.c0.w, m.c1.w, m.c2.w)
        // ochiul e centrul proiecției, deci punctele de pe o rază respectă trei ecuații liniare
        let det = dot(x, cross(y, w)), k: Float = abs(det) > 1e-9 ? 1 / det : 0, a = cross(y, w) * k, b = cross(w, x) * k, c = cross(x, y) * k, u = f.uniforms, z = dot(w, F3(u.focus.x, u.focus.y, u.focus.z) - F3(u.eye.x, u.eye.y, u.eye.z))
        ray0 = F4(c.x, c.y, c.z, z); rayX = F4(a.x, a.y, a.z, 0); rayY = F4(b.x, b.y, b.z, 0)
        size = F4(Float(width), Float(height), 1 / Float(max(1, width)), 1 / Float(max(1, height)))
        let n = min(Self.torches, q.torches, f.torches.count); knobs = F4(Float(n), Float(q.air), Float(q.occlusion), f.wet); more = F4(Float(q.soft), 0.105, q.sharpen, q.haze)
        func t(_ k: Int) -> (F4, F4, Mat4) { guard k < n else { return (.zero, .zero, .zero) }; let t = f.torches[k]; return (F4(t.p.x, t.p.y, t.p.z, t.r), F4(t.c.x, t.c.y, t.c.z, t.strength), t.viewProj) }
        (p0, c0, m0) = t(0); (p1, c1, m1) = t(1); (p2, c2, m2) = t(2); (p3, c3, m3) = t(3)
    }
}
extension Mat4 { static let zero = Mat4(.zero, .zero, .zero, .zero) }

/// Alege torțele care aruncă umbre. Se schimbă lin: una nouă se aprinde abia după ce alta s-a stins.
struct TorchPicker {
    private(set) var on: [Torch] = []
    mutating func reset() { on = [] }
    mutating func step(_ dt: Float, _ lamps: [(p: F3, c: F3, r: Float)], focus: F3, limit: Int) {
        guard limit > 0 else { on = []; return }
        func score(_ p: F3, _ c: F3, _ r: Float) -> Float { let d = length(F3(p.x - focus.x, 0, p.z - focus.z)); return d > r + 7 ? 0 : max(c.x, c.y, c.z) * r / (2.5 + d) }
        var best: [(s: Float, k: Int)] = []
        for (k, l) in lamps.enumerated() where l.p.y > 0.5 { // cele deja aprinse au un mic avantaj, ca să nu clipească
            let s = score(l.p, l.c, l.r) * (on.contains { $0.p == l.p } ? 1.25 : 1); guard s > 0.05 else { continue }
            if best.count < limit || s > best.last!.s { best.insert((s, k), at: best.firstIndex { $0.s < s } ?? best.count); if best.count > limit { best.removeLast() } }
        }
        for i in on.indices { let keep = best.contains { lamps[$0.k].p == on[i].p }; on[i].strength = min(1, max(0, on[i].strength + (keep ? 2.5 : -2.5) * dt)) }
        on.removeAll { $0.strength <= 0 }
        for b in best where on.count < limit && !on.contains(where: { $0.p == lamps[b.k].p }) { let l = lamps[b.k]; on.append(Torch(p: l.p, c: l.c, r: l.r, strength: min(1, 2.5 * dt))) }
    }
}

/// Ține ritmul cerut: urcă rezoluția cât timp placa video mai are loc și o coboară înainte să apară sacadări.
public struct ScaleGovernor: Sendable, Equatable {
    public private(set) var scale: Float, low: Float, high: Float, budget: Double
    /// Cât a durat în medie un cadru pe placa video, în ultima fereastră.
    public private(set) var gpu = 0.0
    /// Mai e loc și la rezoluția cea mai mare: se folosesc toate probele, ca pe Ultra la 60 de cadre.
    public private(set) var rich = false
    private var sum = 0.0, n = 0, calm = 0, refused = false
    public init(_ q: Quality, fps: Int) { low = q.minScale; high = q.maxScale; scale = q.scale; budget = 1000 / Double(max(1, fps)) }
    /// Timpul unui cadru pe placa video, în milisecunde. `heat` 0…1 = cât de cald e telefonul. Întoarce `true` când rezoluția s-a schimbat.
    public mutating func sample(_ ms: Double, heat: Float = 0) -> Bool {
        guard ms > 0, ms < 500 else { return false }
        sum += ms; n += 1; guard n >= 40 else { return false }
        gpu = sum / Double(n); sum = 0; n = 0; guard low < high else { return false }
        let wasRich = rich, top = max(low, high - (high - low) * min(1, max(0, heat))), was = scale
        if gpu > budget * 0.86, rich { rich = false; refused = true; calm = 0 } else if gpu > budget * 0.86 { scale *= Float((budget * 0.76 / gpu).squareRoot()); calm = 0 }
        else if gpu < budget * 0.62 { calm += 1; if calm >= 3 { if scale >= top - 0.01 { if heat == 0, !refused, gpu < budget * 0.5 { rich = true } } else { scale += 0.05 }; calm = 0 } } else { calm = 0 }
        scale = (min(top, max(low, scale)) * 20 + 0.01).rounded(.down) / 20 // trepte de 5%, în jos; 0,01 acoperă rotunjirea
        return scale != was || rich != wasRich
    }
}
