import Foundation

public enum Tile: UInt8, Sendable {
    case void, floor, decor, plank, wall, pillar, light, liquid, cracked, gate
    public var walkable: Bool { self == .floor || self == .decor || self == .plank }
    /// Proiectilele trec peste lichid.
    public var blocksShots: Bool { !(walkable || self == .liquid || self == .void) }
}

public struct IPoint: Hashable, Sendable {
    public var x: Int, y: Int
    public init(_ x: Int, _ y: Int) { self.x = x; self.y = y }
    public var center: Vec2 { Vec2(Double(x) + 0.5, Double(y) + 0.5) }
    static let dirs = [IPoint(0, -1), IPoint(1, 0), IPoint(0, 1), IPoint(-1, 0)] // N E S V
    static func + (a: IPoint, b: IPoint) -> IPoint { IPoint(a.x + b.x, a.y + b.y) }
    static func * (a: IPoint, k: Int) -> IPoint { IPoint(a.x * k, a.y * k) }
}
public extension Vec2 { var tile: IPoint { IPoint(Int(x.rounded(.down)), Int(y.rounded(.down))) } }

public enum ObjectKind: String, Sendable { case enemy, elite, chest, secretChest, hearth, crate, start, boss, blacksmith, merchant, dummy, campChest, map, exit, stela, runestone, ancient }
public struct PlacedObject: Sendable { public var kind: ObjectKind, pos: Vec2, room: Int, enemy: String?, target = false, tag = -1 }
public struct Room: Sendable { public var id: String, kind: String, x: Int, y: Int, w: Int, h: Int, onMainPath: Bool
    public func contains(_ p: Vec2, margin: Double = 0) -> Bool { p.x > Double(x) + margin && p.y > Double(y) + margin && p.x < Double(x + w) - margin && p.y < Double(y + h) - margin }
}

/// Nivel: grilă de tile-uri + obiecte. Generat determinist din seed.
public struct Dungeon: Sendable {
    public private(set) var width: Int, height: Int
    public private(set) var tiles: [Tile]
    public var objects: [PlacedObject] = [], rooms: [Room] = []
    public var start = Vec2.zero
    public var zone: String
    /// Ce acoperă podeaua: 1 gheață, 2 miere, 3 loc inundat la maree. Gol dacă zona nu are așa ceva.
    public private(set) var cover: [UInt8] = []
    public func cover(_ x: Int, _ y: Int) -> UInt8 { !cover.isEmpty && x >= 0 && y >= 0 && x < width && y < height ? cover[y * width + x] : 0 }
    public func cover(_ p: Vec2) -> UInt8 { let t = p.tile; return cover(t.x, t.y) }
    public var vents: [Vent] = [], hands: [ClockHand] = []
    public var version = 0 // crește la fiecare modificare de tile, pentru re-mesh

    init(width: Int, height: Int, zone: String) { self.width = width; self.height = height; self.zone = zone; tiles = Array(repeating: .void, count: width * height) }
    public subscript(_ x: Int, _ y: Int) -> Tile {
        get { x >= 0 && y >= 0 && x < width && y < height ? tiles[y * width + x] : .void }
        set { if x >= 0 && y >= 0 && x < width && y < height { tiles[y * width + x] = newValue; version += 1 } }
    }
    public subscript(_ p: IPoint) -> Tile { get { self[p.x, p.y] } set { self[p.x, p.y] = newValue } }

    // MARK: Interogări
    public func walkable(_ p: Vec2) -> Bool { self[p.tile].walkable }
    /// Linie liberă între două puncte.
    public func clear(_ a: Vec2, _ b: Vec2, shots: Bool) -> Bool {
        let n = max(1, Int(a.distance(b) / 0.2))
        for i in 0...n {
            let t = self[a.lerp(b, Double(i) / Double(n)).tile]
            if shots ? t.blocksShots : !t.walkable { return false }
        }
        return true
    }
    /// Drum drept liber pentru un corp cu raza dată, nu doar pentru un punct.
    public func bodyClear(_ a: Vec2, _ b: Vec2, radius: Double) -> Bool {
        let d = b - a
        if d.length < 0.2 { return true }
        let r = min(radius, 0.42), s = d.normalized.perpendicular * r
        return clear(a, b, shots: false) && clear(a + s, b + s, shots: false) && clear(a - s, b - s, shots: false)
    }
    /// Distanțe BFS de la un punct; -1 = inaccesibil.
    public func flood(from s: Vec2, openCracked: Bool = false, openGate: Bool = false, limit: Int = .max) -> [Int] {
        var d = Array(repeating: -1, count: tiles.count)
        let p = s.tile
        guard p.x >= 0, p.y >= 0, p.x < width, p.y < height else { return d }
        var q = [p]; q.reserveCapacity(512)
        d[p.y * width + p.x] = 0
        var i = 0
        while i < q.count {
            let c = q[i]; i += 1
            let dc = d[c.y * width + c.x]
            if dc >= limit { continue }
            for v in IPoint.dirs {
                let n = c + v
                guard n.x >= 0, n.y >= 0, n.x < width, n.y < height, d[n.y * width + n.x] < 0 else { continue }
                let t = self[n]
                if t.walkable || (openCracked && t == .cracked) || (openGate && t == .gate) { d[n.y * width + n.x] = dc + 1; q.append(n) }
            }
        }
        return d
    }

    // MARK: Hărți fixe
    public static func fixed(_ id: String, zone: String, seed: UInt64 = 1, data: GameData = .shared) -> Dungeon {
        let t = data.map(id)
        var g = Dungeon(width: t.width + 2, height: t.height + 2, zone: zone)
        g.stamp(t.rows, at: IPoint(1, 1), room: 0)
        g.rooms = [Room(id: id, kind: t.kind, x: 1, y: 1, w: t.width, h: t.height, onMainPath: true)]
        g.start = g.objects.first { $0.kind == .start }?.pos ?? Vec2(4, 4)
        if t.kind == "arena" { var r = SeededRNG(seed: seed &+ 77); g.layMechanic(data.zone(zone).mechanic, &r) }
        return g
    }

    mutating func stamp(_ rows: [[Character]], at o: IPoint, room: Int, secret: Bool = false) {
        var multi: [Character: [IPoint]] = [:]
        for (j, r) in rows.enumerated() {
            for (i, c) in r.enumerated() {
                let p = IPoint(o.x + i, o.y + j)
                func put(_ t: Tile, _ k: ObjectKind? = nil) { self[p] = t; if let k { objects.append(PlacedObject(kind: k, pos: p.center, room: room, enemy: nil)) } }
                switch c {
                case "#", "+": put(.wall)
                case ".": put(.floor)
                case ",": put(.decor)
                case "~": put(.liquid)
                case "=": put(.plank)
                case "o": put(.pillar)
                case "*": put(.light)
                case "x": put(.cracked)
                case "e": put(.floor, .enemy)
                case "E": put(.floor, .elite)
                case "c": put(.floor, secret ? .secretChest : .chest)
                case "b": put(.floor, .crate)
                case "S": put(.floor, .start)
                case "F": put(.floor, .blacksmith)
                case "N": put(.floor, .merchant)
                case "M": put(.floor, .dummy)
                case "K": put(.floor, .campChest)
                case "P": put(.floor, .map)
                case "I": put(.floor, .stela)
                case "r": put(.floor, .runestone)
                case "a": put(.floor, .ancient)
                case "H", "B": put(.floor); multi[c, default: []].append(p)
                default: break
                }
            }
        }
        for (c, ps) in multi {
            let s = ps.reduce(Vec2.zero) { $0 + $1.center } * (1 / Double(ps.count))
            objects.append(PlacedObject(kind: c == "H" ? .hearth : .boss, pos: s, room: room, enemy: nil))
        }
    }

    // MARK: Generare
    struct Door { var p: IPoint, dir: Int } // p = tile-ul cu coordonata minimă din pereche

    static func doors(_ rows: [[Character]]) -> [Door] {
        var r: [Door] = []
        let h = rows.count, w = rows[0].count
        for y in 0..<h { for x in 0..<w where rows[y][x] == "+" {
            if y == 0 || y == h - 1 { if x + 1 < w, rows[y][x + 1] == "+", x == 0 || rows[y][x - 1] != "+" { r.append(Door(p: IPoint(x, y), dir: y == 0 ? 0 : 2)) } }
            else if y + 1 < h, rows[y + 1][x] == "+", rows[y - 1][x] != "+" { r.append(Door(p: IPoint(x, y), dir: x == 0 ? 3 : 1)) }
        } }
        return r
    }
    /// Una dintre cele 8 simetrii ale camerei.
    static func transform(_ rows: [[Character]], _ k: Int) -> [[Character]] {
        var r = rows
        if k & 1 != 0 { r = r.map { $0.reversed() } }
        if k & 2 != 0 { r.reverse() }
        if k & 4 != 0 { r = (0..<r[0].count).map { x in r.map { $0[x] } } }
        return r
    }

    private struct Node { var room: Int, doors: [Door], origin: IPoint }

    public static func generate(_ m: MissionConfig, data: GameData = .shared) -> Dungeon {
        // Fiecare încercare are propriul sub-seed, deci rezultatul rămâne determinist.
        for attempt in 0..<200 {
            var rng = SeededRNG(seed: m.seed &* 0x100_0000_01B3 &+ UInt64(attempt) &* 7919 &+ UInt64(data.zoneIndex(m.zone)))
            if var g = m.kind == .labirint ? maze(m, &rng) : attemptLayout(m, chain(m), &rng, data), g.isCompletable(for: m) {
                g.populate(m, &rng, data)
                g.layMechanic(data.zone(m.zone).mechanic, &rng)
                g.placeHints(m, data)
                return g
            }
        }
        fatalError("Generare imposibilă pentru \(m)")
    }

    /// Camerele de pe drumul principal, după tipul misiunii.
    static func chain(_ m: MissionConfig) -> [String] {
        switch m.kind {
        case .drum: ["fight", "hearth", "fight", "hearth", "fight", "hearth", "boss"]
        case .supravietuire: ["siege"]
        case .escorta: ["fight", "fight", "hearth", "fight", "fight", "hearth"]
        case .vanatoare: ["fight", "fight", "hearth", "fight", "fight"]
        case .labirint: []
        case .bosi: ["hearth", "boss"]
        case .adancul: m.isBossFloor ? ["hearth", "boss"] : ["fight", "hearth", "fight"]
        }
    }
    private static func attemptLayout(_ m: MissionConfig, _ chain: [String], _ rng: inout SeededRNG, _ data: GameData) -> Dungeon? {
        let size = 180
        var g = Dungeon(width: size, height: size, zone: m.zone)
        var occupied: [Room] = []
        var corridorCells = Set<IPoint>()
        func pool(_ kind: String) -> [RoomTemplate] { data.rooms.filter { $0.kind == kind && ($0.zone == "*" || $0.zone == m.zone) } }
        func free(_ x: Int, _ y: Int, _ w: Int, _ h: Int) -> Bool {
            guard x > 3, y > 3, x + w < size - 3, y + h < size - 3 else { return false }
            for o in occupied where x < o.x + o.w + 2 && o.x < x + w + 2 && y < o.y + o.h + 2 && o.y < y + h + 2 { return false }
            for c in corridorCells where c.x >= x - 2 && c.x < x + w + 2 && c.y >= y - 2 && c.y < y + h + 2 { return false }
            return true
        }
        var used = Set<String>()
        func place(_ kind: String, from n: inout Node, main: Bool, secret: Bool = false, gate: Bool = false) -> Node? {
            for door in rng.shuffled(n.doors) {
                var temps = rng.shuffled(pool(kind))
                // camerele ascunse care pot duce mai departe
                if kind == "secret", !pool("vault").isEmpty { temps.removeAll { $0.zone == "*" } }
                temps.sort { !used.contains($0.id) && used.contains($1.id) } // întâi camere nefolosite
                // camerele specifice zonei apar mai des
                if rng.chance(0.55) { temps.sort { $0.zone != "*" && $1.zone == "*" && !used.contains($0.id) } }
                for t in temps.prefix(5) {
                    for k in rng.shuffled(Array(0..<8)).prefix(5) {
                        let rows = transform(t.rows, k)
                        let ds = doors(rows).filter { $0.dir == (door.dir + 2) % 4 }
                        guard !ds.isEmpty else { continue }
                        let d2 = rng.pick(ds)
                        let len = secret ? 2 : 3 + rng.int(3)
                        let v = IPoint.dirs[door.dir]
                        let from = n.origin + door.p
                        let target = from + v * (len + 1)
                        let o = IPoint(target.x - d2.p.x, target.y - d2.p.y)
                        guard free(o.x, o.y, rows[0].count, rows.count) else { continue }
                        let side = v.x == 0 ? IPoint(1, 0) : IPoint(0, 1)
                        let cells = (1...len).flatMap { i in [from + v * i, from + v * i + side] }
                        // coridorul nu are voie să treacă prin alte camere sau coridoare
                        let clash = cells.contains { c in corridorCells.contains(c) || occupied.contains { r in !(r.x == n.origin.x && r.y == n.origin.y) && c.x >= r.x - 1 && c.x <= r.x + r.w && c.y >= r.y - 1 && c.y <= r.y + r.h } }
                        if clash { continue }
                        let idx = g.rooms.count
                        g.stamp(rows, at: o, room: idx, secret: secret)
                        let room = Room(id: t.id, kind: kind, x: o.x, y: o.y, w: rows[0].count, h: rows.count, onMainPath: main)
                        g.rooms.append(room); occupied.append(room); used.insert(t.id)
                        cells.forEach { g[$0] = rng.chance(0.15) ? .decor : .floor; corridorCells.insert($0) }
                        for e in [from, target] { g[e] = .floor; g[e + side] = .floor }
                        if secret { g[from] = .cracked; g[from + side] = .cracked }
                        if gate { g[target] = .gate; g[target + side] = .gate }
                        n.doors.removeAll { $0.p == door.p }
                        return Node(room: idx, doors: doors(rows).filter { $0.p != d2.p }, origin: o)
                    }
                }
            }
            return nil
        }
        // Camera de start
        let st = rng.pick(pool("start")), srows = transform(st.rows, rng.int(8))
        let so = IPoint(size / 2, size / 2)
        g.stamp(srows, at: so, room: 0)
        let r0 = Room(id: st.id, kind: "start", x: so.x, y: so.y, w: srows[0].count, h: srows.count, onMainPath: true)
        g.rooms = [r0]; occupied = [r0]
        var nodes = [Node(room: 0, doors: doors(srows), origin: so)]
        // Drumul principal: trei vetre, cu lupte între ele, apoi boss.
        for kind in chain {
            guard let n = place(kind, from: &nodes[nodes.count - 1], main: true, gate: kind == "boss") else { return nil }
            nodes.append(n)
        }
        let mainCount = nodes.count
        func branch(_ kind: String, count: Int, secret: Bool = false) -> Int {
            var done = 0
            for i in rng.shuffled(Array(0..<(mainCount - 1))) where done < count {
                if var n = Optional(nodes[i]), let b = place(kind, from: &n, main: false, secret: secret) { nodes[i] = n; nodes.append(b); done += 1 }
            }
            return done
        }
        switch m.kind {
        case .drum:
            guard branch("secret", count: 1 + rng.int(2), secret: true) >= 1, branch("treasure", count: 2 + rng.int(2)) >= 1 else { return nil }
            _ = branch("fight", count: 1)
            _ = branch("puzzle", count: 1)
            // o cameră ascunsă în spatele camerei ascunse
            if !pool("vault").isEmpty { for i in nodes.indices where g.rooms[nodes[i].room].kind == "secret" { if let b = place("vault", from: &nodes[i], main: false, secret: true) { nodes.append(b); break } } }
        case .vanatoare: _ = branch("treasure", count: 2); _ = branch("secret", count: 1, secret: true); _ = branch("fight", count: 1)
        case .escorta: _ = branch("treasure", count: 1); _ = branch("secret", count: 1, secret: true)
        case .adancul: _ = branch("treasure", count: 1); if rng.chance(0.35) { _ = branch("secret", count: 1, secret: true) }
        default: break
        }
        // Pereți în jurul oricărui tile deschis
        for y in 1..<(size - 1) { for x in 1..<(size - 1) where g.tiles[y * size + x] == .void {
            outer: for j in -1...1 { for i in -1...1 { let t = g.tiles[(y + j) * size + x + i]; if t != .void && t != .wall { g.tiles[y * size + x] = .wall; break outer } } }
        } }
        g.crop(margin: 3)
        g.start = g.objects.first { $0.kind == .start }!.pos
        return g
    }

    private mutating func crop(margin: Int) {
        var x0 = width, y0 = height, x1 = 0, y1 = 0
        for y in 0..<height { for x in 0..<width where tiles[y * width + x] != .void { x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) } }
        x0 -= margin; y0 -= margin; x1 += margin; y1 += margin
        let w = x1 - x0 + 1, h = y1 - y0 + 1
        var t = Array(repeating: Tile.void, count: w * h)
        for y in 0..<h { for x in 0..<w { t[y * w + x] = self[x + x0, y + y0] } }
        width = w; height = h; tiles = t
        for i in objects.indices { objects[i].pos -= Vec2(Double(x0), Double(y0)) }
        for i in rooms.indices { rooms[i].x -= x0; rooms[i].y -= y0 }
    }

    /// Adevărat dacă nivelul poate fi terminat: vetrele fără secrete și fără poartă, bossul cu poarta deschisă, restul cu pereții sparți.
    public func isCompletable(for m: MissionConfig) -> Bool {
        let c = Dungeon.chain(m)
        return isCompletable(hearths: m.kind == .labirint ? 3 : c.filter { $0 == "hearth" || $0 == "siege" }.count, boss: c.contains("boss"))
    }
    public func isCompletable(hearths want: Int = 3, boss needsBoss: Bool = true) -> Bool {
        guard let s = objects.first(where: { $0.kind == .start }) else { return false }
        let base = flood(from: s.pos), gate = flood(from: s.pos, openGate: true), all = flood(from: s.pos, openCracked: true, openGate: true)
        func at(_ d: [Int], _ p: Vec2) -> Bool { let t = p.tile; return d[t.y * width + t.x] >= 0 }
        var hearths = 0, boss = false
        for o in objects {
            switch o.kind {
            case .hearth: if !at(base, o.pos) { return false }; hearths += 1
            case .boss: if at(base, o.pos) || !at(gate, o.pos) { return false }; boss = true
            case .secretChest, .ancient: if at(gate, o.pos) || !at(all, o.pos) { return false }
            case .stela, .crate: if !at(all, o.pos) { return false }
            default: if !at(gate, o.pos) { return false }
            }
        }
        return hearths == want && boss == needsBoss
    }

    private mutating func populate(_ m: MissionConfig, _ rng: inout SeededRNG, _ d: GameData) {
        let pool = m.enemies(d), diff = d.difficulty(m.difficulty)
        let density = diff.density * (1 + d.threat.densityPerThreat * Double(m.threat - 1)) * (m.rules(d).contains(.haita) ? d.rules.modes.packDensity : 1)
        let elite = diff.eliteChance + d.threat.elitePerThreat * Double(m.threat - 1)
        var extra: [PlacedObject] = []
        for i in objects.indices where objects[i].kind == .enemy || objects[i].kind == .elite {
            objects[i].enemy = rng.pick(weighted: pool)
            if objects[i].kind == .enemy, rng.chance(elite) { objects[i].kind = .elite }
            // densitate: inamici suplimentari lângă cei existenți
            var k = density - 1 + 0.35
            while rng.chance(k) {
                k -= 1
                let p = objects[i].pos + Vec2.fromAngle(rng.range(0, 6.283)) * rng.range(0.9, 1.6)
                if walkable(p), clear(objects[i].pos, p, shots: false) { extra.append(PlacedObject(kind: .enemy, pos: p, room: objects[i].room, enemy: rng.pick(weighted: pool))) }
            }
        }
        objects += extra
        let fights = rooms.indices.filter { rooms[$0].kind == "fight" }
        // ținte la vânătoare: câte una în fiecare luptă de pe drum
        if m.kind == .vanatoare {
            var left = d.mission(.vanatoare).count ?? 4
            for r in fights.sorted(by: { rooms[$0].onMainPath && !rooms[$1].onMainPath }) where left > 0 {
                if let k = objects.indices.first(where: { objects[$0].room == r && objects[$0].enemy != nil }) { objects[k].kind = .elite; objects[k].target = true; left -= 1 }
            }
        }
        if d.zone(m.zone).mechanic.kind == .sigilii {
            for r in fights { if let p = openSpot(r, &rng, away: 2.5) { objects.append(PlacedObject(kind: .enemy, pos: p, room: r, enemy: "pecete")) } }
        }
    }
    /// Un tile liber al camerei, departe de margini și de lichid.
    private func openSpot(_ r: Int, _ rng: inout SeededRNG, away: Double) -> Vec2? {
        let b = rooms[r]
        for _ in 0..<40 {
            let p = IPoint(b.x + 2 + rng.int(max(1, b.w - 4)), b.y + 2 + rng.int(max(1, b.h - 4)))
            guard self[p] == .floor, (-1...1).allSatisfy({ j in (-1...1).allSatisfy { self[p.x + $0, p.y + j].walkable } }) else { continue }
            if objects.contains(where: { $0.pos.distance(p.center) < 1.2 }) || start.distance(p.center) < away + 3 { continue }
            return p.center
        }
        return nil
    }

    // MARK: Mecanica zonei
    private mutating func layMechanic(_ z: ZoneMechanic, _ rng: inout SeededRNG) {
        var spots: [IPoint] = []
        let calm = rooms.filter { ["start", "secret", "vault", "puzzle"].contains($0.kind) }
        for y in 0..<height { for x in 0..<width where self[x, y].walkable {
            let c = IPoint(x, y).center
            if c.distance(start) > 3, !calm.contains(where: { $0.contains(c) }) { spots.append(IPoint(x, y)) }
        } }
        func near(_ p: IPoint, _ k: [ObjectKind], _ d: Double) -> Bool { objects.contains { k.contains($0.kind) && $0.pos.distance(p.center) < d } }
        let bosses = rooms.filter { $0.kind == "boss" }
        func quiet(_ p: IPoint) -> Bool { bosses.contains { $0.contains(p.center) } || near(p, [.hearth, .chest, .campChest], 2.2) }
        func roomy(_ p: IPoint, _ r: Int) -> Bool { (-r...r).allSatisfy { j in (-r...r).allSatisfy { self[p.x + $0, p.y + j].walkable } } }
        var id = 0
        switch z.kind {
        case .gheata, .miere:
            cover = Array(repeating: 0, count: tiles.count)
            let want = spots.count * z.count / 100, v: UInt8 = z.kind == .gheata ? 1 : 2
            var done = 0, tries = 0
            while done < want, tries < 4000, !spots.isEmpty {
                tries += 1
                let c = rng.pick(spots).center, r = rng.range(1.1, z.kind == .gheata ? 3.1 : 2.0)
                for j in Int(c.y - r)...Int(c.y + r) { for i in Int(c.x - r)...Int(c.x + r) where self[i, j].walkable && self[i, j] != .plank && cover(i, j) == 0 {
                    let q = IPoint(i, j)
                    if q.center.distance(c) < r, q.center.distance(start) > 2.5, !near(q, [.hearth], 1.8) { cover[j * width + i] = v; done += 1 }
                } }
            }
        case .maree:
            cover = Array(repeating: 0, count: tiles.count)
            for p in spots where self[p] != .plank {
                let r = z.count
                if (-r...r).contains(where: { j in (-r...r).contains { self[p.x + $0, p.y + j] == .liquid } }) { cover[p.y * width + p.x] = 3 }
            }
        case .spori, .guri, .glife:
            let free = rng.shuffled(spots.filter { roomy($0, 0) && !quiet($0) && self[$0] != .plank })
            var chosen: [IPoint] = []
            // unul la `count` dale, cu distanță între ele
            for p in free where chosen.count < free.count / z.count { if !chosen.contains(where: { $0.center.distance(p.center) < 2.4 }) { chosen.append(p) } }
            if z.kind == .glife {
                var left = chosen
                while let a = left.popLast() {
                    guard let k = left.indices.filter({ let q = left[$0].center; return q.distance(a.center) < 6.5 && clear(a.center, q, shots: true) }).min(by: { left[$0].center.distance(a.center) < left[$1].center.distance(a.center) }) else { continue }
                    let b = left.remove(at: k); id += 1; vents.append(Vent(id: id, pos: a.center, partner: b.center, phase: rng.unit() * z.every))
                }
            } else { for p in chosen { id += 1; vents.append(Vent(id: id, pos: p.center, partner: nil, phase: rng.unit() * z.every)) } }
        case .limbi:
            for b in rooms where ["fight", "siege", "arena"].contains(b.kind) {
                var best: (p: Vec2, r: Double)?
                for y in (b.y + 2)..<(b.y + b.h - 2) { for x in (b.x + 2)..<(b.x + b.w - 2) {
                    let c = Vec2(Double(x), Double(y)) + Vec2(0.5, 0.5)
                    var r = 1.0
                    while r < z.size, stride(from: 0.0, to: 6.283, by: 0.35).allSatisfy({ let t = self[(c + Vec2.fromAngle($0) * (r + 0.6)).tile]; return t.walkable || t == .liquid }) { r += 0.4 }
                    if c.distance(start) < r + 2 { continue }
                    let v = r - c.distance(Vec2(Double(b.x) + Double(b.w) / 2, Double(b.y) + Double(b.h) / 2)) * 0.05
                    if v > (best.map { $0.r } ?? 0) { best = (c, v) }
                } }
                if let q = best, q.r > 1.9 { id += 1; hands.append(ClockHand(id: id, pos: q.p, angle: rng.range(0, 6.283), rate: z.every * (rng.chance(0.5) ? 1 : -1) * rng.range(0.85, 1.15), length: min(z.size, q.r))) }
            }
        case .stalactite, .sigilii, .puls, .ecou: break
        }
    }

    // MARK: Labirint
    /// Labirint din celule de 3×3 cu câteva bucle, trei vetre în fundături și cufere pe la colțuri.
    private static func maze(_ m: MissionConfig, _ rng: inout SeededRNG) -> Dungeon {
        let n = 8, s = 4, o = 4, size = n * s + 1 + 2 * o
        var g = Dungeon(width: size, height: size, zone: m.zone)
        for y in o..<(size - o) { for x in o..<(size - o) { g[x, y] = .wall } }
        func corner(_ c: IPoint) -> IPoint { IPoint(o + 1 + c.x * s, o + 1 + c.y * s) }
        func carve(_ c: IPoint) { let p = corner(c); for j in 0..<3 { for i in 0..<3 { g[p.x + i, p.y + j] = rng.chance(0.12) ? .decor : .floor } } }
        func join(_ a: IPoint, _ v: IPoint) { let p = corner(a); for k in 0..<3 { g[IPoint(p.x + (v.x == 1 ? 3 : v.x == -1 ? -1 : k), p.y + (v.y == 1 ? 3 : v.y == -1 ? -1 : k))] = .floor } }
        func inside(_ c: IPoint) -> Bool { c.x >= 0 && c.y >= 0 && c.x < n && c.y < n }
        var seen: Set<IPoint> = [IPoint(0, 0)], stack = [IPoint(0, 0)], links: [IPoint: Int] = [:]
        carve(IPoint(0, 0))
        while let c = stack.last {
            guard let v = rng.shuffled(IPoint.dirs).first(where: { inside(c + $0) && !seen.contains(c + $0) }) else { stack.removeLast(); continue }
            let q = c + v; seen.insert(q); carve(q); join(c, v); links[c, default: 0] += 1; links[q, default: 0] += 1; stack.append(q)
        }
        let ends = rng.shuffled(seen.filter { links[$0] == 1 && $0 != IPoint(0, 0) }.sorted { ($0.y, $0.x) < ($1.y, $1.x) })
        // vetrele cât mai departe una de alta și de intrare
        var hearths: [IPoint] = []
        for _ in 0..<3 {
            let far = seen.sorted { ($0.y, $0.x) < ($1.y, $1.x) }.filter { !hearths.contains($0) }.max { a, b in
                func v(_ c: IPoint) -> Double { ([IPoint(0, 0)] + hearths).map { $0.center.distance(c.center) }.min()! + (links[c] == 1 ? 1.5 : 0) }
                return v(a) < v(b) }!
            hearths.append(far)
        }
        for _ in 0..<9 { let c = IPoint(rng.int(n), rng.int(n)), v = rng.pick(IPoint.dirs); if inside(c + v), !hearths.contains(c), !hearths.contains(c + v) { join(c, v) } }
        let all = Room(id: "labirint", kind: "maze", x: o, y: o, w: n * s + 1, h: n * s + 1, onMainPath: true)
        g.rooms = [all]
        func add(_ k: ObjectKind, _ c: IPoint, _ room: Int, _ d: Vec2 = .zero) { g.objects.append(PlacedObject(kind: k, pos: corner(c).center + Vec2(1, 1) + d, room: room, enemy: nil)) }
        add(.start, IPoint(0, 0), 0)
        for h in hearths { let p = corner(h); g.rooms.append(Room(id: "firida", kind: "hearth", x: p.x - 1, y: p.y - 1, w: 5, h: 5, onMainPath: true)); add(.hearth, h, g.rooms.count - 1); add(.enemy, h, g.rooms.count - 1, Vec2(-0.9, 0.9)); add(.enemy, h, g.rooms.count - 1, Vec2(0.9, -0.9)) }
        var free = rng.shuffled(seen.filter { !hearths.contains($0) && $0.x + $0.y > 2 }.sorted { ($0.y, $0.x) < ($1.y, $1.x) })
        for c in ends.filter({ !hearths.contains($0) && $0.x + $0.y > 1 }).prefix(4) { add(.chest, c, 0); free.removeAll { $0 == c } }
        for c in free.prefix(15) { add(rng.chance(0.1) ? .elite : .enemy, c, 0); if rng.chance(0.4) { add(.enemy, c, 0, Vec2(0.8, 0.6)) } }
        for c in free.dropFirst(15).prefix(8) { add(.crate, c, 0, Vec2(-1, -1)) }
        for c in free.dropFirst(23).prefix(7) { g[corner(c)] = .light }
        g.start = g.objects[0].pos
        return g
    }
}
