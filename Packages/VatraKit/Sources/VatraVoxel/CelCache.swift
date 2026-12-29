import Foundation

/// Memorie cu limită pentru cadrele ceasului: pleacă întâi ce nu s-a mai folosit de mult, niciodată ce se vede acum.
public struct CelCache<Key: Hashable, Value> {
    private struct Entry { var value: Value, size: Int, used: Int }
    private var all: [Key: Entry] = [:]
    public private(set) var bytes = 0, peak = 0, clock = 0
    /// Cât poate ocupa, în octeți.
    public var limit: Int
    public init(limit: Int) { self.limit = limit }
    /// Limita după memoria pe care sistemul o mai dă aplicației: o parte din ea, între 28 și 110 MB.
    public static func limit(available: Int) -> Int { min(110 << 20, max(28 << 20, available * 2 / 5)) }
    public func has(_ k: Key) -> Bool { all[k] != nil }
    public mutating func get(_ k: Key) -> Value? { guard all[k] != nil else { return nil }; all[k]!.used = clock; return all[k]!.value }
    public mutating func put(_ k: Key, _ v: Value, size: Int) { if let old = all[k] { bytes -= old.size }; all[k] = Entry(value: v, size: size, used: clock); bytes += size; peak = max(peak, bytes) }
    /// Un cadru al jocului a trecut.
    public mutating func tick() { clock += 1; if bytes > limit { shrink(to: limit * 9 / 10) } }
    /// Eliberează până la `goal`; ce s-a folosit în ultimele 30 de cadre rămâne.
    public mutating func shrink(to goal: Int) {
        for (k, e) in all.filter({ $0.value.used < clock - 30 }).sorted(by: { $0.value.used < $1.value.used }) { if bytes <= goal { break }; all[k] = nil; bytes -= e.size }
    }
    public mutating func keep(_ f: (Key) -> Bool) { all = all.filter { f($0.key) }; bytes = all.values.reduce(0) { $0 + $1.size }; peak = bytes }
}

/// Un cadru dintr-o foaie: corpul sau umbra.
public struct CelKey: Hashable, Sendable { public let sheet: String, key: Int, dark: Bool; public init(_ s: String, _ k: Int, _ d: Bool) { sheet = s; key = k; dark = d } }
/// Ce cadre se citesc dinainte. Aceeași regulă în joc și în proba de memorie (`vatra-tool proba-ceas`).
public enum CelPlan {
    /// În ecranul de încărcare, în ordinea importanței: obiectele, eroul, apoi mersul, atacurile și statul pe loc ale celor care apar primii.
    public static func start(hero: String?, foes: [String], info: (String) -> Sheet.Info?) -> [CelKey] {
        var l: [CelKey] = []
        func add(_ n: String, _ codes: [Int]?) { guard let i = info(n) else { return }; for (dark, d) in [(false, i.body), (true, i.shadow)] { l += d.keys.filter { codes?.contains($0 % 64) ?? true }.sorted().map { CelKey(n, $0, dark) } } }
        add(WatchObjects.file, nil); if let hero { add(hero, nil) }
        for c in [4, 12, 0] { for f in foes { add(f, SpritePose.group(c)) } }
        return l
    }
    /// Când un cadru lipsește: restul mișcării lui, în aceeași direcție.
    public static func follow(_ k: CelKey) -> [CelKey] { SpritePose.group(k.key % 64).flatMap { c in [false, true].map { CelKey(k.sheet, k.key / 64 * 64 + c, $0) } } }
    /// Cât se umple dinainte din limită; restul rămâne pentru ce apare pe parcurs.
    public static let ready = 0.8
}
