import Foundation

/// Drumul către un secret. Ce trebuie făcut scrie doar în SECRETE.md; jucătorul află din inscripțiile din lume.
public enum SecretRule: String, Codable, CaseIterable, Sendable {
    case order, untouched, arrowsOnly, swift, relicKill, vault, burningIce, wrecker, trio, grounded, trapKills, gentle, stillness, brink, dry, dummy, heart
}
public struct SecretDef: Codable, Identifiable, Sendable {
    /// Același cu al obiectului primit.
    public let id: String, rarity: Rarity, rule: SecretRule
    public let zone: String?, boss: String?, kind: MissionKind?, relics: [String]?, value: Double?
    /// Inscripția de pe stelă.
    public let hint: String
}
/// Zona ascunsă și ce o deschide.
public struct SecretsDef: Codable, Sendable { public let zone: String, need: Int, camp: String, open: String, items: [SecretDef] }

/// Ce ține minte simularea ca să recunoască un secret.
public struct SecretTrack: Sendable {
    public var bossTime = 0.0, untouched = true, onlyArrows = true, rolled = false
    /// Dușmanii uciși de erou, nu de zonă sau de ei înșiși.
    public var slain = 0
    public var trapKills = 0, dummyHits = 0, dummyT = 0.0, order: [Int] = []
    /// Etaje terminate la rând fără poțiune.
    public var dryFloors = 0, drank = false
    var source = HitSource.melee
}

public extension GameData {
    func secret(_ id: String) -> SecretDef? { secrets.items.first { $0.id == id } }
    var secretItems: [ItemDef] { items.filter(\.isSecret) }
}

extension GameSim {
    /// Dă obiectul secret, o singură dată. ID-ul lui e mereu același, ca telefonul și ceasul să nu îl dubleze.
    func grant(_ x: SecretDef) {
        guard mode != .tutorial, !knownSecrets.contains(x.id), let def = data.item(x.id) else { return }
        knownSecrets.insert(x.id)
        let p = mode == .camp ? loadout.power : mission.power(data)
        reward(.item(Item(id: "secret-" + x.id, def: x.id, rarity: x.rarity, power: max(1, Int(p.rounded()) + 1), slots: loot.runeSlots(3, def.slot, x.rarity))))
        reward(.secret(x.id)); emit(.secret(id: x.id, pos: hero.pos))
    }
    private func check(_ r: SecretRule, _ ok: (SecretDef) -> Bool) {
        for x in data.secrets.items where x.rule == r && (x.zone == nil || x.zone == mission.zone) && (x.kind == nil || x.kind == mission.kind) && !knownSecrets.contains(x.id) { if ok(x) { grant(x) } }
    }
    func secretBossBegins() { track.bossTime = 0; track.untouched = true; track.onlyArrows = true; track.rolled = false }
    func secretBossDied(_ b: BossDef, _ e: Enemy) {
        let t = track, frac = hero.hp / stats.maxHP
        check(.untouched) { $0.boss == b.id && t.untouched }
        check(.arrowsOnly) { $0.boss == b.id && t.onlyArrows }
        check(.swift) { $0.boss == b.id && t.bossTime < ($0.value ?? 0) }
        check(.relicKill) { $0.boss == b.id && t.source == .relic }
        check(.burningIce) { $0.boss == b.id && e.burnT > 0 }
        check(.grounded) { $0.boss == b.id && !t.rolled }
        check(.brink) { $0.boss == b.id && hero.alive && frac < ($0.value ?? 0) }
        check(.heart) { $0.boss == b.id }
    }
    func secretHearth() {
        let lit = hearthsLit, all = props.filter { $0.kind == .hearth }.count
        check(.trio) { x in lit >= all && (x.relics ?? []).allSatisfy { loadout.relics.contains($0) } }
    }
    /// Statul nemișcat lângă o vatră aprinsă și loviturile la manechin.
    func updateSecrets(_ dt: Double) {
        if bossActive { track.bossTime += dt }
        if track.dummyT > 0 { track.dummyT -= dt; if track.dummyT <= 0 { track.dummyHits = 0 } }
        guard mode == .mission, hero.alive, hero.still > 5 else { return }
        check(.stillness) { x in hero.still > (x.value ?? 0) && props.contains { $0.kind == .hearth && $0.used && $0.pos.distance(hero.pos) < 3 } }
    }
    func secretDummy() { track.dummyHits += 1; track.dummyT = 1.4; let n = track.dummyHits; if mode == .camp { check(.dummy) { Double(n) >= ($0.value ?? 0) } } }
    func secretTrap(_ n: Int) { track.trapKills += n; let k = track.trapKills; check(.trapKills) { Double(k) >= ($0.value ?? 0) } }
    /// Verificările de la sfârșitul unei misiuni câștigate.
    func secretFinish() {
        guard mode == .mission || mode == .arena else { return }
        let n = track.slain, crates = props.filter { $0.kind == .crate }
        if mode == .mission { check(.gentle) { _ in n == 0 }; check(.wrecker) { x in Double(crates.count) >= (x.value ?? 1) && crates.allSatisfy(\.used) } }
        if mission.kind == .adancul { track.dryFloors = track.drank ? 0 : track.dryFloors + 1; let f = track.dryFloors; check(.dry) { Double(f) >= ($0.value ?? 0) } }
    }

    // MARK: Pietrele cu semne
    /// Ordinea corectă, desenată pe stela din camera ascunsă a aceleiași misiuni.
    public var stoneOrder: [Int] { Dungeon.stoneOrder(mission.seed, props.filter { $0.kind == .runestone }.count) }
    /// Pentru capturi: aprinde primele pietre, în ordine.
    public func lightStones(_ n: Int) { for t in stoneOrder.prefix(n) { if let k = props.firstIndex(where: { $0.kind == .runestone && $0.tag == t }) { strikeStone(k) } } }
    func strikeStone(_ c: Int) {
        guard !props[c].used else { return }
        let want = stoneOrder, tag = props[c].tag
        track.order.append(tag); props[c].used = true; props[c].t = 0
        let ok = Array(want.prefix(track.order.count)) == track.order
        emit(.stone(pos: props[c].pos, ok: ok))
        if !ok { track.order = []; for k in props.indices where props[k].kind == .runestone { props[k].used = false } }
        else if track.order.count == want.count, want.count > 1 { check(.order) { _ in true } }
    }
    /// Ce scrie pe o stelă și semnele desenate pe ea.
    public func inscription(_ p: Prop) -> (text: String, signs: [Int]) {
        if p.tag == Dungeon.orderTag { return ("The stones sing only in their own order.", stoneOrder) }
        let l = data.secrets.items
        return p.tag >= 0 && p.tag < l.count ? (l[p.tag].hint, []) : (data.secrets.camp, [])
    }
}

extension Dungeon {
    /// Eticheta stelei care arată ordinea pietrelor.
    static let orderTag = 100
    static func stoneOrder(_ seed: UInt64, _ n: Int) -> [Int] { var r = SeededRNG(seed: seed ^ 0x51_6E_5E); return r.shuffled(Array(0..<n)) }
    /// O stelă pe misiune, într-un loc liniștit, cu un indiciu potrivit zonei.
    mutating func placeHints(_ m: MissionConfig, _ d: GameData) {
        var r = SeededRNG(seed: m.seed ^ 0x57E1A)
        if let s = rooms.indices.first(where: { rooms[$0].kind == "puzzle" }) { var t = 0; for k in objects.indices where objects[k].kind == .runestone && objects[k].room == s { objects[k].tag = t; t += 1 } }
        // ordinea pietrelor stă în camera ascunsă
        if rooms.contains(where: { $0.kind == "puzzle" }), let h = rooms.indices.first(where: { rooms[$0].kind == "secret" }), let p = nook(h) { objects.append(PlacedObject(kind: .stela, pos: p, room: h, enemy: nil, tag: Self.orderTag)) }
        let l = d.secrets.items.indices.filter { d.secrets.items[$0].rule != .heart }, own = l.filter { d.secrets.items[$0].zone == m.zone || d.zone(m.zone).boss == d.secrets.items[$0].boss }
        let pick = r.chance(0.6) && !own.isEmpty ? r.pick(own) : r.pick(l)
        let calm = rooms.indices.filter { ["treasure", "hearth", "start"].contains(rooms[$0].kind) }
        for k in r.shuffled(calm) { if let p = nook(k) { objects.append(PlacedObject(kind: .stela, pos: p, room: k, enemy: nil, tag: pick)); return } }
    }
    /// Un loc lângă peretele din spate al camerei, liber și fără să stea în drum.
    private func nook(_ r: Int) -> Vec2? {
        let b = rooms[r]
        // a doua trecere, pentru camerele înghesuite: orice loc liber, dar niciodată lângă intrare
        for (wall, gap, near) in [(true, 1.7, 2), (false, 1.1, 1)] {
            for y in (b.y + 1)..<max(b.y + 2, b.y + b.h - 1) { for x in (b.x + 1)..<max(b.x + 2, b.x + b.w - 1) {
                let p = IPoint(x, y)
                guard self[p].walkable, !wall || self[x, y - 1] == .wall, !wall || self[x, y + 1].walkable, cover(x, y) == 0 else { continue }
                if objects.contains(where: { $0.pos.distance(p.center) < gap }) { continue }
                if (-near...near).contains(where: { j in (-near...near).contains { [.cracked, .gate].contains(self[x + $0, y + j]) } }) { continue }
                return p.center
            } }
        }
        return nil
    }
}

public extension SaveGame {
    /// Poarta din stela taberei se deschide după destule secrete.
    var hiddenZoneOpen: Bool { secrets.count >= GameData.shared.secrets.need }
    var secretsFound: Int { secrets.count }
}
