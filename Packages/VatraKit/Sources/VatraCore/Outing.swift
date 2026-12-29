import Foundation

/// Modurile de pe ceas, în ordinea în care se deschid.
public enum WatchMode: String, Codable, CaseIterable, Sendable {
    case arena, expeditie, duel, zi, adanc
    public var name: String {
        switch self { case .arena: "Arenă"; case .expeditie: "Expediție"; case .duel: "Duel cu boss"; case .zi: "Provocarea zilei"; case .adanc: "Adâncul" }
    }
}

/// Ce aduce o cameră din expediție.
public enum RoomKind: String, Codable, CaseIterable, Sendable {
    case lupta, elita, comoara, vatra, boss
    public var name: String { switch self { case .lupta: "Pândă"; case .elita: "Elită"; case .comoara: "Comoară"; case .vatra: "Vatră"; case .boss: "Boss" } }
    /// Ce câștigi, atât de scurt încât să încapă sub iconiță.
    public var gain: String { switch self { case .lupta: "scurtă"; case .elita: "+ obiect"; case .comoara: "+ monede"; case .vatra: "+ viață"; case .boss: "+ pradă" } }
}

/// Regulile modurilor de pe ceas; valorile stau în `outings.json`.
public struct OutingDef: Codable, Sendable {
    public struct Room: Codable, Sendable { public let waves: [Int], elites: Int, coins: Double, heal: Double, item: Double; public let weight: Double }
    /// După câte victorii pe ceas se deschide modul și câte zone terminate pe telefon ajung în loc.
    public struct Gate: Codable, Sendable { public let wins: Int, zones: Int }
    public let gates: [String: Gate]
    public let rooms: [String: Room]
    /// Câte camere are expediția înainte de boss.
    public let roomsBeforeBoss: Int
    /// Primele lupte: câte, ce valuri, ce dușmani.
    public let firstFights: Int, firstWaves: [[Int]], simple: [String]
    /// Varianta mai ușoară: după câte înfrângeri la rând și cât scad viața și lovitura dușmanilor.
    public let easeAfter: Int, easeHP: Double, easeDamage: Double
    /// Provocarea zilei: riscuri posibile și prada în plus.
    public let dailyRisks: [String], dailyCoins: Int, dailyXP: Int
    /// Bossul din duel și din expediție: de câte ori are viața de pe telefon (nu mai sunt camere înaintea lui).
    public let bossHP: Double
    /// Valurile unui etaj din Adânc.
    public let depthWaves: [Int]
    public func room(_ k: RoomKind) -> Room { rooms[k.rawValue]! }
}

/// Cum arată o singură luptă de pe ceas.
public struct ArenaBrief: Codable, Equatable, Sendable {
    public var waves: [Int], least = 0.0, most = 180.0
    /// Bossul camerei; atunci nu mai vin valuri.
    public var boss: String?
    public var elites = 0, coins = 0.0, heal = 0.0, item = 0.0
    /// Dușmanii care pot veni; `nil` = toți ai zonei.
    public var pool: [String: Double]?
    public var easy = false
    /// De unde începe, după ce aplicația a fost închisă în mijlocul luptei.
    public var fromWave = 0, bossLeft = 1.0
    public init(waves: [Int], least: Double = 0, most: Double = 180) { self.waves = waves; self.least = least; self.most = most }
    /// Arena obișnuită.
    public static func arena(_ w: WatchDef = GameData.shared.watch) -> ArenaBrief { var b = ArenaBrief(waves: w.waves, least: w.minDuration, most: w.maxDuration); b.elites = 1; b.item = w.rewardItemChance; return b }
    /// Regulile care decurg doar din misiune: arena sau un etaj din Adânc.
    public init(for m: MissionConfig, _ d: GameData = .shared) {
        self = .arena(d.watch)
        if m.kind == .adancul { self = ArenaBrief(waves: d.outings.depthWaves, most: .greatestFiniteMagnitude); elites = 1; if m.isBossFloor { boss = d.zone(m.zone).boss } }
    }
}

/// O ieșire de pe ceas, de la plecare până la prada finală. Se ține pe disc, ca lupta să continue și după închiderea aplicației.
public struct Outing: Codable, Equatable, Sendable {
    public var mode: WatchMode, zone: String, difficulty: String, threat: Int, seed: UInt64, rebirth: Int, floor = 0, risks: [String] = []
    /// Camerele alese până acum; ultima e cea în care ești.
    public private(set) var path: [RoomKind] = []
    /// Cele două uși dintre care alegi acum.
    public private(set) var doors: [RoomKind] = []
    public var boss: String?, easy = false, pool: [String: Double]?, first: Int?
    /// Eroul la ultimul loc sigur.
    public var health = 1.0, arrows: Int?, wave = 0, bossLeft = 1.0
    public var xp = 0, coins = 0, kills = 0, time = 0.0, items: [Item] = [], relics: [String] = []
    /// Ziua provocării: poate fi terminată și după miezul nopții.
    public var day: Int?

    public init(_ mode: WatchMode, zone: String, difficulty: String, threat: Int, seed: UInt64, rebirth: Int = 0) {
        self.mode = mode; self.zone = zone; self.difficulty = difficulty; self.threat = threat; self.seed = seed; self.rebirth = rebirth
        path = [mode == .duel ? .boss : .lupta]
    }
    public var rooms: Int { mode == .expeditie ? GameData.shared.outings.roomsBeforeBoss + 1 : 1 }
    public var room: Int { path.count - 1 }
    public var isLast: Bool { path.count >= rooms }
    public var choosing: Bool { !doors.isEmpty }

    public var mission: MissionConfig {
        if mode == .adanc { return MissionConfig.depth(max(1, floor), seed: seed, rebirth: rebirth) }
        // fiecare cameră are altă arenă și alți dușmani, dar aceeași la fiecare încercare
        var m = MissionConfig(zone: zone, difficulty: difficulty, threat: threat, seed: seed &+ UInt64(room) &* 7, rebirth: rebirth)
        m.risks = risks
        return m
    }
    public func brief(_ d: GameData = .shared) -> ArenaBrief {
        let o = d.outings, r = o.room(path.last ?? .lupta); var b = ArenaBrief.arena(d.watch)
        switch mode {
        case .arena: if let f = first, f < o.firstWaves.count { b = ArenaBrief(waves: o.firstWaves[f], most: d.watch.maxDuration); b.item = d.watch.rewardItemChance }
        case .zi: b.item = 1
        case .adanc: b = ArenaBrief(for: mission, d)
        case .expeditie, .duel:
            b = ArenaBrief(waves: r.waves, most: .greatestFiniteMagnitude); b.elites = r.elites; b.coins = r.coins; b.heal = r.heal; b.item = r.item
            if path.last == .boss { b.boss = boss ?? d.zone(zone).boss }
        }
        b.pool = pool; b.easy = easy; b.fromWave = wave; b.bossLeft = bossLeft
        return b
    }

    /// Camera s-a terminat cu bine. Pregătește ușile sau spune că ieșirea s-a încheiat.
    public mutating func cleared(_ d: GameData = .shared) -> Bool {
        wave = 0; bossLeft = 1
        guard mode == .expeditie, !isLast else { return true }
        if path.count == rooms - 1 { doors = [.boss] ; return false }
        var g = SeededRNG(seed: seed ^ UInt64(path.count) &* 0x51_7C), left: [String: Double] = [:]
        for k in RoomKind.allCases where k != .boss && k != path.last { left[k.rawValue] = d.outings.room(k).weight }
        let a = g.pick(weighted: left); left[a] = nil; let b = g.pick(weighted: left)
        doors = [a, b].compactMap(RoomKind.init); return false
    }
    public mutating func choose(_ k: Int) { guard doors.indices.contains(k) else { return }; path.append(doors[k]); doors = [] }
    /// Ține minte unde a rămas lupta.
    public mutating func mark(_ s: GameSim) {
        guard s.outcome == .running else { return }
        health = max(0.05, min(1, s.hero.hp / s.stats.maxHP)); arrows = s.hero.arrows; time = s.earlier + s.time; kills = s.kills
        xp = s.earned.xp; coins = s.earned.coins; items = s.earned.items; relics = s.earned.relics
        wave = max(0, s.wave - 1); // bossul doborât în ultima clipă rămâne doborât: la reluare cade din prima lovitură
        bossLeft = s.enemies.first { $0.id == s.bossID && $0.alive }.map { max(0.05, $0.hp / $0.maxHP) } ?? (s.bossID == nil ? 1 : 0.001)
    }
    /// Lupta din camera de acum, cu eroul așa cum a rămas.
    public func sim(_ l: Loadout, after last: GameSim? = nil, _ d: GameData = .shared) -> GameSim {
        let s = GameSim(mode: .arena, mission: mission, loadout: l, tuning: .watch(d.watch), brief: brief(d), data: d)
        if let last { s.carry(from: last) } else {
            s.hero.hp = s.stats.maxHP * max(0.05, min(1, health)); if let arrows { s.hero.arrows = arrows }
            s.earned = (xp, coins, items, relics); s.kills = kills; s.earlier = time
        }
        if wave == 0, mode == .expeditie { s.hero.hp = min(s.stats.maxHP, s.hero.hp + s.stats.maxHP * s.brief.heal) }
        return s
    }

    /// Provocarea zilei: aceeași pentru toată ziua, făcută pe ceas, fără rețea.
    public static func daily(_ day: Int, zones: [String], difficulty: String, threat: Int, rebirth: Int, _ d: GameData = .shared) -> Outing {
        var g = SeededRNG(seed: UInt64(day) &* 0x9E37_79B9 ^ 0xD1); let z = zones.isEmpty ? "galerii" : g.pick(zones)
        var o = Outing(.zi, zone: z, difficulty: difficulty, threat: threat, seed: UInt64(day) &* 101 &+ 3, rebirth: rebirth)
        o.risks = [g.pick(d.outings.dailyRisks)]; o.day = day; return o
    }
    /// Provocarea pe măsura eroului: prima zonă a zilei pe care o poate duce, cu cea mai grea dificultate și amenințare la îndemână.
    public static func daily(_ day: Int, for s: SaveGame, zones: [String], _ d: GameData = .shared) -> Outing {
        func fit(_ z: String) -> (String, Int)? {
            for k in d.difficulties.reversed() where s.isUnlocked(zone: z, difficulty: k.id) {
                if let t = (1...6).last(where: { MissionConfig(zone: z, difficulty: k.id, threat: $0, seed: 1).power(d) <= s.loadout.power + 1 }) { return (k.id, t) }
            }
            return nil
        }
        var g = SeededRNG(seed: UInt64(day) &* 0x5851_F42D ^ 0x3C), left = zones
        while !left.isEmpty { let z = g.pick(left); if let (k, t) = fit(z) { return daily(day, zones: [z], difficulty: k, threat: t, rebirth: s.rebirths, d) }; left.removeAll { $0 == z } }
        return daily(day, zones: [], difficulty: "scanteie", threat: 1, rebirth: s.rebirths, d)
    }
    /// Ziua locală, ca număr care nu se repetă.
    public static func today(_ now: Date = Date(), _ c: Calendar = .current) -> Int { let x = c.dateComponents([.year, .month, .day], from: now); return (x.year ?? 0) * 10_000 + (x.month ?? 0) * 100 + (x.day ?? 0) }
}
