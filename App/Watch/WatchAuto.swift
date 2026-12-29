import Foundation
import VatraCore

/// Proba automată din CI pentru ceas: arene jucate singure și legătura cu telefonul. Pornește doar cu `-auto <nume>` și scrie în `proba.txt`.
@MainActor final class WatchAuto {
    private unowned let game: WatchGame
    private var bot = ThumbBot(seed: 3, skill: 0.85)
    private static let file = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("proba.txt")
    init(_ g: WatchGame) { game = g }
    static func start(_ name: String, _ g: WatchGame) -> WatchAuto? {
        guard ["tur", "legatura", "offline"].contains(name) else { return nil }
        try? Data().write(to: file)
        let a = WatchAuto(g); g.driver = { [weak a] s, dt in MainActor.assumeIsolated { a?.bot.input(s, dt) ?? Input() } }
        Task { @MainActor in
            await a.wait(2); a.state("pornire")
            if name != "tur" { Task { @MainActor in var last = ""; while true { let l = g.link.status; if l != last { last = l; a.log("sesiune: \(l)") }; await a.wait(3) } } }
            switch name { case "tur": await a.tour(); case "legatura": await a.linked(); default: await a.offline() }
            a.state("stare"); a.log("GATA \(name)")
            if name != "tur" { var last = g.view.digest; while true { let d = g.view.digest; if d != last { last = d; a.state("legătură") }; await a.wait(1) } }
        }
        return a
    }
    private func log(_ t: String) {
        NSLog("VATRA proba: %@", t)
        guard let h = try? FileHandle(forWritingTo: Self.file) else { return }
        h.seekToEndOfFile(); h.write(Data((t + "\n").utf8)); try? h.close()
    }
    private func state(_ n: String) { log("\(n): " + game.view.digest) }
    private func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }
    private func until(_ limit: Double, _ f: () -> Bool) async -> Bool {
        let t = Date(); while Date().timeIntervalSince(t) < limit { if f() { return true }; await wait(0.2) }; return f()
    }
    @discardableResult private func arena(floors: Int = 0) async -> Bool {
        let t = Date(), name = "\(game.mode.name) \(game.zone) \(game.difficulty) \(game.threat)"; if game.outing != nil { game.forget() }; game.startArena()
        guard await until(120, { self.game.screen == .arena }) else { log("EROARE arena \(name) nu a pornit"); return false }
        let ended = await until(300) { if self.game.screen == .doors { self.game.choose(Int.random(in: 0...1)) }; return self.game.screen == .result || (floors > 0 && (self.game.scene?.sim.mission.floor ?? 0) > floors) }
        if !ended { log("EROARE arena \(name) neterminată, val \(game.scene?.sim.wave ?? 0)") }
        if game.screen != .result { game.abandon(); _ = await until(10) { self.game.screen == .result } }
        await wait(1); let r = game.result
        log("arena \(name): \(r?.won == true ? "reușită" : "pierdută"), \(Int(r?.time ?? 0)) s de joc în \(Int(Date().timeIntervalSince(t))) s, de trimis \(game.unsent)")
        game.screen = .menu; await wait(0.5); return r?.won == true
    }
    /// Toate zonele de pe ceas, câteva etaje din Adânc, echipare și cufăr.
    private func tour() async {
        await lessons(); log("margini \(game.insets)")
        game.useForTest(DemoSave.make("renastere")); state("salvare avansată"); var lost = 0
        for z in game.openZones { game.zone = z; game.chosen = "scanteie"; game.threat = 1; if await !arena() { lost += 1 } }
        for (m, z) in [(WatchMode.expeditie, "cisterne"), (.duel, "galerii"), (.zi, "galerii"), (.adanc, "galerii")] { game.zone = z; game.mode = m; if await !arena(floors: 6) { lost += 1 } }
        await comeback(); game.mode = .arena
        if lost > 6 { log("EROARE \(lost) arene pierdute") }
        shop(); state("după arene")
    }
    /// Aplicația închisă în mijlocul expediției: la redeschidere ieșirea e acolo, cu aceeași cameră și aceeași viață.
    private func comeback() async {
        game.mode = .expeditie; game.startArena(); _ = await until(60) { self.game.screen == .arena && (self.game.scene?.sim.time ?? 0) > 6 }
        game.sleep(); let a = game.outing, hp = game.scene.map { $0.sim.hero.hp / $0.sim.stats.maxHP } ?? 0
        let b = UserDefaults.standard.data(forKey: "iesire").flatMap { try? JSONDecoder().decode(Outing.self, from: $0) }
        if a == nil || a != b || abs((a?.health ?? 0) - max(0.05, hp)) > 0.02 { log("EROARE ieșirea nu s-a păstrat") } else { log("ieșire păstrată: camera \(a!.room + 1), viața \(Int(a!.health * 100))%") }
        game.wake(); game.pause(); game.abandon(); _ = await until(10) { self.game.screen == .result }; game.screen = .menu
    }
    /// Tutorialul: întrerupt la mijloc, reluat de la aceeași lecție, dus până la capăt; apoi sărit.
    private func lessons() async {
        let before = game.view.digest; game.startLesson()
        guard await until(120, { self.game.screen == .arena }) else { log("EROARE tutorialul nu a pornit"); return }
        if await !until(120, { self.game.coach.step == .roll }) { log("EROARE tutorialul s-a oprit la \(game.coach.step)") }
        game.startLesson(game.coach.step); if await until(120, { self.game.scene?.sim.lesson?.step == .roll }) { log("tutorial reluat de la lecția 3") } else { log("EROARE tutorialul nu a reluat lecția 3") }
        if await until(200, { self.game.coach.learned && self.game.screen == .menu }) { log("tutorial terminat") } else { log("EROARE tutorial neterminat: \(game.coach.step)") }
        game.startLesson(); _ = await until(60) { self.game.screen == .arena }; game.pause(); game.abandon()
        if game.screen != .menu || game.view.digest != before { log("EROARE după sărirea tutorialului progresul s-a schimbat") }
    }
    private func shop() {
        let c = game.view.coins, n = game.view.inventory.count
        if c >= game.chestPrice { game.buyChest(); if game.view.inventory.count != n + 1 || game.view.coins != c - game.chestPrice { log("EROARE cufărul nu a ajuns în inventar") } }
        if let i = game.view.inventory.last { game.equip(i); if !game.view.isEquipped(i) { log("EROARE obiectul nu s-a echipat") } }
        let b = game.view.better; game.equip(b); if !game.view.better.isEmpty { log("EROARE nu poartă ce e mai bun") }
        let i = game.view.loadout.armor; if game.view.canUpgrade(i) { game.upgrade(i); if game.view.item(i.id)?.power != i.power + 1 { log("EROARE întărirea nu s-a făcut") } }
        if let id = game.view.relics.sorted().last { game.setRelic(id, slot: 2); if game.view.relicSlots[2] != id { log("EROARE relicva nu s-a pus") } }
    }
    private func linked() async {
        if await !until(300, { self.game.fromPhone }) { log("EROARE progresul nu a venit de la telefon"); return }
        state("primit de la telefon"); await arena(); shop()
        if await until(180, { self.game.unsent == 0 }) { log("telefonul a confirmat tot") } else { log("EROARE au rămas netrimise \(game.unsent)") }
    }
    /// Telefonul e departe: ce se câștigă rămâne pe ceas și pleacă la întoarcerea lui.
    private func offline() async {
        await arena(); log("netrimise cu telefonul departe: \(game.unsent)"); if game.unsent == 0 { log("EROARE nu mai așteaptă nimic") }
        if await until(900, { self.game.unsent == 0 }) { log("telefonul a confirmat tot"); await wait(4) } else { log("EROARE au rămas netrimise \(game.unsent)") }
    }
}
