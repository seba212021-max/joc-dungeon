import Foundation
import QuartzCore
import VatraCore

/// Proba automată din CI: aplicația reală se joacă singură, cu ecranele, salvarea și sunetul ei. Pornește doar cu `-auto <nume>`;
/// ce se întâmplă ajunge în `proba.txt`, lângă folderul salvării, de unde îl citește `scripts/ci-play.sh`.
@MainActor final class AutoPlay {
    /// De câte ori mai repede decât un om curge lupta.
    static let speed = 10
    /// Cât stă doar pentru legătură, desenează rar, ca simulatorul să lase loc ceasului.
    private(set) var quiet = false
    private unowned let game: Game
    private var bot = Bot(seed: 11, skill: 0.85), frames = 0, since = CACurrentMediaTime(), slowest = 0.0, lastFrame = 0.0
    private static let file = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("proba.txt")

    init(_ g: Game) { game = g }
    static func start(_ name: String, _ g: Game) -> AutoPlay? {
        guard ["joc", "tur", "verifica", "legatura", "renaste"].contains(name) else { return nil }
        try? Data().write(to: file)
        let a = AutoPlay(g)
        Task { @MainActor in
            await a.wait(1); a.state("pornire")
            switch name { case "joc": await a.firstHour(); case "tur": await a.tour(); case "legatura": if g.save.level < 30 { await a.advanced() }; await a.stay(3600); case "renaste": await a.rebornApart(); await a.stay(3600); default: break }
            a.state("stare"); a.log("GATA \(name)")
        }
        return a
    }

    // MARK: Jurnal
    func log(_ t: String) {
        NSLog("VATRA proba: %@", t)
        guard let h = try? FileHandle(forWritingTo: Self.file) else { return }
        h.seekToEndOfFile(); h.write(Data((t + "\n").utf8)); try? h.close()
    }
    /// O linie cu tot ce contează din progres; ceasul scrie una la fel, ca să poată fi comparate.
    func state(_ n: String) { log("\(n): " + game.save.digest) }
    private func fail(_ t: String) { log("EROARE \(t)") }
    private static func memory() -> Int {
        var i = task_vm_info_data_t(), n = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let r = withUnsafeMutablePointer(to: &i) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &n) } }
        return r == KERN_SUCCESS ? Int(i.phys_footprint / 1_048_576) : 0
    }
    func frame() {
        let t = CACurrentMediaTime(); if lastFrame > 0 { slowest = max(slowest, t - lastFrame) }
        lastFrame = t; frames += 1
    }
    private func measure() -> String {
        let t = CACurrentMediaTime(), s = String(format: "%.0f cadre/s, cel mai lung cadru %.0f ms, memorie %d MB", Double(frames) / max(0.1, t - since), slowest * 1000, Self.memory())
        frames = 0; since = t; slowest = 0; return s
    }

    // MARK: Pași
    func input(_ s: GameSim, _ dt: Double) -> Input { bot.input(s, dt) }
    private func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }
    private func until(_ limit: Double, _ f: () -> Bool) async -> Bool {
        let t = CACurrentMediaTime()
        while CACurrentMediaTime() - t < limit { if f() { return true }; await wait(0.1) }
        return f()
    }
    private func camp() async {
        game.enterCamp()
        if await until(60, { self.game.screen == .playing && self.game.sim.mode == .camp }) == false { fail("tabăra nu s-a deschis") }
        await wait(0.6)
    }
    /// Fiecare meniu stă deschis destul cât să se deseneze, apoi se închide.
    private func panels() async {
        for p in [Game.Panel.inventory, .smith, .merchant, .map, .settings, .codex, .tree, .rebirth, .pause] { game.panel = p; await wait(0.9); game.panel = nil; await wait(0.15) }
        log("meniuri: \(measure())")
    }
    /// Ce face un jucător între misiuni, cu aceleași funcții pe care le apasă butoanele.
    private func manage() { var c = Career(seed: UInt64(game.save.revision) + 3); c.save = game.save; c.manage(); game.edit { $0 = c.save } }

    @discardableResult private func mission(_ m: MissionConfig, floors: Int = 0) async -> Bool {
        let name = "\(m.kind.rawValue) \(m.zone) \(m.difficulty) \(m.threat)", t = CACurrentMediaTime()
        _ = measure(); bot = Bot(seed: m.seed, skill: 0.85); game.startMission(m)
        guard await until(90, { self.game.screen == .playing && self.game.sim.mode == .mission }) else { fail("\(name): misiunea nu a pornit"); return false }
        // pauză și inventar în mijlocul luptei
        await wait(2); game.panel = .pause; await wait(0.6); game.panel = .inventory; await wait(0.6); game.close(); await wait(0.2); game.close()
        let ended = await until(400) {
            if self.game.panel != nil { self.game.panel = nil }
            return self.game.screen == .result || (floors > 0 && self.game.screen == .playing && self.game.sim.mission.floor > floors)
        }
        if !ended { fail("\(name): neterminată după 400 s, \(Int(game.sim.time)) s de joc, dușmani \(game.sim.enemies.filter(\.alive).count), erou \(game.sim.hero.pos)") }
        if game.screen != .result { game.abandon(); _ = await until(10) { self.game.screen == .result } }
        let r = game.result, won = r?.victory == true || (floors > 0 && (r?.floor ?? 0) >= floors)
        await wait(1.5) // prada se așază pe masă
        log("misiune \(name): \(won ? "reușită" : "pierdută"), \(Int(r?.time ?? 0)) s de joc în \(Int(CACurrentMediaTime() - t)) s, \(measure())")
        return won
    }

    /// Prima oră a unui jucător nou: tutorial, tabără, meniuri și primele zone.
    private func firstHour() async {
        if game.save.tutorialDone { fail("salvarea nouă are deja tutorialul terminat") }
        game.play()
        if await until(240, { self.game.screen == .result }) { log("tutorial: terminat în \(Int(game.sim.time)) s de joc") } else { fail("tutorialul nu s-a terminat, pas \(game.sim.tutorial)") }
        await wait(1); await camp(); await panels()
        for z in GameData.shared.zones.prefix(3).map(\.id) {
            var won = false
            for k in 0..<4 where !won { manage(); won = await mission(MissionConfig(zone: z, difficulty: "scanteie", threat: 1, seed: UInt64(40 + k))); await camp() }
            if !won { fail("\(z) nu a fost terminată din patru încercări") }
        }
        manage(); await panels(); await wait(6); state("după prima oră")
    }
    private func advanced() async {
        var s = DemoSave.make("renastere"); let g = BotRun.gear(power: 30)
        for i in [g.melee, g.ranged, g.armor] { s.apply(Reward.item(i)); s.equip(i.id) }
        s.saveID = game.save.saveID; s.revision = game.save.revision
        game.edit { $0 = s }; await camp(); state("salvare avansată")
    }
    /// Un jucător avansat: toate zonele, toate tipurile de misiuni, Adâncul, renașterea și întoarcerea la copie.
    private func tour() async {
        await advanced(); let d = GameData.shared
        var lost = 0
        for (k, z) in d.zones.enumerated() { if await !mission(MissionConfig(zone: z.id, difficulty: k % 2 == 0 ? "scanteie" : "flacara", threat: 2, seed: UInt64(70 + k), rebirth: 2)) { lost += 1 }; if k % 3 == 2 { await camp() } }
        for (k, x) in [MissionKind.supravietuire, .escorta, .vanatoare, .labirint, .bosi].enumerated() { if await !mission(MissionConfig(zone: d.zones[k * 2].id, difficulty: "scanteie", threat: 2, seed: UInt64(90 + k), rebirth: 2, kind: x, risks: Array(d.risks.prefix(2).map(\.id)))) { lost += 1 } }
        if await !mission(MissionConfig.depth(1, seed: 5, rebirth: 2), floors: 11) { lost += 1 }
        if lost > 4 { fail("\(lost) misiuni pierdute cu un erou puternic") }
        await camp(); await panels()
        let before = game.save
        await reborn()
        await panels(); game.restoreSnapshot(); await wait(3)
        if game.save.level != before.level || game.save.coins != before.coins || game.save.rebirths != before.rebirths { fail("întoarcerea la copie nu a adus totul înapoi") }
        await wait(6)
    }
    private func reborn() async {
        let s = game.save, keep = Array(s.choices.sorted { $0.power > $1.power }.prefix(GameData.shared.rebirth.keep).map(\.id))
        if !game.rebirth(keep: keep) { fail("renașterea nu a mers") }
        _ = await until(60) { self.game.screen == .playing && self.game.sim.mode == .camp }; await wait(5)
        if game.save.rebirths != s.rebirths + 1 || game.save.level != 1 || !keep.allSatisfy({ game.save.item($0) != nil }) || game.save.relics != s.relics { fail("renașterea nu a păstrat ce trebuia") }
        state("după renaștere")
    }
    /// Ceasul joacă departe de telefon, iar telefonul renaște înainte să afle.
    private func rebornApart() async {
        await camp(); quiet = true
        if await !until(900, { self.game.link.missed > 0 }) { fail("ceasul nu a trimis nimic") }
        await wait(20); log("evenimente ratate de telefon înainte de renaștere: \(game.link.missed)")
        await reborn(); game.link.deaf = false; game.link.pushCurrent()
    }
    /// Stă în tabără și notează ce vine de la ceas.
    private func stay(_ limit: Double) async {
        if game.screen != .playing { await camp() }
        var last = "", link = ""; quiet = true
        _ = await until(limit) { let d = self.game.save.digest; if d != last { last = d; self.log("legătură: \(d)") }; let l = self.game.link.status; if l != link { link = l; self.log("sesiune: \(l)") }; return false }
    }
}
