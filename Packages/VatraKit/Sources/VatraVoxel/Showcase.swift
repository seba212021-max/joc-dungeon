import Foundation
import VatraCore

/// Scena din spatele meniurilor: un alcov de piatră cu eroul pe piedestal, fierarul la nicovală sau negustorul la tarabă.
public struct Showcase: Sendable {
    public enum Kind: Sendable { case hero, smith, merchant }
    public var kind: Kind, loadout: Loadout, item: Item?
    /// Rotirea trasă cu degetul, în radiani.
    public var angle: Float = 0
    /// Unde cade scena pe ecran: centrul pe orizontală, între -1 și 1.
    public var center: Float = -0.55
    /// Sub 1, scena se depărtează, ca să încapă într-o coloană îngustă.
    public var zoom: Float = 1
    public init(kind: Kind, loadout: Loadout, item: Item? = nil) { self.kind = kind; self.loadout = loadout; self.item = item }
}

extension ModelLibrary {
    /// Alcovul: podea de lespezi, zid cu firidă și rune, stâlpi legați în bronz, draperii.
    mutating func alcove() {
        var m = Mesh(); let w = F3(1, 1, 1)
        for x in -10..<10 { for z in -2..<4 { m.box(F3(Float(x), -0.3, Float(z)), F3(Float(x) + 1, 0, Float(z) + 1), color: w * (0.62 + 0.12 * hash(x, z)), layer: .flagstone, variant: Int(hash(x, z, 4) * 3), faces: 4 | 16) } }
        for x in -10..<10 { for y in 0..<5 { let deep = (x == -1 || x == 0) && y < 3, z: Float = deep ? -2.0 : -1.6; m.box(F3(Float(x), Float(y), z - 0.4), F3(Float(x) + 1, Float(y) + 1, z), color: w * (0.66 + 0.16 * hash(x, y, 7)) * (deep ? 0.75 : 1), layer: hash(x, y, 2) > 0.75 ? .stone : .brick, variant: Int(hash(x, y, 5) * 3), faces: 1 | 2 | 16) } }
        for x in -10..<10 { m.box(F3(Float(x), 0, -1.6), F3(Float(x) + 1, 0.16, -1.42), color: w * 0.8, layer: .stone, variant: x + 10) }
        for x: Float in [-1.32, 1.02] { m.box(F3(x, 0, -1.72), F3(x + 0.3, 3.0, -1.3), color: w * 0.9, layer: .stone, variant: x < 0 ? 0 : 1); for y: Float in [0.3, 2.55] { m.box(F3(x - 0.04, y, -1.76), F3(x + 0.34, y + 0.13, -1.26), color: hex(0xD99A48), layer: .bronze) } }
        m.box(F3(-1.5, 3.0, -1.76), F3(1.5, 3.3, -1.24), color: w * 0.92, layer: .stone, variant: 2); m.box(F3(-0.16, 2.92, -1.3), F3(0.16, 3.36, -1.18), color: hex(0xE8A850), layer: .bronze); m.box(F3(-0.07, 3.05, -1.19), F3(0.07, 3.23, -1.14), color: F3(1, 0.5, 0.14), layer: .ember, emissive: 1)
        for x: Float in [-3.6, 2.6] { m.box(F3(x, 0.75, -1.58), F3(x + 0.95, 2.95, -1.52), color: hex(0x8E2F28), layer: .cloth); m.box(F3(x - 0.08, 2.92, -1.6), F3(x + 1.03, 3.02, -1.48), color: hex(0xD99A48), layer: .bronze); m.box(F3(x, 0.75, -1.525), F3(x + 0.95, 0.86, -1.505), color: hex(0xE8B050), layer: .cloth)
            for (dx, dy, s) in [(0.475, 1.95, 0.2), (0.475, 1.62, 0.12), (0.475, 2.25, 0.12)] as [(Float, Float, Float)] { m.box(F3(x + dx - s, dy - s * 0.35, -1.52), F3(x + dx + s, dy + s * 0.35, -1.5), color: hex(0xF0C060), layer: .cloth) } }
        models["alcov"] = Model(parts: [Part(mesh: add(m), joint: .zero, role: .still)], gait: .still, height: 4)
        // piedestal rotund, cu inel de rune
        single("piedestal", 32, 9, 32, 0.052) { b in
            for y in 0..<9 { let r: Float = y < 2 ? 15.8 : y < 7 ? 13.6 : 14.8; b.ball(16, Float(y) + 0.5, 16, r, 0.7, r, Vox(y < 2 ? 0x625C6C : y < 7 ? 0x7A7484 : 0x948C9E)) }
            b.paint(.bronze()) { _, y, _ in y == 7 || y == 2 }; b.speckle(Vox(0x5E5868), 0.06)
            for k in 0..<16 { let a = Float(k) * 0.3927; b.ball(16 + 13.4 * cos(a), 4.7, 16 + 13.4 * sin(a), 1, k % 2 == 0 ? 1.4 : 0.8, 1, Vox(0xFFB04A, 1)) }
            for k in 0..<120 { let a = Float(k) * 0.05236; b[Int(16 + 11 * cos(a)), 8, Int(16 + 11 * sin(a))] = (k / 5) % 3 == 0 ? .bronze() : Vox(0xFF9A38, 0.9) }
        }
    }
}

extension SceneComposer {
    /// Pornește trei lovituri de ciocan, cu scântei la fiecare.
    public func startForging() { forgeT = 0; forgeHits = 0 }
    public func updateShowcase(_ dt64: Double) {
        guard let s = showcase else { return }
        let dt = Float(min(dt64, 0.05)); advance(dt)
        if forgeT >= 0 {
            forgeT += dt
            if forgeHits < 3, forgeT > 0.27 + Float(forgeHits) * 0.42 {
                forgeHits += 1; let p = F3(0.42, 0.98, 0.35)
                burst(p, F3(1, 0.62, 0.18), forgeHits == 3 ? 46 : 22, speed: 3, size: 0.045, life: 0.7, up: 3.2, e: 1, spread: 0.08); flashes.append(Flash(p: p + F3(0, 0.3, 0.3), c: F3(1, 0.6, 0.2), r: 3, t: 0, dur: 0.3, power: 1.3)); shake = max(shake, 0.25)
            }
            if forgeT > 1.7 { forgeT = -1 }
        }
        if rng.chance(dt64 * (s.kind == .smith ? 16 : 6)) { mote(F3(r(-1.6, 1.6), r(0, 0.6), r(-1.3, 0.8)), F3(1, 0.6, 0.22), size: 0.022, life: 2.4, up: 0.4) }
        let i = s.item ?? s.loadout.melee; if i.rarity >= .unic, rng.chance(dt64 * 9) { let at = s.kind == .hero ? F3(0.45, 1.2, 0.3) : itemSpot(s); mote(at + F3(r(-0.3, 0.3), r(-0.4, 0.4), r(-0.1, 0.3)), rarityColor(i.rarity), size: 0.03, life: 0.8, up: 0.5) }
    }
    private func itemSpot(_ s: Showcase) -> F3 { s.kind == .smith ? (forgeT >= 0 ? F3(0.42, 1.12, 0.45) : F3(0.5, 1.72, 0.45)) : F3(0.62, 1.12, 0.95) }

    func showcaseFrame(_ s: Showcase, aspect: Float) -> RenderFrame {
        for i in buckets.indices { buckets[i].removeAll(keepingCapacity: true) }
        outlines.removeAll(keepingCapacity: true)
        var lights: [PointLight] = [], blend: [FXVertex] = [], add: [FXVertex] = []; let one = F4(1, 1, 1, 0)
        func put(_ id: String, _ m: Affine, _ fx: F4 = .zero) { buckets[lib.mesh(id)].append(Instance(m, tint: one, fx: fx)) }
        func person(_ m: Model, _ root: Affine, _ p: Pose, rim: F3) -> (hand: Affine, offhand: Affine, body: Affine, parts: [Affine]) {
            let a = Animator.solve(m, root: root, p)
            for (i, t) in a.parts.enumerated() where m.parts[i].from <= p.phase && p.phase <= m.parts[i].to { buckets[m.parts[i].mesh].append(Instance(t, tint: one, fx: F4(0, 0, 0.6, 0))); outlines[m.parts[i].mesh, default: []].append(Instance(t, tint: F4(rim.x, rim.y, rim.z, 1), fx: F4(0.7, 0, 0, 0))) }
            return (a.hand, a.offhand, a.parts[0], a.parts)
        }
        func hold(_ i: Item, _ t: Affine) { let id = lib.mesh(i.definition().model), c = i.rarity == .comun ? F3(0.95, 0.62, 0.28) : rarityColor(i.rarity); buckets[id].append(Instance(t, tint: one, fx: F4(0, 0, 0.6, charm(i.rarity)))); outlines[id, default: []].append(Instance(t, tint: F4(c.x, c.y, c.z, 1), fx: F4(0.7, 0, 0, 0))) }
        /// Obiectul mare, plutind și rotindu-se încet deasupra unui semn runic.
        func float(_ i: Item, _ at: F3) {
            let y = at + F3(0, 0.05 * sin(time * 1.6), 0), spin = Affine.rotY(sin(time * 0.6) * 0.7 + s.angle), d = i.definition(), c = rarityColor(i.rarity)
            if d.slot == .armor { let m = lib.model(d.model); var p = Pose(); p.time = time; _ = person(m, .move(y - F3(0, 0.62, 0)) * spin * .scale(s.kind == .merchant ? 0.6 : 0.72), p, rim: c) }
            else { let id = lib.mesh(d.model), m = lib.meshes[id], e = m.hi - m.lo, k = (s.kind == .merchant ? 1.0 : 1.25) / max(e.x, e.y, e.z), flat = d.slot == .ranged && e.x > 0.5
                let lying: Affine = .rotX(-1.2) * .rotZ(0.9), turn: Affine = forgeT >= 0 && s.kind == .smith ? lying : spin
                let show: Affine = flat ? .rotX(1.05) : Affine.rotZ(d.slot == .melee ? -0.6 : -0.2) * Affine.rotY(d.slot == .ranged ? 1.35 : 0.2)
                let fit: Affine = Affine.scale(k) * Affine.move((m.lo + m.hi) * -0.5), t: Affine = Affine.move(y) * turn * show * fit
                buckets[id].append(Instance(t, tint: one, fx: F4(0, 0, 0.7, charm(i.rarity)))); outlines[id, default: []].append(Instance(t, tint: F4(c.x, c.y, c.z, 1), fx: F4(0.7, 0, 0, 0))) }
            disc(&add, y, 0.95, F4(c.x, c.y, c.z, i.rarity >= .unic ? 0.16 : 0.09), billboard: (F3(1, 0, 0), F3(0, 1, 0))); lights.append(PointLight(y + F3(0, 0.1, 0.5), radius: 3, color: c, intensity: 0.35))
        }
        put("alcov", .identity)
        for x: Float in [-1.9, 1.9] { put("felinar", .move(x, 0, -0.95) * .rotY(x < 0 ? 0.5 : -0.5)); lights.append(PointLight(F3(x * 0.95, 1.35, -0.6), radius: 4.4, color: F3(1, 0.62, 0.28), intensity: 0.62 + 0.04 * sin(time * 9 + x))) }
        lights.append(PointLight(F3(0.3, 2.3, 2.3), radius: 5.5, color: F3(1, 0.88, 0.72), intensity: 0.62))
        var p = Pose(); p.time = time
        switch s.kind {
        case .hero:
            put("piedestal", .identity); let m = lib.model("hero_" + s.loadout.armor.definition().style), top: Float = 0.47
            let a = person(m, .move(0, top, 0) * .rotY(0.3 + s.angle), p, rim: heroRim(s.loadout.rebirths)), w = s.loadout.melee
            for (id, t, c) in lib.honors(s.loadout.rebirths, a.parts, time) { buckets[lib.mesh(id)].append(Instance(t, tint: c)) }
            hold(w, a.hand * .rotX(0.45) * .rotZ(0.42)); if w.definition().style == "daggers" { hold(w, a.offhand * .rotX(0.45) * .rotZ(-0.42)) } // lama în lături, ca armura să rămână vizibilă
            hold(s.loadout.ranged, a.body * .move(0, 0.36, -0.34) * .rotZ(0.6) * (lib.meshes[lib.mesh(s.loadout.ranged.definition().model)].hi.x > 0.3 ? .rotX(1.57) : .rotY(1.57)))
            do { let y = top + 0.02, q: Float = 0.78; quadUV(&add, F3(-q, y, -q), F3(q, y, -q), F3(q, y, q), F3(-q, y, q), F4(1, 0.62, 0.22, 0.5), FX.sigil, v0: -1, v1: 1, z: 1, w: time * 0.25) }
        case .smith:
            put("cuptor", .move(-1.55, 0, -0.75) * .rotY(0.45)); lights.append(PointLight(F3(-1.1, 0.8, 0.1), radius: 3.6, color: F3(1, 0.42, 0.12), intensity: 0.7 + 0.1 * sin(time * 13)))
            put("nicovala", .move(0.42, 0, 0.35) * .rotY(0.2) * .scale(1.35))
            if forgeT >= 0, forgeHits < 3 || forgeT < 1.3 { p.attack = min(0.99, (forgeT / 0.42).truncatingRemainder(dividingBy: 1)); p.combo = 2; p.style = "hammer" }
            let a = person(lib.model("fierar"), .move(-0.42, 0, -0.15) * .rotY(0.55), p, rim: F3(1, 0.55, 0.2)); if forgeT >= 0 { buckets[lib.mesh("w_hammer")].append(Instance(a.hand * .rotX(2.4) * .scale(0.75), tint: one, fx: F4(0, 0, 0.6, 0))) }
        case .merchant:
            // stă în fața tarabei, ca să i se vadă fața și turbanul
            put("taraba", .move(0.3, 0, -0.72) * .rotY(-0.22)); _ = person(lib.model("negustor"), .move(-0.46, 0, 0.42) * .rotY(0.42 + 0.12 * sin(time * 0.5)), p, rim: F3(1, 0.75, 0.35))
            lights.append(PointLight(F3(-0.5, 1.7, 1.7), radius: 3.2, color: F3(1, 0.86, 0.66), intensity: 0.6))
        }
        if let i = s.item, s.kind != .hero { float(i, itemSpot(s)) }
        for q in particles { let f = min(1, q.life / (q.max * 0.5)); buckets[0].append(Instance(.move(q.p) * .rotY(q.spin * q.life) * .scale(q.size * f), tint: F4(q.c.x, q.c.y, q.c.z, q.e))) }
        for f in flashes { let k = 1 - f.t / f.dur; lights.append(PointLight(f.p, radius: f.r, color: f.c, intensity: f.power * k * k)) }

        // cameră frontală; mutarea se face după proiecție, ca perspectiva scenei să rămână dreaptă
        let sh = shake * shake * 0.12 * shakeScale, target = F3(sin(time * 71) * sh, (s.kind == .hero ? 1.24 : 1.2) + sin(time * 83) * sh, 0), eye = target + normalize(F3(0, 0.16, 1)) * 6.3
        let shift = Mat4(F4(1, 0, 0, 0), F4(0, 1, 0, 0), F4(0, 0, 1, 0), F4(s.center, 0, 0, 1))
        let vp = shift * Mat4.perspective(fovY: 2 * atan(0.2447 / max(0.4, s.zoom)), aspect: aspect, near: 1, far: 30) * Mat4.look(from: eye, to: target)
        let sunDir = normalize(F3(0.45, 0.9, 0.75)), sm = Mat4.ortho(9, 9, near: 1, far: 30) * Mat4.look(from: sunDir * 12 + F3(0, 1, 0), to: F3(0, 1, 0))
        if lights.count > quality.lights { lights.removeLast(lights.count - quality.lights) }
        var u = Uniforms(viewProj: vp, shadow: sm, eye: F4(eye.x, eye.y, eye.z, time), sun: F4(sunDir.x, sunDir.y, sunDir.z, 0.42), sunColor: F4(1, 0.86, 0.70, Float(lights.count)), sky: F4(0.10, 0.11, 0.19, Float(quality.shadowSize)), ground: F4(0.06, 0.04, 0.05, 0), fog: F4(0.03, 0.02, 0.04, 0), focus: .zero, params: F4(quality.shadows ? 1 : 0, 0.86, quality.bloom ? 1 : 0, 1.05))
        u.shade = F4(0.88, 0.90, 1.12, 0); u.glow = F4(1.05, 1.0, 0.92, 0); u.abyss = F4(0.012, 0.008, 0.016, 0)
        var out = RenderFrame(uniforms: u); out.lights = lights; out.blended = blend; out.additive = add
        out.outlines = outlines.sorted { $0.key < $1.key }.map { Batch(mesh: $0.key, instances: $0.value, castsShadow: false) }
        for (i, b) in buckets.enumerated().reversed() where !b.isEmpty { out.batches.append(Batch(mesh: i, instances: b, castsShadow: i != 0)) }
        return out
    }
}
