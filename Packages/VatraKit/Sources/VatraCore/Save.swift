import Foundation

/// Marcaj de sincronizare per dispozitiv: tot ce are seq <= upTo e aplicat, plus excepțiile din `extra`.
public struct SyncMark: Codable, Equatable, Sendable {
    public var upTo = 0
    public var extra: Set<Int> = []
    public init() {}
    public func contains(_ s: Int) -> Bool { s <= upTo || extra.contains(s) }
    public mutating func insert(_ s: Int) { guard !contains(s) else { return }; extra.insert(s); while extra.remove(upTo + 1) != nil { upTo += 1 } }
}

public struct MerchantStock: Codable, Equatable, Sendable {
    public var items: [Item] = [], relic: String?, sold: Set<String> = [], rerolls = 0
    public init() {}
}

/// Starea completă a progresului. Telefonul deține copia oficială; ceasul primește instantanee.
public struct SaveGame: Codable, Equatable, Sendable {
    public static let currentVersion = 6
    public var version = SaveGame.currentVersion
    public var saveID = UUID().uuidString, revision = 0
    public var xp = 0, coins = 0
    public var inventory: [Item] = []
    public var relics: [String] = ["corn"]
    public var equipped: [Slot: String] = [:]
    public var equippedAt: [Slot: Double] = [:]
    public var relicSlots: [String?] = ["corn", nil, nil]
    /// Când au fost alese relicvele, pe telefon sau pe ceas: ultima alegere câștigă.
    public var relicsAt = 0.0
    public var completed: [String: Int] = [:] // cheia misiunii -> de câte ori
    public var missionsDone = 0, campChestAt = 0, arenaWins = 0, kills = 0
    public var bestPower = 1 // cel mai puternic obiect găsit vreodată
    public var tutorialDone = false
    public var merchant = MerchantStock()
    public var marks: [String: SyncMark] = [:]
    public var recycled: [String] = [] // ultimele obiecte reciclate, ca o echipare întârziată de pe ceas să poată fi confirmată

    // Renașterea Jarului
    public var rebirths = 0, ashEarned = 0, ashDustXP = 0, ashDustCoins = 0
    public var ash: [String: Int] = [:] // nodurile din arbore
    /// Dificultăți deblocate înainte de zonele noi: cine le avea nu le pierde.
    public var legacyDifficulty = 0
    /// Zonele terminate vreodată, în orice viață: tabăra crește cu ele.
    public var everCleared: Set<String> = []
    public var codex: Set<String> = [], secrets: Set<String> = [], combos: Set<String> = []
    public var depthRecord = 0, missionTypes: [String: Int] = [:]

    public init() {
        let s = Loadout.starter
        inventory = [s.melee, s.ranged, s.armor]
        equipped = [.melee: s.melee.id, .ranged: s.ranged.id, .armor: s.armor.id]
        codex = Set(inventory.map(\.codexKey))
    }

    public var level: Int { Formula.level(xp: xp).level }
    public var runePointsTotal: Int { (level - 1) * GameData.shared.progression.runePointsPerLevel + Int(ashFX[.runePoints] ?? 0) }
    public var runePointsSpent: Int { inventory.reduce(0) { $0 + $1.investedPoints() } }
    /// Punctele libere sunt derivate, nu stocate: reciclarea le returnează automat și integral.
    public var runePointsFree: Int { max(0, runePointsTotal - runePointsSpent) }
    public func item(_ id: String) -> Item? { inventory.first { $0.id == id } }
    public func equippedItem(_ s: Slot) -> Item {
        if let id = equipped[s], let i = item(id) { return i }
        let st = Loadout.starter
        return inventory.first { $0.definition().slot == s } ?? (s == .melee ? st.melee : s == .ranged ? st.ranged : st.armor)
    }
    public var loadout: Loadout {
        var r = relicSlots.map { $0.flatMap { relics.contains($0) ? $0 : nil } }
        while r.count < 3 { r.append(nil) }
        return Loadout(melee: equippedItem(.melee), ranged: equippedItem(.ranged), armor: equippedItem(.armor), relics: r, bonus: ashFX, rebirths: rebirths)
    }
    public func isEquipped(_ i: Item) -> Bool { equipped.values.contains(i.id) }

    // MARK: Modificări
    @discardableResult
    public mutating func apply(_ r: Reward) -> Bool {
        switch r {
        case .xp(let v): xp += max(0, v)
        case .coins(let v): coins += v
        case .item(let i): if item(i.id) != nil || recycled.contains(i.id) { return false }; inventory.append(i); found(i)
        case .relic(let id): if relics.contains(id) { coins += GameData.shared.progression.economy.duplicateRelicCoins } else { relics.append(id); if merchant.relic == id { merchant.relic = nil }; if let k = relicSlots.firstIndex(where: { $0 == nil }) { relicSlots[k] = id } }
        case .combo(let id): return combos.insert(id).inserted
        case .secret(let id): return secrets.insert(id).inserted
        }
        return true
    }
    /// Un obiect nou al vieții acesteia: ridică limita de întărire și trezește obiectele păstrate.
    mutating func found(_ i: Item) { bestPower = max(bestPower, i.power); discover(i); awaken() }
    @discardableResult
    public mutating func equip(_ id: String, at when: Double? = nil) -> Bool {
        guard let i = item(id) else { return false }
        let s = i.definition().slot
        let time = when ?? equipTime(s)
        guard time >= (equippedAt[s] ?? 0) else { return false } // ultima alegere câștigă
        equipped[s] = id; equippedAt[s] = time; markSeen(id)
        return true
    }
    /// Momentul unei alegeri făcute acum. Trece mereu înaintea celei vechi, chiar dacă ceasul sistemului a fost dat înapoi.
    public func equipTime(_ s: Slot) -> Double { max(Date().timeIntervalSince1970, (equippedAt[s] ?? 0) + 0.001) }
    public mutating func markSeen(_ id: String) { if let k = inventory.firstIndex(where: { $0.id == id }) { inventory[k].isNew = false } }
    public mutating func setRelic(_ id: String?, slot: Int) { guard slot >= 0, slot < 3 else { return }; relicsAt = relicTime(); place(id, slot) }
    /// Toate locurile deodată, cum vin de pe ceas.
    @discardableResult
    public mutating func setRelics(_ r: [String?], at when: Double) -> Bool { guard when >= relicsAt, r.count == 3 else { return false }; relicSlots = r; relicsAt = when; return true }
    public func relicTime() -> Double { max(Date().timeIntervalSince1970, relicsAt + 0.001) }
    /// Cum ar arăta locurile cu relicva pusă acolo.
    public func relics(with id: String?, slot: Int) -> [String?] { var s = self; s.place(id, slot); return s.relicSlots }
    private mutating func place(_ id: String?, _ slot: Int) {
        guard slot >= 0, slot < 3 else { return }
        if let id { guard relics.contains(id) else { return }; for k in relicSlots.indices where relicSlots[k] == id { relicSlots[k] = relicSlots[slot] } }
        relicSlots[slot] = id
    }
    /// Investește în runa aleasă; schimbarea runei cere mai întâi resetarea locului.
    @discardableResult
    public mutating func investRune(item id: String, slot: Int, rune: String) -> Bool {
        guard let i = item(id), i.slots.indices.contains(slot), let r = GameData.shared.rune(rune), runePointsFree >= r.cost * (i.slots[slot].tier + 1) else { return false }
        return placeRune(item: id, slot: slot, rune: rune)
    }
    /// Fără verificarea punctelor: pe ceas au fost deja verificate. Dacă între timp au fost folosite și pe telefon, următoarele niveluri le acoperă.
    @discardableResult
    mutating func placeRune(item id: String, slot: Int, rune: String) -> Bool {
        guard let k = inventory.firstIndex(where: { $0.id == id }), slot >= 0, slot < inventory[k].slots.count, let r = GameData.shared.rune(rune), inventory[k].slots[slot].options.contains(rune) else { return false }
        var s = inventory[k].slots[slot]
        if let c = s.chosen, c != rune, s.tier > 0 { return false }
        guard s.tier < inventory[k].tierCap(r) else { return false }
        s.chosen = rune; s.tier += 1; inventory[k].slots[slot] = s
        return true
    }
    public mutating func resetRunes(item id: String) { if let k = inventory.firstIndex(where: { $0.id == id }) { for s in inventory[k].slots.indices { inventory[k].slots[s].chosen = nil; inventory[k].slots[s].tier = 0 } } }
}

public enum SaveError: Error { case corrupt, tooNew, missing }

/// Citire și scriere sigure: sumă de control, scriere atomică, copie de rezervă, migrare.
public struct SaveStore: Sendable {
    public let main: URL, backup: URL
    public init(directory: URL, name: String = "vatra") {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        main = directory.appendingPathComponent(name + ".json"); backup = directory.appendingPathComponent(name + ".backup.json")
    }
    struct Envelope: Codable { var format = 1; var checksum: String; var payload: String }

    static func checksum(_ s: String) -> String {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for b in s.utf8 { h = (h ^ UInt64(b)) &* 0x100_0000_01b3 }
        return String(h, radix: 16)
    }
    public static func encode<T: Encodable>(_ v: T) throws -> Data {
        let e = JSONEncoder(); e.outputFormatting = [.sortedKeys]
        let p = String(decoding: try e.encode(v), as: UTF8.self)
        return try JSONEncoder().encode(Envelope(checksum: checksum(p), payload: p))
    }
    static func payload(_ d: Data) throws -> Data {
        guard let e = try? JSONDecoder().decode(Envelope.self, from: d), checksum(e.payload) == e.checksum else { throw SaveError.corrupt }
        return Data(e.payload.utf8)
    }
    /// Copia bună anterioară devine backup, apoi fișierul nou îl înlocuiește atomic pe cel vechi.
    public func write<T: Encodable>(_ v: T) throws {
        let d = try Self.encode(v)
        if let old = try? Data(contentsOf: main), (try? Self.payload(old)) != nil { try old.write(to: backup, options: .atomic) }
        try d.write(to: main, options: .atomic)
    }
    // MARK: Copii dinaintea renașterii
    private func snapshotURL(_ n: String) -> URL { main.deletingLastPathComponent().appendingPathComponent(n + ".copie.json") }
    /// Copie separată, pe care salvările obișnuite nu o ating. Se verifică după scriere.
    public func snapshot(_ s: SaveGame, _ name: String = "renastere") throws {
        try Self.encode(s).write(to: snapshotURL(name), options: .atomic)
        guard let back = readSnapshot(name), back == s else { throw SaveError.corrupt }
    }
    public func readSnapshot(_ name: String = "renastere") -> SaveGame? {
        (try? Data(contentsOf: snapshotURL(name))).flatMap { try? Self.payload($0) }.flatMap { try? Migration.decode($0) }
    }
    /// Întoarcerea la copie. Revizia trece peste cea curentă, ca ceasul să accepte starea mai veche.
    public func restoreSnapshot(over current: SaveGame, _ name: String = "renastere") -> SaveGame? {
        guard var s = readSnapshot(name) else { return nil }
        s.revision = max(s.revision, current.revision) + 1
        return s
    }
    public func readPayload() throws -> Data {
        var found = false
        for u in [main, backup] { if let d = try? Data(contentsOf: u) { found = true; if let p = try? Self.payload(d) { return p } } }
        throw found ? SaveError.corrupt : SaveError.missing
    }
    public func load() throws -> SaveGame {
        var failure = SaveError.missing
        for (k, u) in [main, backup].enumerated() {
            guard FileManager.default.fileExists(atPath: u.path) else { continue }
            do {
                var s = try Migration.decode(try Self.payload(try Data(contentsOf: u)))
                // Copia de rezervă e mai veche decât ce știe ceasul: o revizie mult mai mare îl face să o accepte.
                if k == 1 && failure != .missing { s.revision += 10_000 }
                return s
            } catch SaveError.tooNew { throw SaveError.tooNew } catch { failure = .corrupt }
        }
        throw failure
    }
    /// Încarcă progresul. Un fișier ilizibil e păstrat deoparte, niciodată șters.
    /// `readOnly`: progresul e făcut de o versiune mai nouă a jocului și nu trebuie suprascris.
    public func loadOrNew() -> SaveGame { open().save }
    public func open() -> (save: SaveGame, readOnly: Bool) {
        do { return (try load(), false) } catch SaveError.missing { return (SaveGame(), false) } catch SaveError.tooNew { return (SaveGame(), true) } catch {
            let q = main.deletingLastPathComponent().appendingPathComponent("deteriorat-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.copyItem(at: main, to: q)
            return (SaveGame(), false)
        }
    }
}

/// Migrări pe JSON brut, câte una pentru fiecare versiune.
public enum Migration {
    public static func decode(_ data: Data) throws -> SaveGame {
        guard var o = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw SaveError.corrupt }
        var v = o["version"] as? Int ?? 1
        if v > SaveGame.currentVersion { throw SaveError.tooNew }
        while v < SaveGame.currentVersion { o = steps[v]!(o); v += 1; o["version"] = v }
        // Câmpurile lipsă primesc valorile unei salvări noi.
        let def = try JSONSerialization.jsonObject(with: JSONEncoder().encode(SaveGame())) as! [String: Any]
        for (k, x) in def where o[k] == nil { o[k] = x }
        return try JSONDecoder().decode(SaveGame.self, from: JSONSerialization.data(withJSONObject: o))
    }
    /// Curba de XP de dinaintea versiunii 5, păstrată aici doar ca să se poată citi salvările vechi.
    static func oldXP(forLevel l: Int) -> Int { Int(90 * pow(Double(l), 1.45)) }
    static func oldTotalXP(toReach l: Int) -> Int { l <= 1 ? 0 : (1..<l).reduce(0) { $0 + oldXP(forLevel: $1) } }
    /// Același nivel și aceeași parte din drumul spre următorul, pe curba nouă.
    static func rescaledXP(_ xp: Int) -> Int {
        let top = GameData.shared.progression.maxLevel; var l = 1, x = max(0, xp)
        while l < top, x >= oldXP(forLevel: l) { x -= oldXP(forLevel: l); l += 1 }
        if l >= top { return Formula.totalXP(toReach: top) + x }
        let need = Formula.xpForLevel(l)
        return Formula.totalXP(toReach: l) + min(need - 1, Int((Double(need) * Double(x) / Double(oldXP(forLevel: l))).rounded(.up)))
    }
    static let steps: [Int: ([String: Any]) -> [String: Any]] = [
        // v1: "gold" și "level"/"xpInto"; obiectele aveau câmpuri cu nume lungi și o singură rună.
        1: { o in
            var o = o
            o["coins"] = o["gold"] ?? 0; o["gold"] = nil
            let lvl = o["level"] as? Int ?? 1
            o["xp"] = oldTotalXP(toReach: lvl) + (o["xpInto"] as? Int ?? 0); o["level"] = nil; o["xpInto"] = nil
            if let inv = o["inventory"] as? [[String: Any]] {
                o["inventory"] = inv.map { i -> [String: Any] in
                    var s: [[String: Any]] = []
                    if let r = i["rune"] as? String { s = [["o": [r], "c": r, "t": i["runeTier"] as? Int ?? 1]] }
                    return ["i": i["id"] ?? UUID().uuidString, "d": i["def"] ?? "sabia", "r": i["rarity"] ?? "comun", "p": i["power"] ?? 1, "s": s, "n": false]
                }
            }
            return o
        },
        // v2: ID-urile evenimentelor aplicate stăteau într-o listă; acum există marcaje per dispozitiv.
        2: { o in
            var o = o
            var marks: [String: [String: Any]] = [:]
            for s in o["appliedEvents"] as? [String] ?? [] {
                let p = s.split(separator: "#"); guard p.count == 2, let n = Int(p[1]) else { continue }
                var m = marks[String(p[0])] ?? ["upTo": 0, "extra": [Int]()]
                m["extra"] = (m["extra"] as! [Int]) + [n]; marks[String(p[0])] = m
            }
            o["marks"] = marks; o["appliedEvents"] = nil
            return o
        },
        // v3: limita de întărire se calcula din inventarul curent; acum se ține minte cel mai bun obiect găsit.
        3: { o in
            var o = o
            o["bestPower"] = (o["inventory"] as? [[String: Any]])?.compactMap { $0["p"] as? Int }.max() ?? 1
            return o
        },
        // v4: jocul avea cinci zone, iar Bolta o deschidea pe următoarea dificultate. Dificultățile câștigate atunci rămân deschise,
        // tabăra își păstrează trofeele, iar Codexul pornește cu tot ce e deja în inventar. Nivelurile cer mai mult XP: nivelul atins rămâne.
        4: { o in
            var o = o
            o["xp"] = rescaledXP(o["xp"] as? Int ?? 0)
            let done = (o["completed"] as? [String: Any]).map { Array($0.keys) } ?? []
            o["legacyDifficulty"] = done.contains { $0.hasPrefix("bolta-flacara-") || $0.contains("-infern-") } ? 2 : done.contains { $0.hasPrefix("bolta-scanteie-") || $0.contains("-flacara-") } ? 1 : 0
            o["everCleared"] = Array(Set(done.compactMap { $0.split(separator: "-").first.map(String.init) }))
            o["codex"] = Array(Set((o["inventory"] as? [[String: Any]] ?? []).compactMap { i in (i["d"] as? String).map { $0 + ((i["r"] as? String) == "unic" ? "!unic" : "") } }))
            return o
        },
        // v5: relicvele se pot alege și de pe ceas; `relicsAt` pornește de la zero, deci prima alegere nouă câștigă.
        5: { $0 },
    ]
}
