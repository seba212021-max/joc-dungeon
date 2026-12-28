import SwiftUI
import WatchKit
import VatraAudio
import VatraCore
import VatraVoxel

struct ArenaHUD: Equatable { var hp = 1.0, shield = false, wave = 0, waves = 5, action = 0, ready = true, cooldown = 0.0, essence = 0.0, message: String? }
struct ArenaResult { var won: Bool, xp: Int, coins: Int, items: [Item], relics: [String], kills: Int, time: Double, left = false, floor = 0, record = false }

/// Starea aplicației de ceas: progresul văzut de jucător, arena curentă, sincronizarea.
@MainActor final class WatchGame: ObservableObject {
    enum Screen { case menu, loading, arena, result }
    @Published var screen = Screen.menu
    @Published private(set) var view: SaveGame
    @Published private(set) var unsent = 0
    @Published var hud = ArenaHUD()
    @Published private(set) var result: ArenaResult?
    @Published var zone: String { didSet { UserDefaults.standard.set(zone, forKey: "zona") } }
    @Published var chosen: String { didSet { UserDefaults.standard.set(chosen, forKey: "dificultate") } }
    @Published var threat = 1
    @Published var leaving = false { didSet { settle() } }
    var dimmed = false { didSet { settle() } }
    private func settle() { scene?.asleep = leaving || dimmed || !awake }
    private var awake = true
    @Published var sound: Bool { didSet { UserDefaults.standard.set(sound, forKey: "sunet"); applySound() } }
    /// Poziția coroanei; acțiunea aleasă e restul împărțirii la numărul de acțiuni.
    @Published var crown = 0.0 { didSet { let a = actionIndex; if a != hud.action { hud.action = a } } }

    private(set) var scene: ArenaScene?
    let link = WatchLink()
    private var state: WatchState, player: SoundPlayer?, xp = 0, coins = 0, bankT = 0.0, loadToken = 0, safe = 0, resent = Date.distantPast
    private let store: SaveStore, disk = DispatchQueue(label: "vatra.ceas.salvare", qos: .utility)
    let demo: String?
    private(set) var auto: WatchAuto?

    init() {
        let a = ProcessInfo.processInfo.arguments
        demo = a.firstIndex(of: "-demo").flatMap { $0 + 1 < a.count ? a[$0 + 1] : nil }
        store = SaveStore(directory: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent(demo == nil ? "Vatra" : "VatraDemo"), name: "ceas")
        var s = demo == nil ? (try? store.readPayload()).flatMap { WatchState.decode($0) } ?? WatchState() : WatchState(device: "demo")
        if demo != nil { s.base = DemoSave.make() }
        state = s; view = s.view; unsent = s.pending.count; safe = s.nextSeq - 1
        zone = UserDefaults.standard.string(forKey: "zona") ?? "galerii"
        chosen = UserDefaults.standard.string(forKey: "dificultate") ?? ""
        sound = UserDefaults.standard.object(forKey: "sunet") as? Bool ?? true
        if !openZones.contains(zone) { zone = openZones.last ?? "galerii" }
        deep = UserDefaults.standard.bool(forKey: "adanc") && view.isUnlocked(.adancul)
        threat = bestThreat
        link.pending = { [weak self] in guard let self else { return [] }; return self.state.pending.filter { $0.seq <= self.safe } } // doar ce e sigur pe disc
        link.onSave = { [weak self] in self?.receive($0) }
        if let demo { startDemo(demo) } else { persist(); link.activate(); applySound() }
        if demo == nil, let k = a.firstIndex(of: "-auto"), k + 1 < a.count { auto = WatchAuto.start(a[k + 1], self) } // probele din CI
    }
    /// Pentru probe: a venit deja progresul de la telefon? Și un progres avansat pus direct.
    var fromPhone: Bool { state.base.revision > 0 }
    func useForTest(_ s: SaveGame) { state.base = s; changed() }

    // MARK: Progres
    /// Evenimentele pleacă spre telefon abia după ce sunt sigure pe disc: un număr de ordine nu se refolosește niciodată.
    private func persist(_ then: (@MainActor @Sendable () -> Void)? = nil) {
        guard demo == nil else { return }
        let s = state, st = store
        disk.async { do { try st.write(s); DispatchQueue.main.async { MainActor.assumeIsolated { self.safe = max(self.safe, s.nextSeq - 1); then?() } } } catch { NSLog("VATRA salvare ceas: %@", "\(error)"); DispatchQueue.main.asyncAfter(deadline: .now() + 5) { MainActor.assumeIsolated { self.persist(then) } } } }
    }
    private func changed() { view = state.view; unsent = state.pending.count }
    private func record(_ a: [SyncAction]) {
        guard demo == nil, !a.isEmpty else { return }
        let e = a.map { state.record($0) }
        let l = link; persist { l.queue(e) }; changed()
    }
    private func receive(_ s: SaveGame) {
        guard state.receive(s) else { return }
        let l = link; persist { l.mirror() }; changed()
        if !openZones.contains(zone) { zone = openZones.last ?? "galerii" }
        if screen == .menu { threat = min(threat, 6) }
        // cel mult o retrimitere la 10 secunde, ca un eveniment neconfirmat să nu țină legătura ocupată
        if !state.pending.isEmpty, Date().timeIntervalSince(resent) > 10 { resent = Date(); link.resend() }
    }
    func equip(_ i: Item) { record([.equip(itemID: i.id, at: view.equipTime(i.definition().slot))]); play(.click) }
    var chestPrice: Int { GameData.shared.watch.chestPrice }
    @Published private(set) var lastChest: Item?
    func buyChest() {
        guard view.coins >= chestPrice else { play(.failure); return }
        let i = SaveGame.arenaChest(power: view.shopPower, seed: UInt64.random(in: 1 ... .max))
        record([.purchase(cost: chestPrice, item: i)]); lastChest = i
        play(.success); player?.play(i.rarity >= .unic ? .itemUnique : .itemRare)
    }

    // MARK: Arena
    var openZones: [String] { (GameData.shared.zones + GameData.shared.hiddenZones).map(\.id).filter { view.isUnlocked(zone: $0, difficulty: "scanteie") } }
    /// Dificultatea aleasă, dacă e deblocată în zona curentă; altfel cea mai grea deblocată.
    var openDifficulties: [String] { GameData.shared.difficulties.map(\.id).filter { view.isUnlocked(zone: zone, difficulty: $0) } }
    var difficulty: String { openDifficulties.contains(chosen) ? chosen : openDifficulties.last ?? "scanteie" }
    func nextDifficulty() { let o = openDifficulties; guard !o.isEmpty else { return }; chosen = o[((o.firstIndex(of: difficulty) ?? 0) + 1) % o.count]; threat = bestThreat; play(.click) }
    /// Adâncul: etaje la rând, de la cel mai adânc loc de pornire potrivit puterii.
    @Published var deep = false { didSet { UserDefaults.standard.set(deep, forKey: "adanc") } }
    var deepOpen: Bool { view.isUnlocked(.adancul) }
    var startFloor: Int { view.depthStarts.last { MissionConfig.depth($0, seed: 1).power() <= view.loadout.power + 1 } ?? 1 }
    func nextMode() { deep = deepOpen && !deep; play(.click) }
    private func mission(_ t: Int, seed: UInt64 = 1) -> MissionConfig { deep && deepOpen ? MissionConfig.depth(startFloor, seed: seed, rebirth: view.rebirths) : MissionConfig(zone: zone, difficulty: difficulty, threat: t, seed: seed, rebirth: view.rebirths) }
    var bestThreat: Int { (1...6).last { MissionConfig(zone: zone, difficulty: difficulty, threat: $0, seed: 1).power() <= view.loadout.power + 1 } ?? 1 }
    func nextZone(_ d: Int = 1) { let o = openZones; zone = o[((o.firstIndex(of: zone) ?? 0) + d + o.count) % o.count]; threat = bestThreat; play(.click) }

    /// Acțiunile coroanei: rostogolire plus relicvele echipate.
    var actions: [Int?] { [nil] + (scene?.sim.loadout.relics ?? view.loadout.relics).enumerated().compactMap { $1 == nil ? nil : $0 } }
    var actionIndex: Int { let n = actions.count; return ((Int(crown.rounded()) % n) + n) % n }
    var actionIcon: UIImage {
        if let k = actions[min(actionIndex, actions.count - 1)], let id = scene?.sim.loadout.relics[k] { return IconCache.relic(id) }
        return IconCache.symbol("rostogol")
    }

    func startArena() {
        cleared = 0; best = false; xp = 0; coins = 0; bankT = 0
        enter(mission(threat, seed: UInt64.random(in: 1 ... .max)), nil)
    }
    private var cleared = 0, best = false, descending = false
    @Published private(set) var loadingText = "Se aprinde arena"
    /// Pregătește arena; `last` = etajul de deasupra, de unde eroul coboară cu viața pe care o are.
    private func enter(_ m: MissionConfig, _ last: GameSim?) {
        loadToken += 1; let token = loadToken
        let l = view.loadout, owned = Set(view.relics), combos = view.combos, secrets = view.secrets
        loadingText = m.kind == .adancul ? "Etajul \(m.floor)" : "Se aprinde arena"
        screen = .loading; result = nil; leaving = false; crown = 0
        Task.detached(priority: .userInitiated) {
            let art = ArenaArt(m, l)
            await MainActor.run {
                guard token == self.loadToken else { return }
                let s = last?.descend() ?? GameSim(mode: .arena, mission: m, loadout: l, tuning: .watch()); s.ownedRelics = owned; s.knownCombos = combos; s.knownSecrets = secrets
                let sc = ArenaScene(sim: s, art: art); sc.game = self
                if let a = self.auto { sc.driver = { [weak a] s, dt in MainActor.assumeIsolated { a?.input(s, dt) ?? Input() } } }
                self.scene = sc; self.hud = ArenaHUD(waves: m.kind == .adancul ? (m.isBossFloor ? 1 : 2) : GameData.shared.watch.waves.count)
                if m.kind == .adancul { self.say(m.isBossFloor ? "Boss" : "Etajul \(m.floor)") }
                self.screen = .arena; self.play(.start)
            }
        }
    }
    private func say(_ m: String) { hud.message = m; let t = loadToken; DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { if t == self.loadToken { self.hud.message = nil } } }
    /// Apelată de scenă după fiecare pas.
    func after(_ s: GameSim, _ events: [SimEvent], _ dt: Double) {
        player?.play(events, hero: s.hero.pos)
        for e in events {
            switch e {
            case .warn: play(.directionUp)       // înainte de lovitură
            case .heroHit: play(.click)
            case .heroDied: play(.failure)
            case .missionComplete: play(.success)
            case .wave(let n): if !(s.mission.kind == .adancul && n == 1) { say("Valul \(n)") }
            case .secret(let id, _): hud.message = GameData.shared.item(id).map { "Secret: \($0.name)" }; play(.success); let t = loadToken; DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) { if t == self.loadToken { self.hud.message = nil } }
            case .combo(let id, _): hud.message = GameData.shared.combos.first { $0.id == id }?.name; play(.success); let t = loadToken; DispatchQueue.main.asyncAfter(deadline: .now() + 2) { if t == self.loadToken { self.hud.message = nil } }
            default: break
            }
        }
        var now: [SyncAction] = []
        for r in s.drainRewards() {
            switch r { case .xp(let v): xp += v; case .coins(let v): coins += v; default: now.append(.reward(r)); if case .relic(let id) = r { s.ownedRelics.insert(id) } }
        }
        bankT += dt
        if !now.isEmpty || bankT > 15 || s.outcome != .running { now += bank() }
        record(now)
        if s.outcome != .running { finish(s) }
    }
    /// XP-ul și monedele se strâng, ca să nu trimitem un eveniment pentru fiecare dușman.
    private func bank() -> [SyncAction] {
        var a: [SyncAction] = []
        if xp > 0 { a.append(.reward(.xp(xp))) }; if coins > 0 { a.append(.reward(.coins(coins))) }
        xp = 0; coins = 0; bankT = 0
        return a
    }
    private func finish(_ s: GameSim) {
        let left = s.outcome == .defeat && s.hero.alive
        guard screen == .arena, result == nil else { return } // scena mai desenează câteva cadre după final
        if s.mission.kind == .adancul, s.outcome == .victory, !descending {
            // etaj terminat: recordul se trimite pe loc, apoi scena următoare
            descending = true; let n = s.mission.floor; cleared = n; best = best || n > view.depthRecord; record([.depth(n)]); play(.directionDown)
            let t = loadToken
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.descending = false; guard t == self.loadToken, self.screen == .arena else { return }; self.scene?.isPaused = true; self.scene = nil; self.enter(MissionConfig.depth(n + 1, seed: s.mission.seed, rebirth: s.mission.rebirth), s) }
            return
        }
        guard !descending else { return }
        let won = s.outcome == .victory || cleared > 0, e = s.earned
        record([.arena(won: won, kills: s.kills)])
        result = ArenaResult(won: won, xp: e.xp, coins: e.coins, items: e.items, relics: e.relics, kills: s.kills, time: s.earlier + s.time, left: left, floor: s.mission.floor, record: best)
        DispatchQueue.main.asyncAfter(deadline: .now() + (won ? 0.2 : 0.9)) { guard self.screen == .arena else { return }; self.scene?.isPaused = true; self.scene = nil; self.screen = .result }
    }
    /// Abandonul păstrează tot ce s-a câștigat până acum.
    func abandon() { guard let s = scene?.sim, s.outcome == .running else { return }; s.abandon(); after(s, s.drainEvents(), 0) }
    func sleep() { if screen == .arena { record(bank()) }; awake = false; settle(); player?.stop(); disk.sync {} }
    func wake() { awake = true; settle(); if sound { player?.start() }; link.resend() }

    func play(_ h: WKHapticType) { WKInterfaceDevice.current().play(h) }
    private func applySound() {
        guard demo == nil else { return }
        if sound { if player == nil { player = SoundPlayer(voices: 6); player?.effects = 0.6; player?.music = 0 }; player?.start() } else { player?.stop() }
    }

    // MARK: Capturi
    enum Route: Hashable { case gear, options }
    @Published var path: [Route] = []
    private func startDemo(_ n: String) {
        switch n {
        case "arena", "arena2", "arena3", "arena4", "arena5", "arena6", "etaj":
            zone = ["arena2": "bolta", "arena3": "forja", "arena4": "ghetar", "arena5": "orologiu", "arena6": "gradina", "etaj": "galerii"][n] ?? "cisterne"
            let m = n == "etaj" ? MissionConfig.depth(10, seed: 4) : MissionConfig(zone: zone, difficulty: "scanteie", threat: 2, seed: n == "arena" ? 4 : 9), l = view.loadout
            let s = GameSim(mode: .arena, mission: m, loadout: l, tuning: .watch()), sc = ArenaScene(sim: s, art: ArenaArt(m, l, warm: false))
            var bot = Bot(seed: 2, skill: 0.6)
            for _ in 0..<2400 { s.step(1.0 / 30, bot.input(s, 1.0 / 30)); if s.enemies.count >= (n == "etaj" ? 1 : 3) && s.hero.swinging && s.hero.swingT > 0.1 && s.telegraphs.contains(where: { !$0.peaceful && (n == "arena" || !$0.hitsEnemies) }) { break } }
            sc.game = self; sc.frozen = true; scene = sc; screen = .arena
            hud = ArenaHUD(wave: s.wave, waves: GameData.shared.watch.waves.count); crown = 1
        case "echipament": path = [.gear]
        case "optiuni": path = [.options]
        case "rezultat": result = ArenaResult(won: true, xp: 96, coins: 41, items: Array(view.inventory.suffix(2)), relics: [], kills: 19, time: 102); screen = .result
        default: break
        }
    }
}
