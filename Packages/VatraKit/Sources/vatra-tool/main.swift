import Foundation
import VatraCore
import VatraVoxel

setvbuf(stdout, nil, _IOLBF, 0)
let args = CommandLine.arguments
switch args.count > 1 ? args[1] : "" {
case "balance":
    let d = GameData.shared
    let n = args.count > 2 ? Int(args[2])! : 3
    var jobs: [(String, String, Int, Int)] = []
    for df in d.difficulties { for z in d.zones { for t in [1, 4] { for s in 0..<n { jobs.append((z.id, df.id, t, s)) } } } }
    let lock = NSLock(); var out: [String: [BotRun]] = [:]
    DispatchQueue.concurrentPerform(iterations: jobs.count) { k in
        let j = jobs[k], m = MissionConfig(zone: j.0, difficulty: j.1, threat: j.2, seed: UInt64(k * 31 + 7))
        let r = BotRun.play(m, loadout: BotRun.gear(power: m.power(), seed: UInt64(k))).0
        lock.lock(); out["\(j.1) \(j.2) \(j.0)", default: []].append(r); lock.unlock()
    }
    for (k, r) in out.sorted(by: { $0.key < $1.key }) {
        let a = { (f: (BotRun) -> Double) in String(format: "%6.1f", r.map(f).reduce(0, +) / Double(r.count)) }
        print("\(k.padding(toLength: 24, withPad: " ", startingAt: 0)) victorii \(r.filter { $0.outcome == .victory }.count)/\(r.count) neterminate \(r.filter { $0.outcome == .running }.count) timp \(a { $0.time }) boss \(a { $0.bossTime }) vieți \(a { Double($0.livesLeft) }) ucideri \(a { Double($0.kills) }) xp \(a { Double($0.xp) }) monede \(a { Double($0.coins) }) obiecte \(a { Double($0.items) })")
    }
case "stuck":
    // caută misiuni pe care botul nu le termină și arată de ce
    let d = GameData.shared, n = args.count > 2 ? Int(args[2])! : 200, skill = args.count > 3 ? Double(args[3])! : 0.75
    let lock = NSLock(); var wins = 0, lost = 0, lives = 0
    DispatchQueue.concurrentPerform(iterations: n) { k in
        let m = MissionConfig(zone: d.zones[k % 5].id, difficulty: d.difficulties[(k / 5) % 3].id, threat: k % 6 + 1, seed: UInt64(k * 977 + 13))
        let (r, s) = BotRun.play(m, loadout: BotRun.gear(power: m.power(), seed: UInt64(k)), skill: skill, limit: 900)
        lock.lock(); defer { lock.unlock() }
        if r.outcome == .victory { wins += 1; lives += r.livesLeft } else if r.outcome == .defeat { lost += 1 } else {
            print("BLOCAT k=\(k) \(m.key) erou \(s.hero.pos) hp \(s.hero.hp) săgeți \(s.hero.arrows) vetre \(s.hearthsLit) boss \(s.bossActive)")
            for e in s.enemies.sorted(by: { $0.pos.distance(s.hero.pos) < $1.pos.distance(s.hero.pos) }).prefix(3) { print("   \(e.def.id) \(e.state) hp \(Int(e.hp)) \(e.pos) cameră \(e.room) \(s.dungeon[e.pos.tile]) în \(s.dungeon.rooms[e.room].id)") }
        }
    }
    print("victorii \(wins) înfrângeri \(lost) din \(n), vieți medii \(Double(lives) / Double(max(1, wins)))")
case "skill":
    // rata de victorie pe dificultate, la abilitatea dată
    let d = GameData.shared, n = args.count > 2 ? Int(args[2])! : 150, skill = args.count > 3 ? Double(args[3])! : 0.5
    let lock = NSLock(); var out: [String: [BotRun]] = [:]
    DispatchQueue.concurrentPerform(iterations: n) { k in
        let m = MissionConfig(zone: d.zones[k % 5].id, difficulty: d.difficulties[(k / 5) % 3].id, threat: (k / 15) % 6 + 1, seed: UInt64(k * 977 + 13))
        let r = BotRun.play(m, loadout: BotRun.gear(power: m.power(), seed: UInt64(k)), skill: skill, limit: 900).0
        lock.lock(); out["\((k / 5) % 3) \(m.difficulty)", default: []].append(r); lock.unlock()
    }
    for (k, r) in out.sorted(by: { $0.key < $1.key }) {
        func a(_ f: (BotRun) -> Double) -> String { String(format: "%.1f", r.map(f).reduce(0, +) / Double(r.count)) }
        print("  \(k): victorii \(100 * r.filter { $0.outcome == .victory }.count / r.count)% blocate \(r.filter { $0.outcome == .running }.count) vieți \(a { Double($0.livesLeft) }) timp \(a { $0.time }) boss \(a { $0.bossTime }) obiecte \(a { Double($0.items) })")
    }
case "preview":
    // vatra-tool preview <folder> [scene separate prin virgulă, ex. lupta:forja,tabara]
    let dir = URL(fileURLWithPath: args.count > 2 ? args[2] : "out"); try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let list = (args.count > 3 ? args[3] : "tabara,lupta:galerii,lupta:cisterne,lupta:ocna,lupta:forja,lupta:bolta,boss:galerii,boss:cisterne,boss:ocna,boss:forja,boss:bolta").split(separator: ",").map(String.init)
    let W = args.count > 4 ? Int(args[4])! : 960, H = W * 9 / 20 / 4 * 4
    DispatchQueue.concurrentPerform(iterations: list.count) { k in
        let p = list[k].split(separator: ":").map(String.init), t0 = Date()
        let (s, c) = Demo.scene(p[0], zone: p.count > 1 ? p[1] : "galerii")
        let f = c.frame(s, aspect: Float(W) / Float(H))
        let img = SoftwareRenderer.render(f, chunks: c.chunks, width: W, height: H)
        try! img.png().write(to: dir.appendingPathComponent(list[k].replacingOccurrences(of: ":", with: "-") + ".png"))
        var tris = 0
        for i in f.chunks { tris += c.chunks[i].mesh.indices.count / 3 }
        for b in f.batches { tris += ModelLibrary.shared.meshes[b.mesh].indices.count / 3 * b.instances.count }
        let sec = Int(Date().timeIntervalSince(t0) * 10), fx = (f.blended.count + f.additive.count) / 3
        print("\(list[k]): \(f.instanceCount) instanțe, \(f.lights.count) lumini, \(tris) triunghiuri, fx \(fx), \(sec) zecimi s")
    }
case "icons":
    // planșă cu toate iconițele, pentru verificare vizuală
    let S = 96, d = GameData.shared
    var cells: [Bitmap] = d.items.map { Icons.item($0, size: S) } + d.relics.map { Icons.relic($0.id, size: S) } + d.bosses.map { Icons.boss($0.id, size: S) }
    cells += d.runes.map { let r = Icons.rune($0.id); var o = Bitmap(S, S); for y in 0..<90 { for x in 0..<90 { for c in 0..<4 { o.data[((y + 3) * S + x + 3) * 4 + c] = r.data[((y / 10) * 9 + x / 10) * 4 + c] } } }; return o }
    cells.append(Icons.hero(.starter, size: S))
    let cols = 12, rowsN = (cells.count + cols - 1) / cols
    var o = Bitmap(cols * S, rowsN * S)
    for i in stride(from: 0, to: o.data.count, by: 4) { o.data[i] = 38; o.data[i + 1] = 30; o.data[i + 2] = 48; o.data[i + 3] = 255 }
    for (i, b) in cells.enumerated() { for y in 0..<S { for x in 0..<S { let s = (y * S + x) * 4, t = ((i / cols * S + y) * o.width + i % cols * S + x) * 4, a = Int(b.data[s + 3]); for c in 0..<3 { o.data[t + c] = UInt8((Int(b.data[s + c]) * a + Int(o.data[t + c]) * (255 - a)) / 255) } } } }
    try! o.png().write(to: URL(fileURLWithPath: args.count > 2 ? args[2] : "icons.png"))
default: print("Comenzi: balance [n], stuck [n] [abilitate]")
}
