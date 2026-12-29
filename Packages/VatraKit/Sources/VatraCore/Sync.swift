import Foundation

/// Ce s-a întâmplat pe ceas. Toate operațiile sunt adunări sau „ultima alegere câștigă”, deci ordinea nu contează.
public enum SyncAction: Codable, Equatable, Sendable {
    case reward(Reward)
    case purchase(cost: Int, item: Item)
    case equip(itemID: String, at: Double)
    case arena(won: Bool, kills: Int)
    /// Cel mai adânc etaj atins în Adâncul fără Sfârșit.
    case depth(Int)
    /// Toate cele trei locuri de relicve, cum au rămas după alegere.
    case relics([String?], at: Double)
    /// O treaptă de întărire, cu prețul plătit pe ceas.
    case upgrade(itemID: String, cost: Int)
    /// O treaptă pusă într-o rună.
    case rune(itemID: String, slot: Int, rune: String)
    /// Obiectul de care are nevoie acțiunea ca să poată fi aplicată.
    var needs: String? { switch self { case .equip(let id, _), .upgrade(let id, _), .rune(let id, _, _): id; default: nil } }
}

/// Eveniment cu ID unic: dispozitiv + număr de ordine.
public struct SyncEvent: Codable, Equatable, Identifiable, Sendable {
    public var device: String, seq: Int, action: SyncAction
    /// A câta viață a eroului era când s-a întâmplat (lipsește la evenimentele de dinaintea renașterilor).
    public var life: Int?
    public var id: String { "\(device)#\(seq)" }
    public init(device: String, seq: Int, action: SyncAction, life: Int? = nil) { self.device = device; self.seq = seq; self.action = action; self.life = life }
}

public extension SaveGame {
    func hasApplied(_ e: SyncEvent) -> Bool { marks[e.device]?.contains(e.seq) ?? false }

    /// Aplică evenimentul o singură dată. Efectul și marcajul se salvează împreună, atomic.
    @discardableResult
    mutating func apply(_ e: SyncEvent) -> Bool {
        guard !hasApplied(e) else { return false }
        if isOldLife(e) { applyOldLife(e.action); marks[e.device, default: SyncMark()].insert(e.seq); return true }
        switch e.action {
        case .reward(let r): apply(r)
        case .purchase(let cost, let item):
            // Fără refuz: dacă monedele au fost cheltuite între timp și pe telefon, soldul scade sub zero
            // și se acoperă din câștigurile următoare. Nimic nu se pierde și nimic nu devine gratuit.
            coins -= max(0, cost); apply(Reward.item(item))
        case .equip(let id, let at): equip(id, at: at)
        case .arena(let won, let k): if won { arenaWins += 1 }; kills += k
        case .depth(let n): depthRecord = max(depthRecord, n)
        case .relics(let r, let at): setRelics(r, at: at)
        case .upgrade(let id, let cost):
            // treptele se adună, ca ordinea să nu conteze; un obiect reciclat între timp nu costă nimic
            if let k = inventory.firstIndex(where: { $0.id == id }) { coins -= max(0, cost); inventory[k].power += 1; if let f = inventory[k].full, inventory[k].power >= f { inventory[k].full = nil } }
        case .rune(let id, let slot, let rune): placeRune(item: id, slot: slot, rune: rune)
        }
        marks[e.device, default: SyncMark()].insert(e.seq)
        return true
    }
    /// Evenimentul vine dintr-o viață încheiată între timp pe telefon.
    func isOldLife(_ e: SyncEvent) -> Bool { (e.life ?? 0) < rebirths }
    /// Aplică un lot de la ceas. Întoarce câte evenimente au fost noi.
    @discardableResult
    mutating func apply(batch: [SyncEvent]) -> Int {
        // ce schimbă un obiect vine după obiecte, ca o ordine greșită să nu piardă alegerea
        var n = 0
        for e in batch where e.action.needs == nil { if apply(e) { n += 1 } }
        for e in batch { if let id = e.action.needs { if item(id) == nil && !hasApplied(e) && !isOldLife(e) && recentlyMissing(id) { continue }; if apply(e) { n += 1 } } }
        if n > 0 { revision += 1 }
        return n
    }
    /// Obiect necunoscut încă: evenimentul lui poate fi pe drum, deci echiparea rămâne neconfirmată și va fi retrimisă.
    private func recentlyMissing(_ id: String) -> Bool { !id.isEmpty && !id.hasPrefix("start-") && !recycled.contains(id) }
}

/// Starea ceasului: ultimul instantaneu de la telefon + evenimente neconfirmate, ambele pe disc.
public struct WatchState: Codable, Equatable, Sendable {
    public var device: String, nextSeq = 1
    public var base = SaveGame(), pending: [SyncEvent] = []
    public init(device: String = UUID().uuidString) { self.device = device }

    /// Citește starea de pe disc. Salvarea din interior trece prin migrare, iar evenimentele neconfirmate se păstrează
    /// chiar dacă restul nu mai poate fi citit.
    public static func decode(_ d: Data) -> WatchState? {
        guard let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let device = o["device"] as? String else { return nil }
        var w = WatchState(device: device)
        w.nextSeq = o["nextSeq"] as? Int ?? 1
        if let b = o["base"], let bd = try? JSONSerialization.data(withJSONObject: b), let s = try? Migration.decode(bd) { w.base = s }
        for e in o["pending"] as? [Any] ?? [] {
            if let ed = try? JSONSerialization.data(withJSONObject: e), let x = try? JSONDecoder().decode(SyncEvent.self, from: ed) { w.pending.append(x) }
        }
        w.nextSeq = max(w.nextSeq, (w.pending.map(\.seq).max() ?? 0) + 1)
        return w
    }

    /// Ce vede jucătorul: starea telefonului plus tot ce nu a fost încă confirmat.
    public var view: SaveGame { var s = base; s.apply(batch: pending); return s }

    @discardableResult
    public mutating func record(_ a: SyncAction) -> SyncEvent {
        let e = SyncEvent(device: device, seq: nextSeq, action: a, life: base.rebirths)
        nextSeq += 1; pending.append(e)
        return e
    }
    public mutating func record(_ rewards: [Reward]) { rewards.forEach { record(.reward($0)) } }

    /// Primește starea telefonului. Una mai veche e ignorată; evenimentele confirmate dispar din coadă.
    @discardableResult
    public mutating func receive(_ s: SaveGame) -> Bool {
        guard s.version <= SaveGame.currentVersion else { return false }
        if s.saveID == base.saveID && s.revision < base.revision { return false }
        base = s
        pending.removeAll { s.hasApplied($0) }
        // Echiparea unui obiect care nu mai există nicăieri (telefon reinstalat, obiect reciclat) nu s-ar confirma niciodată.
        // Rămâne același eveniment, dar golit, ca telefonul să îl poată bifa.
        var known = Set(s.inventory.map(\.id))
        for e in pending { switch e.action { case .reward(.item(let i)), .purchase(_, let i): known.insert(i.id); default: break } }
        for k in pending.indices { if let id = pending[k].action.needs, !known.contains(id) { pending[k].action = .equip(itemID: "", at: 0) } }
        // dacă ceasul a fost restaurat dintr-o copie veche, numerotarea continuă după ce știe telefonul
        if let m = s.marks[device] { nextSeq = max(nextSeq, m.upTo + 1, (m.extra.max() ?? 0) + 1) }
        return true
    }
}
