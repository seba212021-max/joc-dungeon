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

public enum ObjectKind: String, Sendable { case enemy, elite, chest, secretChest, hearth, crate, start, boss, blacksmith, merchant, dummy, campChest, map, exit }
public struct PlacedObject: Sendable { public var kind: ObjectKind, pos: Vec2, room: Int, enemy: String? }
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
    public static func fixed(_ id: String, zone: String, data: GameData = .shared) -> Dungeon {
        let t = data.map(id)
        var g = Dungeon(width: t.width + 2, height: t.height + 2, zone: zone)
        g.stamp(t.rows, at: IPoint(1, 1), room: 0)
        g.rooms = [Room(id: id, kind: t.kind, x: 1, y: 1, w: t.width, h: t.height, onMainPath: true)]
        g.start = g.objects.first { $0.kind == .start }?.pos ?? Vec2(4, 4)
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
            if var g = attemptLayout(m, &rng, data), g.isCompletable() {
                g.populate(m, &rng, data)
                return g
            }
        }
        fatalError("Generare imposibilă pentru \(m)")
    }

    private static func attemptLayout(_ m: MissionConfig, _ rng: inout SeededRNG, _ data: GameData) -> Dungeon? {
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
        for kind in ["fight", "hearth", "fight", "hearth", "fight", "hearth", "boss"] {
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
        guard branch("secret", count: 1 + rng.int(2), secret: true) >= 1, branch("treasure", count: 2 + rng.int(2)) >= 1 else { return nil }
        _ = branch("fight", count: 1)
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
    public func isCompletable() -> Bool {
        guard let s = objects.first(where: { $0.kind == .start }) else { return false }
        let base = flood(from: s.pos), gate = flood(from: s.pos, openGate: true), all = flood(from: s.pos, openCracked: true, openGate: true)
        func at(_ d: [Int], _ p: Vec2) -> Bool { let t = p.tile; return d[t.y * width + t.x] >= 0 }
        var hearths = 0, boss = false
        for o in objects {
            switch o.kind {
            case .hearth: if !at(base, o.pos) { return false }; hearths += 1
            case .boss: if at(base, o.pos) || !at(gate, o.pos) { return false }; boss = true
            case .secretChest: if at(gate, o.pos) || !at(all, o.pos) { return false }
            default: if !at(gate, o.pos) { return false }
            }
        }
        return hearths == 3 && boss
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
    }
}
