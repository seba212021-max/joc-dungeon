import Foundation
import VatraCore
import VatraVoxel

/// Texturile se nasc o singură dată, înainte de lucrul în paralel.
enum Shade0 { static let ready: Void = { _ = Sprites.hero(.starter, dir: 0, pose: .idle(0)) }() }
setvbuf(stdout, nil, _IOLBF, 0)
let args = CommandLine.arguments
/// Harta din jurul eroului: @ erou, e dușman, p obiect, ~ lichid, # zid.
func drawMap(_ s: GameSim) {
    let c = s.hero.pos.tile
    for y in (c.y - 10)...(c.y + 10) { print(String((c.x - 14...c.x + 14).map { x -> Character in if x == c.x && y == c.y { return "@" }; if s.enemies.contains(where: { $0.alive && $0.pos.tile == IPoint(x, y) }) { return "e" }; if s.props.contains(where: { $0.pos.tile == IPoint(x, y) }) { return "p" }; let t = s.dungeon[x, y]; return t.walkable ? (t == .decor ? "," : ".") : t == .liquid ? "~" : t == .void ? " " : "#" })) }
}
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
case "cariera":
    // cariera întreagă: cariera [jucători] [renașteri] [dificultăți] [îndemânare] [detalii]
    let n = args.count > 2 ? Int(args[2])! : 6, reb = args.count > 3 ? Int(args[3])! : 3, top = args.count > 4 ? Int(args[4])! : 3, sk = args.count > 5 ? Double(args[5])! : 0.75
    let lock = NSLock(); var all: [(Int, Career)] = []
    DispatchQueue.concurrentPerform(iterations: n) { k in
        var c = Career(seed: UInt64(k * 101 + 5), style: .init(skill: sk)); c.play(rebirths: reb, final: top, limit: 80)
        lock.lock(); all.append((k, c)); lock.unlock()
    }
    for (k, c) in all.sorted(by: { $0.0 < $1.0 }) {
        let r = c.marks.compactMap { m -> Double? in if case .rebirth = m.0 { m.1 } else { nil } }, gaps = zip(r, [0] + r).map { String(format: "%.1f", $0 - $1) }
        print("jucător \(k): renașteri la \(gaps) h, total \(String(format: "%.1f", c.hours)) h, misiuni \(c.missions) de \(Int(c.hours * 3600 / Double(c.missions))) s, înfrângeri \(c.defeats), zid \(Int(c.longestWall)) min (\(c.wallAt)), nivel \(c.save.level), putere \(Int(c.save.loadout.power)), relicve \(c.save.relics.count), Cenușă \(c.save.ashEarned)")
        for b in c.blocked {
            let (r, s) = BotRun.play(b.mission, loadout: b.loadout, skill: sk, limit: 1500)
            print("   BLOCAT \(b.mission.key) seed \(b.mission.seed) la reluare \(r.outcome) \(Int(r.time)) s, \([b.loadout.melee, b.loadout.ranged, b.loadout.armor].map { "\($0.def) \($0.activeRunes)" }) \(b.loadout.relics.compactMap { $0 })")
            print("     erou \(s.hero.pos) hp \(Int(s.hero.hp))/\(Int(s.stats.maxHP)) boss \(s.bossActive) vetre \(s.hearthsLit) țel \(String(describing: s.guidance()))")
            print("     de făcut: \(s.props.filter { !$0.used && ($0.kind == .hearth || $0.kind == .chest || $0.kind == .exit) }.map { "\($0.kind) \($0.pos.tile)" }) în joc: \(s.dungeon[s.hero.pos.tile]) săgeți \(s.hero.arrows) zone \(s.zones.filter { $0.pos.distance(s.hero.pos) < 4 }.count) raze \(s.beams.count)"); drawMap(s)
            for e in s.enemies.sorted(by: { $0.pos.distance(s.hero.pos) < $1.pos.distance(s.hero.pos) }).prefix(4) { print("     \(e.def.id) \(e.state) hp \(Int(e.hp))/\(Int(e.maxHP)) \(e.pos) \(e.natures.map(\.id)) invulnerabil \(e.invulnerable) \(s.dungeon[e.pos.tile])") }
        }
        if args.count > 6 { for (m, h) in c.marks { switch m { case .zone(let z, let x): print("   \(String(format: "%5.2f", h)) h  \(z) \(x)"); case .rebirth(let q): print("   \(String(format: "%5.2f", h)) h  RENAȘTERE \(q)"); case .level(let l): if l % 5 == 0 { print("   \(String(format: "%5.2f", h)) h  nivel \(l)") } } } }
    }
case "combinatii":
    // combinatii [câte] [putere în minus] [runde]: echipamente Mitice la întâmplare, cu toate runele la maximum, contra unor misiuni mult mai grele.
    // Fiecare rundă păstrează cele mai bune și le schimbă câte o piesă, ca să găsească singură combinațiile invincibile.
    let d = GameData.shared, n = args.count > 2 ? Int(args[2])! : 200, minus = args.count > 3 ? Double(args[3])! : 12, rounds = args.count > 4 ? Int(args[4])! : 4
    struct Build { var l: Loadout, score = 0.0, wins = 0, text = "" }
    func piece(_ s: Slot, _ r: inout SeededRNG, _ p: Int) -> Item {
        let def = r.pick(d.items.filter { $0.slot == s && ($0.mythicFX != nil || $0.isSecret) })
        var pool = r.shuffled(d.runes.filter { $0.slots.contains(s) }.map(\.id)), slots: [RuneSlot] = []
        for c in r.shuffled(d.combos).prefix(3) where c.runes.allSatisfy(pool.contains) && slots.isEmpty { for x in c.runes { var z = RuneSlot(options: [x]); z.chosen = x; z.tier = 5; slots.append(z); pool.removeAll { $0 == x } } }
        while slots.count < 3 { let x = pool.removeFirst(); var z = RuneSlot(options: [x]); z.chosen = x; z.tier = 5; slots.append(z) }
        for k in slots.indices { slots[k].tier = min(5, d.rune(slots[k].chosen!)!.values.count) }
        return Item(id: "\(s)", def: def.id, rarity: def.isSecret ? .unic : .mitic, power: p, slots: slots)
    }
    // cât își permite un erou de nivel 60 cu arborele de Cenușă plin; treptele urcă pe rând, întâi pe armă
    let points = args.count > 5 ? Int(args[5])! : 75
    func spend(_ l: inout Loadout) {
        var left = points, going = true
        for k in 0..<3 { l.melee.slots[k].tier = 0; l.ranged.slots[k].tier = 0; l.armor.slots[k].tier = 0 }
        func up(_ i: inout Item, _ k: Int) { let r = d.rune(i.slots[k].chosen!)!, t = i.slots[k].tier; if t < i.tierCap(r), left >= r.cost * (t + 1) { left -= r.cost * (t + 1); i.slots[k].tier += 1; going = true } }
        while going { going = false; for k in 0..<3 { up(&l.melee, k) }; for k in 0..<3 { up(&l.armor, k) }; for k in 0..<3 { up(&l.ranged, k) } }
    }
    func test(_ b: inout Build, _ round: Int) {
        b.score = 0; b.wins = 0; spend(&b.l)
        for k in 0..<4 {
            let z = d.zones[(k * 3 + round) % d.zones.count].id, m = MissionConfig(zone: z, difficulty: "infern", threat: 1, seed: UInt64(k * 71 + round * 13 + 9)), p = Int((m.power() - minus).rounded())
            b.l.melee.power = p; b.l.ranged.power = p; b.l.armor.power = p
            let r = BotRun.play(m, loadout: b.l, skill: 0.85, limit: 600).0
            if r.outcome == .victory { b.wins += 1; b.score += 1 + Double(r.livesLeft) * 0.4 + max(0, 400 - r.time) / 1000 } else { b.score += min(0.6, r.time / 1000) }
        }
        b.text = [b.l.melee, b.l.ranged, b.l.armor].map { "\($0.def)[\($0.activeRunes.joined(separator: " "))]" }.joined(separator: " ") + " | " + b.l.relics.compactMap { $0 }.joined(separator: " ")
    }
    var rng = SeededRNG(seed: 77), pop: [Build] = []
    for round in 0..<rounds {
        var next: [Build] = []
        for k in 0..<n {
            var l = Loadout(melee: piece(.melee, &rng, 1), ranged: piece(.ranged, &rng, 1), armor: piece(.armor, &rng, 1), relics: Array(rng.shuffled(d.relics.map(\.id)).prefix(3)))
            if round > 0 { l = pop[k % max(1, min(pop.count, n / 6))].l; switch rng.int(4) { case 0: l.melee = piece(.melee, &rng, 1); case 1: l.ranged = piece(.ranged, &rng, 1); case 2: l.armor = piece(.armor, &rng, 1); default: l.relics[rng.int(3)] = rng.pick(d.relics.map(\.id).filter { !l.relics.contains($0) }) } }
            next.append(Build(l: l))
        }
        if round > 0 { next += pop.prefix(n / 6) }
        let lock = NSLock(); var done: [Build] = []; let work = next
        DispatchQueue.concurrentPerform(iterations: work.count) { k in var b = work[k]; test(&b, round); lock.lock(); done.append(b); lock.unlock() }
        pop = done.sorted { ($0.score, $0.text) > ($1.score, $1.text) }
        print("runda \(round + 1), putere cu \(Int(minus)) mai mică: 4/4 victorii \(pop.filter { $0.wins == 4 }.count) din \(pop.count), media \(String(format: "%.2f", Double(pop.reduce(0) { $0 + $1.wins }) / Double(pop.count)))")
        for b in pop.prefix(round == rounds - 1 ? 10 : 2) { print("   \(String(format: "%.2f", b.score)) \(b.text)") }
    }
case "stuck":
    // caută misiuni pe care botul nu le termină și arată de ce
    let d = GameData.shared, n = args.count > 2 ? Int(args[2])! : 200, skill = args.count > 3 ? Double(args[3])! : 0.75
    let kinds = args.count > 4 ? args[4].split(separator: ",").compactMap { MissionKind(rawValue: String($0)) } : [.drum]
    let lock = NSLock(); var wins = 0, lost = 0, lives = 0, times: [String: [Double]] = [:]
    DispatchQueue.concurrentPerform(iterations: n) { k in
        let Z = d.zones.count, D = d.difficulties.count, kind = kinds[k % kinds.count]
        let m = kind == .adancul ? .depth(1 + (k / kinds.count) % 60, seed: UInt64(k * 977 + 13)) : MissionConfig(zone: d.zones[(k / kinds.count) % Z].id, difficulty: d.difficulties[(k / kinds.count / Z) % D].id, threat: k % 6 + 1, seed: UInt64(k * 977 + 13), kind: kind)
        let (r, s) = BotRun.play(m, loadout: BotRun.gear(power: m.power(), seed: UInt64(k)), skill: skill, limit: 900)
        lock.lock(); defer { lock.unlock() }
        times["\(kind.rawValue) \(m.zone) \(r.outcome)", default: []].append(r.time)
        if r.outcome == .victory { wins += 1; lives += r.livesLeft } else if r.outcome == .defeat { lost += 1 } else {
            print("BLOCAT k=\(k) \(m.key) erou \(s.hero.pos) hp \(s.hero.hp) săgeți \(s.hero.arrows) vetre \(s.hearthsLit) boss \(s.bossActive)")
            for e in s.enemies.sorted(by: { $0.pos.distance(s.hero.pos) < $1.pos.distance(s.hero.pos) }).prefix(3) { print("   \(e.def.id) \(e.state) hp \(Int(e.hp)) \(e.pos) cameră \(e.room) \(s.dungeon[e.pos.tile]) în \(s.dungeon.rooms[e.room].id)") }
        }
    }
    for (k, v) in times.sorted(by: { $0.key < $1.key }) { print("  \(k): \(v.count), \(Int(v.reduce(0, +) / Double(v.count))) s") }
    print("victorii \(wins) înfrângeri \(lost) din \(n), vieți medii \(Double(lives) / Double(max(1, wins)))")
case "trace":
    // urmărește o misiune care pare blocată: trace <tip> <zonă> <dificultate> <amenințare> <seed> <de la> <până la>
    let m = MissionConfig(zone: args[3], difficulty: args[4], threat: Int(args[5])!, seed: UInt64(args[6])!, kind: MissionKind(rawValue: args[2])!), a = Double(args[7])!, z = Double(args[8])!
    let s = GameSim(mode: .mission, mission: m, loadout: BotRun.gear(power: m.power(), seed: args.count > 9 ? UInt64(args[9])! : 0)); var b = Bot(seed: m.seed, skill: 0.75), n = 0
    while s.outcome == .running, s.time < z {
        let i = b.input(s, 1.0 / 30); s.step(1.0 / 30, i); s.events.removeAll(); n += 1
        if s.time > a, n % 6 == 0 {
            print(String(format: "%.1f erou %.2f %.2f mers %.2f %.2f", s.time, s.hero.pos.x, s.hero.pos.y, i.move.x, i.move.y), "vel \(s.hero.vel.length) rost \(s.hero.rollT) atac \(i.attack) trage \(i.shoot) cd \(s.hero.shootCD) țintă \(s.dungeon[s.hero.pos.tile]) zone \(s.zones.map { "\($0.kind) \($0.life)" }) tele \(s.telegraphs.count)", "obiectiv", b.objective(s).map { "\($0.x),\($0.y)" } ?? "-", s.enemies.filter { $0.alive && $0.state != .asleep }.map { String(format: "%@ %@ %.2f %.2f", $0.def.id, "\($0.state)", $0.pos.x, $0.pos.y) }.prefix(4))
        }
    }
    drawMap(s)
case "skill":
    // rata de victorie pe dificultate, la abilitatea dată
    let d = GameData.shared, n = args.count > 2 ? Int(args[2])! : 150, skill = args.count > 3 ? Double(args[3])! : 0.5
    let lock = NSLock(); var out: [String: [BotRun]] = [:]
    DispatchQueue.concurrentPerform(iterations: n) { k in
        let m = MissionConfig(zone: d.zones[k % d.zones.count].id, difficulty: d.difficulties[(k / d.zones.count) % d.difficulties.count].id, threat: (k / 50) % 6 + 1, seed: UInt64(k * 977 + 13))
        let r = BotRun.play(m, loadout: BotRun.gear(power: m.power(), seed: UInt64(k)), skill: skill, limit: 900).0
        lock.lock(); out["\((k / d.zones.count) % d.difficulties.count) \(m.difficulty)", default: []].append(r); lock.unlock()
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
        if let b = s.enemies.first(where: { $0.boss != nil && $0.state != .asleep }) { print("  boss \(b.pos) erou \(s.hero.pos) viu \(s.hero.alive) rază \(b.radius) scară \(b.scale)") }
        let sec = Int(Date().timeIntervalSince(t0) * 10), fx = (f.blended.count + f.additive.count) / 3
        print("\(list[k]): \(f.instanceCount) instanțe, \(f.lights.count) lumini, \(tris) triunghiuri, fx \(fx), \(sec) zecimi s")
    }
case "ceas":
    // cadre de ceas: ceas <folder> <zonă,zonă…> [arena 0-2]
    let dir = URL(fileURLWithPath: args[2]), zones = (args[3] == "toate" ? Theme.zones + ["gradina"] : args[3].split(separator: ",").map(String.init)), seed = UInt64(args.count > 4 ? args[4] : "0")!
    _ = ModelLibrary.shared; _ = Shade0.ready; _ = WatchLight.noise
    DispatchQueue.concurrentPerform(iterations: zones.count) { k in
        // „boss:zonă” = etajul cu boss
        let n = zones[k].split(separator: ":").map(String.init), z = n.last!, m = MissionConfig(zone: z, difficulty: "scanteie", threat: 1, seed: seed)
        let s: GameSim
        if n[0] == "boss" { s = GameSim(mode: .arena, mission: { var b = MissionConfig.depth(10, seed: seed); b.zone = z; return b }(), loadout: BotRun.gear(power: 6), tuning: .watch()) }
        else if n[0] == "lectie" { s = GameSim(mode: .lesson, mission: MissionConfig(zone: "galerii", difficulty: "scanteie", threat: 1, seed: 7), loadout: BotRun.gear(power: 4), tuning: .watch(), lesson: LessonStep(rawValue: Int(n[1])!)!) }
        else { s = GameSim(mode: .arena, mission: m, loadout: BotRun.gear(power: 4), tuning: .watch()) }
        let t = Date(), p = WatchPreview(s), b = Int(Date().timeIntervalSince(t) * 1000); p.director.tier = -1; p.play()
        try! p.frame().png().write(to: dir.appendingPathComponent("w-\(n.joined(separator: "-"))-calitate.png")); p.director.tier = 0; p.director.step(0.0001, []); let l = p.director.items
        try! p.frame().png().write(to: dir.appendingPathComponent("w-\(n.joined(separator: "-")).png")); print(zones[k], b, "ms", l.count, "piese", l.filter { $0.kind == .glow || $0.kind == .blend }.count, "efecte", p.director.lamps.count, "lumini")
    }
case "atlas":
    // imaginile ceasului, neatinse: atlas <folder>; scripts/pack-atlas.py le strânge pentru aplicații
    let dir = URL(fileURLWithPath: args[2]), d = GameData.shared, t0 = Date(); try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true); _ = Shade0.ready
    var jobs: [(String, () -> Data)] = [(Stage.file("galerii", nil), { Stage.bake(GameSim(mode: .lesson, mission: MissionConfig(zone: "galerii", difficulty: "scanteie", threat: 1, seed: 0), loadout: .starter, tuning: .watch())).packed() })]
    for z in Theme.zones + ["gradina"] { for k in 0..<MissionConfig.arenas { jobs.append((Stage.file(z, k), { Stage.bake(GameSim(mode: .arena, mission: MissionConfig(zone: z, difficulty: "scanteie", threat: 1, seed: UInt64(k)), loadout: .starter, tuning: .watch())).packed() })) } }
    let lock = NSLock(); var total = 0
    func save(_ n: String, _ b: Data) { try! b.write(to: dir.appendingPathComponent(n + ".vatra")); lock.lock(); total += b.count; lock.unlock() }
    DispatchQueue.concurrentPerform(iterations: jobs.count) { save(jobs[$0].0, jobs[$0].1()) }
    save(Sheet.file(WatchObjects.file), WatchObjects.sheet().packed()); save(Sheet.file(Sheet.hero(name: .starter)), Sheet.hero(.starter).packed()); for e in d.enemies { save(Sheet.file(e.id), Sheet.enemy(e.id).packed()) }
    for b in d.bosses { for k in 0..<b.phases.count { save(Sheet.file(Sheet.boss(b.id, k)), Sheet.enemy(b.id, phase: k).packed()) } }
    print("\(jobs.count) scene, \(d.enemies.count) foi, \(total / 1_048_576) MB, \(Int(Date().timeIntervalSince(t0))) s")
case "proba-ceas":
    // memoria și procesorul ceasului, cu botul: proba-ceas <dosarul cu imagini> [limita MB] [de câte ori e ceasul mai încet]
    let dir = URL(fileURLWithPath: args[2]), limit = (args.count > 3 ? Int(args[3])! : 60) << 20, slower = args.count > 4 ? Double(args[4])! : 4, d = GameData.shared
    var files: [String: Sheet.Info] = [:]
    func info(_ n: String) -> Sheet.Info? { if let i = files[n] { return i }; let u = dir.appendingPathComponent(Sheet.file(n) + ".vatra"); guard let b = try? Data(contentsOf: u, options: .mappedIfSafe), let f = SheetFile(b) else { return nil }; files[n] = f.info; return f.info }
    print("limita \(limit >> 20) MB; timpii de procesor sunt înmulțiți cu \(slower)"); let hero = Sheet.hero(name: .starter)
    for z in Theme.zones + ["gradina"] { for duel in [false, true] { for tier in [0, -1] {
        let o = Outing(duel ? .duel : .arena, zone: z, difficulty: "scanteie", threat: 2, seed: 5), s = o.sim(BotRun.gear(power: o.mission.power())), W = Int((Float(s.dungeon.width + s.dungeon.height) * 0.7071 + 6) * Stage.scale) / 8 * 8, H = W
        let w = WatchDirector(sim: s, info: Stage.Info(width: W, height: H, x: Double(s.dungeon.width) / 2, y: Double(s.dungeon.height) / 2)); w.tier = tier; w.settle(SIMD2(6.5, 7.75))
        var c = CelCache<CelKey, Int>(limit: limit), bot = ThumbBot(seed: 3), foes = Array(o.mission.enemies().keys), cold = 0, coldFrames = 0, worst = 0, ms: [Double] = [], items = 0, frames = 0
        if let b = d.boss(s.brief.boss ?? "") { foes = [Sheet.boss(b.id, 0)] }
        func size(_ k: CelKey) -> Int? { (k.dark ? info(k.sheet)?.shadow : info(k.sheet)?.body)?[k.key].map { $0.w * $0.h * 4 } }
        for k in CelPlan.start(hero: hero, foes: foes, info: info) { if Double(c.bytes) > Double(limit) * CelPlan.ready { break }; if let n = size(k) { c.put(k, 0, size: n) } }
        let dt = tier < 0 ? 1.0 / 30 : 1.0 / 60
        while s.outcome == .running, s.time < 240 {
            let t = Date(); for _ in 0..<(tier < 0 ? 2 : 1) { s.step(1.0 / 60, bot.input(s, 1.0 / 60)) }; w.step(dt, s.drainEvents()); ms.append(Date().timeIntervalSince(t) * 1000 * slower); frames += 1; items = max(items, w.items.count)
            c.tick(); var here = 0
            for i in w.items where i.kind == .body || i.kind == .shadow { let k = CelKey(i.sheet == WatchDirector.hero ? hero : i.sheet, i.key, i.kind == .shadow); if c.get(k) != nil { continue }; guard let n = size(k) else { continue }; here += n; c.put(k, 0, size: n); for q in CelPlan.follow(k) where !c.has(q) { if let n = size(q) { c.put(q, 0, size: n) } } }
            if here > 0 { cold += 1; coldFrames += here; worst = max(worst, here) }
        }
        ms.sort(); func at(_ q: Double) -> String { String(format: "%.1f", ms[min(ms.count - 1, Int(Double(ms.count) * q))]) }
        print(z.padding(toLength: 10, withPad: " ", startingAt: 0), duel ? "duel " : "arenă", tier < 0 ? "calitate   " : "performanță", "vârf \(c.peak >> 20) MB,", "cadre cu citire pe loc \(cold) din \(frames), cea mai mare \(worst >> 10) KB,", "procesor \(at(0.5)) / \(at(0.99)) / \(at(1)) ms,", "\(items) piese", s.outcome == .victory ? "" : "(înfrângere)")
    } } }
case "shadere":
    // sursele shaderelor de ceas și cazuri cu imaginea pe care trebuie s-o dea fiecare: vezi scripts/check-watch-shaders.mjs
    let dir = URL(fileURLWithPath: args[2]); try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true); WatchCheck.write(to: dir)
case "ritm":
    // cât costă un cadru de telefon pe procesor, în luptă plină: ritm [zone]
    for z in args.count > 2 ? args[2].split(separator: ",").map(String.init) : ["galerii", "forja", "inima"] { for q in [Quality.high, .ultra, .swift] {
        let (s, c) = Demo.scene("lupta", zone: z); c.quality = q; var b = Bot(seed: 3), sim: [Double] = [], up: [Double] = [], fr: [Double] = [], most = 0, fx = 0
        for _ in 0..<600 {
            let t0 = Date(); s.step(1.0 / 120, b.input(s, 1.0 / 120)); let ev = s.drainEvents(); let t1 = Date(); c.consume(ev, s); c.update(1.0 / 120, s); let t2 = Date(); let f = c.frame(s, aspect: 2.17); let t3 = Date()
            sim.append(t1.timeIntervalSince(t0) * 1000); up.append(t2.timeIntervalSince(t1) * 1000); fr.append(t3.timeIntervalSince(t2) * 1000); most = max(most, f.instanceCount); fx = max(fx, f.blended.count + f.additive.count)
        }
        func m(_ a: [Double]) -> String { let s = a.sorted(); return String(format: "%.2f/%.2f", s[s.count / 2], s[s.count * 99 / 100]) }
        print(z, q.name, q.maxScale, "logica", m(sim), "actualizare", m(up), "compunere", m(fr), "ms (mijloc/99%),", most, "obiecte", fx, "vârfuri de efecte")
    } }
case "masoara":
    // cât costă imaginile ceasului și cum arată: masoara <folder> <zone>
    func time<T>(_ n: String, _ f: () -> T) -> T { let t = Date(), r = f(); print(n, Int(Date().timeIntervalSince(t) * 1000), "ms"); return r }
    let dir = URL(fileURLWithPath: args[2]), z = args.count > 3 ? args[3] : "galerii"
    _ = time("date") { GameData.shared }; _ = time("modele") { ModelLibrary.shared }; _ = time("texturi") { Sprites.hero(.starter, dir: 0, pose: .idle(0)) }
    time("iconițe") { for k in ["sabie", "stanga", "dreapta"] { _ = Icons.symbol(k, size: 96) } }; time("rame") { UIArt.Frame.allCases.forEach { _ = UIArt.frame($0) } }
    let s = GameSim(mode: .arena, mission: MissionConfig(zone: z, difficulty: "scanteie", threat: 1, seed: 0), loadout: BotRun.gear(power: 4), tuning: .watch())
    let st = time("scena") { Stage.bake(s) }; print(st.info.width, st.info.height, st.info.pieces.count, "bucăți", st.cutouts.height)
    try! st.color.png().write(to: dir.appendingPathComponent("s-\(z).png")); try! st.relief.png().write(to: dir.appendingPathComponent("r-\(z).png")); try! st.cutouts.png().write(to: dir.appendingPathComponent("c-\(z).png"))
    if args.count > 4 {
        let h1 = time("erou 1x") { Sheet.hero(BotRun.gear(power: 4)) }, h2 = time("erou 2x") { Sheet.hero(BotRun.gear(power: 4), supersample: 2) }, e = time("dușman 2x") { Sheet.enemy("muced") }
        for (n, h) in [("h1", h1), ("h2", h2), ("e", e)] { print(n, h.info.sizes); for (k, p) in h.pages.enumerated() { try! p.png().write(to: dir.appendingPathComponent("\(n)-\(k).png")) } }
    }
case "models":
    // planșă cu personajele: models <fișier> [eroi|inamici|bosi|arme|obiecte]
    let S = 240, what = args.count > 3 ? args[3] : "eroi", list = Icons.gallery(what)
    var cells: [Bitmap] = Array(repeating: Bitmap(S, S), count: list.count); let lock = NSLock()
    DispatchQueue.concurrentPerform(iterations: list.count) { k in let b = Icons.sheet(list[k].0, phase: list[k].1, size: S); lock.lock(); cells[k] = b; lock.unlock() }
    let cols = min(6, list.count), rowsN = (cells.count + cols - 1) / cols
    var o = Bitmap(cols * S, rowsN * S)
    for i in stride(from: 0, to: o.data.count, by: 4) { o.data[i] = 62; o.data[i + 1] = 58; o.data[i + 2] = 70; o.data[i + 3] = 255 }
    for (i, b) in cells.enumerated() { for y in 0..<S { for x in 0..<S { let s = (y * S + x) * 4, t = ((i / cols * S + y) * o.width + i % cols * S + x) * 4, a = Int(b.data[s + 3]); for c in 0..<3 { o.data[t + c] = UInt8((Int(b.data[s + c]) * a + Int(o.data[t + c]) * (255 - a)) / 255) } } } }
    try! o.png().write(to: URL(fileURLWithPath: args[2]))
case "vitrina":
    // scenele din spatele meniurilor
    let (s, c) = Demo.scene("tabara"), d = GameData.shared; var l = s.loadout; l.melee.rarity = .unic
    for (n, k, i) in [("erou", Showcase.Kind.hero, nil), ("fierar", .smith, Item(id: "x", def: "ciocan", rarity: .unic, power: 7)), ("negustor", .merchant, Item(id: "x", def: "placi", rarity: .rar, power: 7)), ("arc", .merchant, Item(id: "x", def: "arbaleta", rarity: .rar, power: 7))] as [(String, Showcase.Kind, Item?)] {
        c.showcase = Showcase(kind: k, loadout: l, item: i); if k != .hero { c.showcase!.zoom = 0.85 }; if n == "fierar" { c.startForging() }
        for _ in 0..<(n == "fierar" ? 50 : 90) { c.updateShowcase(1.0 / 60) }
        _ = d; let f = c.frame(s, aspect: 874.0 / 402); try! SoftwareRenderer.render(f, chunks: c.chunks, width: 874, height: 402).png().write(to: URL(fileURLWithPath: args[2] + "/v-" + n + ".png"))
    }
case "harta": try! DepthMap.image(Int(args[3])!, Int(args[4])!).png().write(to: URL(fileURLWithPath: args[2]))
case "ui":
    // piesele interfeței, ca fișiere separate, plus așezarea butoanelor (pentru previzualizare)
    let dir = URL(fileURLWithPath: args[2]); try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    var jobs: [(String, () -> Bitmap)] = UIArt.Frame.allCases.map { f in ("f-\(f.rawValue)-\(UIArt.cap(f))", { UIArt.frame(f) }) }
    for a in UIArt.Accent.allCases { jobs.append(("fill-\(a.rawValue)", { UIArt.fill(a.rgb) })); for s in UIArt.DiscState.allCases { for r in [44, 30, 26] { jobs.append(("d-\(a.rawValue)-\(s.rawValue)-\(r)", { UIArt.disc(radius: r, a, s) })) }; jobs.append(("d-\(a.rawValue)-\(s.rawValue)-24", { UIArt.disc(radius: 24, a, s, facets: 8) })) } }
    jobs += [("stick", { UIArt.stickBase() }), ("aim", { UIArt.stickAim() }), ("thumb", { UIArt.stickThumb() }), ("divider", { UIArt.divider() })]
    for s in Icons.symbolIDs { jobs.append(("s-" + s, { Icons.symbol(s) })) }
    for i in GameData.shared.items { jobs.append(("i-" + i.id, { Icons.item(i) })) }
    for r in GameData.shared.relics { jobs.append(("r-" + r.id, { Icons.relic(r.id) })) }
    for r in GameData.shared.runes { jobs.append(("u-" + r.id, { Icons.rune(r.id) })) }
    jobs.append(("r-potiune", { Icons.relic("potiune") }))
    for b in GameData.shared.bosses { jobs.append(("p-" + b.id, { Icons.portrait(b.id) })) }
    DispatchQueue.concurrentPerform(iterations: jobs.count) { k in try! jobs[k].1().png().write(to: dir.appendingPathComponent(jobs[k].0 + ".png")) }
    print(HUDLayout.buttons(width: Double(args[3])!, height: Double(args[4])!, right: Double(args[5])!, bottom: Double(args[6])!).map { "\($0.key) \($0.x) \($0.y) \($0.r)" }.joined(separator: "\n"))
case "icons":
    // planșă cu toate iconițele, pentru verificare vizuală
    let S = 96, d = GameData.shared
    var cells: [Bitmap] = d.items.map { Icons.item($0, size: S) } + d.relics.map { Icons.relic($0.id, size: S) } + d.bosses.map { Icons.boss($0.id, size: S) }
    cells += d.runes.map { let r = Icons.rune($0.id); var o = Bitmap(S, S); for y in 0..<68 { for x in 0..<68 { for c in 0..<4 { o.data[((y + 14) * S + x + 14) * 4 + c] = r.data[((y / 2) * 34 + x / 2) * 4 + c] } } }; return o }
    cells.append(Icons.hero(.starter, size: S))
    let cols = 12, rowsN = (cells.count + cols - 1) / cols
    var o = Bitmap(cols * S, rowsN * S)
    for i in stride(from: 0, to: o.data.count, by: 4) { o.data[i] = 38; o.data[i + 1] = 30; o.data[i + 2] = 48; o.data[i + 3] = 255 }
    for (i, b) in cells.enumerated() { for y in 0..<S { for x in 0..<S { let s = (y * S + x) * 4, t = ((i / cols * S + y) * o.width + i % cols * S + x) * 4, a = Int(b.data[s + 3]); for c in 0..<3 { o.data[t + c] = UInt8((Int(b.data[s + c]) * a + Int(o.data[t + c]) * (255 - a)) / 255) } } } }
    try! o.png().write(to: URL(fileURLWithPath: args.count > 2 ? args[2] : "icons.png"))
default: print("Comenzi: balance [n], stuck [n] [abilitate]")
}
