import SwiftUI
import VatraAudio
import VatraCore
import VatraVoxel
#if os(watchOS)
import WatchKit
#endif

struct ArenaHUD: Equatable {
    var hp = 1.0, shield = false, wave = 0, waves = 5, ready = true, cooldown = 0.0, message: String?, tip: String?
}
/// Ce arată tutorialul deasupra luptei.
struct LessonHUD: Equatable { var step: LessonStep, hand = true, slow = false, resting = false, won = false
    /// Spre ce parte a ecranului e lumina din prima lecție (0 = dreapta, apoi din 45 în 45 de grade spre sus); pentru VoiceOver.
    var way: Int?
    static let ways = ["dreapta", "dreapta sus", "sus", "stânga sus", "stânga", "stânga jos", "jos", "dreapta jos"]
}
struct ArenaResult { var won: Bool, xp: Int, coins: Int, items: [Item], relics: [String], kills: Int, time: Double, left = false, floor = 0, record = false }

/// Opțiunile ceasului; țin de ceas, nu de personaj.
struct WatchOptions: Codable, Equatable {
    var leftHand = false, sensitivity = 1, bigButton = false, autopilot = false, secondFinger = false, sound = true
    /// Economie de baterie: 30 de cadre pe secundă în loc de 60.
    var saver = false
    static let names = ["Mică", "Normală", "Mare"]
    init() {}
    /// O opțiune nouă nu le șterge pe cele alese deja.
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self); func get<T: Decodable>(_ k: CodingKeys, _ v: T) -> T { (try? c.decodeIfPresent(T.self, forKey: k)) ?? v }
        leftHand = get(.leftHand, false); sensitivity = get(.sensitivity, 1); bigButton = get(.bigButton, false); autopilot = get(.autopilot, false); secondFinger = get(.secondFinger, false); sound = get(.sound, true); saver = get(.saver, false)
    }
}
/// Ce s-a măsurat în ultima luptă, pentru ecranul de diagnostic.
struct WatchHealth { var pace = WatchPace(), bytes = 0, load = 0.0, minutes = 0.0, battery: Double? }

/// Starea aplicației de ceas: progresul văzut de jucător, lupta curentă, sincronizarea.
/// Pe telefon rulează același cod, cu `sandbox`: o copie a progresului, care nu se scrie și nu se trimite nicăieri.
@MainActor final class WatchGame: ObservableObject {
    enum Screen { case menu, loading, arena, result, remind }
    enum Page: Hashable { case gear, options, gestures, health }
    @Published var screen = Screen.menu
    @Published var page: Page?
    @Published private(set) var view: SaveGame
    @Published private(set) var unsent = 0
    @Published var hud = ArenaHUD()
    @Published var lesson: LessonHUD?
    @Published private(set) var result: ArenaResult?
    @Published var zone: String { didSet { prefs.set(zone, forKey: "zona") } }
    @Published var chosen: String { didSet { prefs.set(chosen, forKey: "dificultate") } }
    @Published var threat = 1
    @Published var options: WatchOptions { didSet { keep(options, "optiuni"); if options.sound != oldValue.sound { applySound() }; applyOptions() } }
    @Published private(set) var coach: WatchCoach { didSet { keep(coach, "antrenor") } }
    /// Pauza deschisă de jucător.
    @Published private(set) var leaving = false
    /// Numărătoarea de la întoarcerea în luptă.
    @Published private(set) var countdown = 0
    var dimmed = false { didSet { if dimmed != oldValue { dimmed || leaving ? settle() : resume() } } }
    private var awake = true
    private func settle() { guard scene?.frozen != true else { return }; scene?.asleep = leaving || dimmed || !awake || countdown > 0; if scene?.asleep == true { pad.cancel() } }

    /// Mișcarea coroanei, în pași.
    let crownTicks = CrownTicks()
    private(set) var scene: ArenaScene?
    private var state: WatchState, player: SoundPlayer?, xp = 0, coins = 0, bankT = 0.0, loadToken = 0, safe = 0, resent = Date.distantPast
    private let store: SaveStore, disk = DispatchQueue(label: "vatra.ceas.salvare", qos: .utility), prefs: UserDefaults
    let demo: String?, sandbox: Bool, signals = Signals()
    /// Marginile ecranului văzute de meniuri, pentru jurnalul probelor.
    var insets = EdgeInsets()
    /// Cine joacă în locul degetului, în probele automate.
    var driver: ((GameSim, Double) -> Input)?
    nonisolated static let testSpeed = 8, labStore = "vatra.simulator.ceas"
    #if os(watchOS)
    let link = WatchLink()
    private(set) var auto: WatchAuto?
    #endif

    init(sandbox copy: SaveGame? = nil, demo scene: String? = nil) {
        let a = ProcessInfo.processInfo.arguments
        func arg(_ n: String) -> String? { a.firstIndex(of: n).flatMap { $0 + 1 < a.count ? a[$0 + 1] : nil } }
        sandbox = copy != nil; demo = sandbox ? scene : arg("-demo")
        prefs = copy != nil || demo != nil ? UserDefaults(suiteName: demo == nil ? Self.labStore : "vatra.ceas.demo") ?? .standard : .standard
        store = SaveStore(directory: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent(copy != nil ? "VatraSimulator" : demo == nil ? "Vatra" : "VatraDemo"), name: "ceas")
        var s = copy == nil && demo == nil ? (try? store.readPayload()).flatMap { WatchState.decode($0) } ?? WatchState() : WatchState(device: copy == nil ? "demo" : "simulator")
        if let copy { s.base = copy } else if demo != nil { s.base = DemoSave.make() }
        state = s; view = s.view; unsent = s.pending.count; safe = s.nextSeq - 1
        func read<T: Decodable>(_ k: String, _ p: UserDefaults) -> T? { p.data(forKey: k).flatMap { try? JSONDecoder().decode(T.self, from: $0) } }
        options = demo == nil ? read("optiuni", prefs) ?? WatchOptions() : WatchOptions()
        coach = demo == nil ? read("antrenor", prefs) ?? WatchCoach() : WatchCoach()
        zone = prefs.string(forKey: "zona") ?? "galerii"
        chosen = prefs.string(forKey: "dificultate") ?? ""
        if !openZones.contains(zone) { zone = openZones.last ?? "galerii" }
        deep = prefs.bool(forKey: "adanc") && view.isUnlocked(.adancul)
        threat = bestThreat
        applyOptions()
        if let demo { startDemo(demo); return }
        applySound()
        #if os(watchOS)
        link.pending = { [weak self] in guard let self else { return [] }; return self.state.pending.filter { $0.seq <= self.safe } } // doar ce e sigur pe disc
        link.onSave = { [weak self] in self?.receive($0) }
        persist(); link.activate()
        if let n = arg("-auto") { auto = WatchAuto.start(n, self); return } // probele din CI
        #endif
        ArenaArt.warm(view.loadout)
        if !coach.learned { startLesson(coach.step) } else if coach.rusty() { screen = .remind }
    }
    private func keep<T: Encodable>(_ v: T, _ k: String) { if demo == nil, let d = try? JSONEncoder().encode(v) { prefs.set(d, forKey: k) } }
    /// Pentru probe: a venit deja progresul de la telefon? Și un progres avansat pus direct.
    var fromPhone: Bool { state.base.revision > 0 }
    func useForTest(_ s: SaveGame) { state.base = s; changed() }

    // MARK: Progres
    /// Simulatorul de pe telefon și capturile nu scriu și nu trimit nimic.
    private var real: Bool { demo == nil && !sandbox }
    /// Evenimentele pleacă spre telefon abia după ce sunt sigure pe disc: un număr de ordine nu se refolosește niciodată.
    private func persist(_ then: (@MainActor @Sendable () -> Void)? = nil) {
        guard real else { return }
        let s = state, st = store
        disk.async { do { try st.write(s); DispatchQueue.main.async { MainActor.assumeIsolated { self.safe = max(self.safe, s.nextSeq - 1); then?() } } } catch { NSLog("VATRA salvare ceas: %@", "\(error)"); DispatchQueue.main.asyncAfter(deadline: .now() + 5) { MainActor.assumeIsolated { self.persist(then) } } } }
    }
    private func changed() { view = state.view; unsent = state.pending.count }
    private func record(_ a: [SyncAction]) {
        guard demo == nil, !a.isEmpty else { return }
        let e = a.map { state.record($0) }
        #if os(watchOS)
        let l = link; persist { l.queue(e) }
        #else
        _ = e
        #endif
        changed()
    }
    #if os(watchOS)
    private func receive(_ s: SaveGame) {
        guard state.receive(s) else { return }
        let l = link; persist { l.mirror() }; changed()
        if !openZones.contains(zone) { zone = openZones.last ?? "galerii" }
        if screen == .menu { threat = min(threat, 6) }
        // cel mult o retrimitere la 10 secunde, ca un eveniment neconfirmat să nu țină legătura ocupată
        if !state.pending.isEmpty, Date().timeIntervalSince(resent) > 10 { resent = Date(); link.resend() }
    }
    #endif
    func equip(_ i: Item) { record([.equip(itemID: i.id, at: view.equipTime(i.definition().slot))]); play(.tick); ArenaArt.warm(view.loadout) }
    var chestPrice: Int { GameData.shared.watch.chestPrice }
    @Published private(set) var lastChest: Item?
    func buyChest() {
        guard view.coins >= chestPrice else { play(.lose); return }
        let i = SaveGame.arenaChest(power: view.shopPower, seed: UInt64.random(in: 1 ... .max))
        record([.purchase(cost: chestPrice, item: i)]); lastChest = i
        play(.win); player?.play(i.rarity >= .unic ? .itemUnique : .itemRare)
    }

    // MARK: Alegerea arenei
    var openZones: [String] { (GameData.shared.zones + GameData.shared.hiddenZones).map(\.id).filter { view.isUnlocked(zone: $0, difficulty: "scanteie") } }
    /// Dificultatea aleasă, dacă e deblocată în zona curentă; altfel cea mai grea deblocată.
    var openDifficulties: [String] { GameData.shared.difficulties.map(\.id).filter { view.isUnlocked(zone: zone, difficulty: $0) } }
    var difficulty: String { openDifficulties.contains(chosen) ? chosen : openDifficulties.last ?? "scanteie" }
    func nextDifficulty() { let o = openDifficulties; guard !o.isEmpty else { return }; chosen = o[((o.firstIndex(of: difficulty) ?? 0) + 1) % o.count]; threat = bestThreat; play(.tick) }
    /// Adâncul: etaje la rând, de la cel mai adânc loc de pornire potrivit puterii.
    @Published var deep = false { didSet { prefs.set(deep, forKey: "adanc") } }
    var deepOpen: Bool { view.isUnlocked(.adancul) }
    var startFloor: Int { view.depthStarts.last { MissionConfig.depth($0, seed: 1).power() <= view.loadout.power + 1 } ?? 1 }
    func nextMode() { deep = deepOpen && !deep; play(.tick) }
    private func mission(_ t: Int, seed: UInt64 = 1) -> MissionConfig { deep && deepOpen ? MissionConfig.depth(startFloor, seed: seed, rebirth: view.rebirths) : MissionConfig(zone: zone, difficulty: difficulty, threat: t, seed: seed, rebirth: view.rebirths) }
    var bestThreat: Int { (1...6).last { MissionConfig(zone: zone, difficulty: difficulty, threat: $0, seed: 1).power() <= view.loadout.power + 1 } ?? 1 }
    func nextZone(_ d: Int = 1) { let o = openZones; zone = o[((o.firstIndex(of: zone) ?? 0) + d + o.count) % o.count]; threat = bestThreat; play(.tick) }

    // MARK: Relicva aleasă și coroana
    /// Locurile cu relicve echipate, în ordinea lor.
    var relicSlots: [Int] { (scene?.sim.loadout.relics ?? view.loadout.relics).enumerated().compactMap { $1 == nil ? nil : $0 } }
    @Published private var pick = 0
    /// Iconița arătată o clipă lângă coroană.
    @Published private(set) var crownShown = false
    private var crownToken = 0
    var slot: Int? { let r = relicSlots; return r.isEmpty ? nil : r[((pick % r.count) + r.count) % r.count] }
    var relicID: String? { slot.flatMap { scene?.sim.loadout.relics[$0] ?? view.loadout.relics[$0] } }
    /// Coroana alege relicva doar când sunt cel puțin două.
    var crownPicks: Bool { relicSlots.count > 1 && lesson == nil }
    func turnCrown(_ by: Int) {
        guard screen == .arena, crownPicks, by != 0 else { return }
        pick += by; crownShown = true; crownToken += 1; let t = crownToken
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) { if t == self.crownToken { self.crownShown = false } }
    }

    // MARK: Degetul
    private var pad = TouchPad(TouchReader())
    /// Colțul din stânga sus: o atingere aici deschide pauza. Tragerea și glisarea merg și de aici.
    static let corner = CGSize(width: 58, height: 52)
    private func applyOptions() {
        let s = GameData.shared.touch.sensitivity
        pad.reader.sensitivity = s[min(s.count - 1, max(0, options.sensitivity))]; pad.secondFinger = options.secondFinger; if let s = scene, s.pace.saving != options.saver { s.pace = WatchPace(grade: s.pace.grade, saving: options.saver); fps = s.pace.step.fps }
        scene?.controls.pilot = options.autopilot && scene?.sim.mode != .lesson ? scene?.controls.pilot ?? Bot(seed: 5, skill: 0.55) : nil
    }
    func touch(_ id: AnyHashable, _ phase: TouchPad.Phase, _ p: CGPoint, _ t: Double) {
        guard let s = scene, !s.asleep, !s.frozen else { return }
        pad.reader.helping = s.sim.lesson?.helping() ?? false
        let was = pad.reader.down, c = pad.handle(id, phase, Vec2(p.x, p.y), t), r = pad.reader
        s.finger = r.down ? p : nil
        s.controls.stick = r.stick.length > 0 ? ArenaScene.direction(r.stick.x, r.stick.y) * r.stick.length : .zero
        if was, !r.down, let g = r.last {
            if g == .tap, p.x < Self.corner.width, p.y < Self.corner.height { pause(); return }
            s.sim.touched(g)
        }
        switch c { case .roll(let d): s.controls.askRoll(ArenaScene.direction(d.x, d.y), s.sim); case .relic: useRelic(); case nil: break }
    }
    /// Sistemul a întrerupt gestul: eroul se oprește, nicio comandă.
    func touchLost() { guard pad.reader.down else { return }; pad.cancel(); scene?.finger = nil; scene?.controls.stick = .zero }
    /// Atingerea, butonul mare, al doilea deget și atingerea dublă a degetelor ajung toate aici.
    func useRelic() { guard let s = scene, !s.asleep else { return }; s.controls.slot = slot; s.controls.askRelic(s.sim) }

    // MARK: Pauză
    func pause() { guard screen == .arena, !leaving else { return }; leaving = true; settle(); play(.tick) }
    /// Înapoi în luptă, după o numărătoare de două secunde.
    func resume() {
        leaving = false
        guard screen == .arena, scene?.frozen == false, awake, !dimmed else { settle(); return }
        countToken += 1; count(2, countToken)
    }
    private var countToken = 0
    private func count(_ n: Int, _ t: Int) {
        guard t == countToken else { return }
        guard screen == .arena, awake, !dimmed, !leaving else { countdown = 0; return }
        countdown = n; settle()
        if n > 0 { play(.tick); DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.count(n - 1, t) } }
    }
    func sleep() { if screen == .arena { record(bank()) }; awake = false; countdown = 0; settle(); player?.stop(); if real { disk.sync {} } }
    func wake() {
        awake = true; if options.sound { player?.start() }
        if screen == .arena, !leaving, scene?.asleep == true { resume() } else { settle() }
        #if os(watchOS)
        link.resend()
        #endif
    }

    // MARK: Lupta
    func startArena() {
        cleared = 0; best = false; xp = 0; coins = 0; bankT = 0
        coach.startFight()
        enter(.arena, mission(threat, seed: UInt64.random(in: 1 ... .max)), nil)
    }
    /// Tutorialul, de la lecția dată. Nu dă și nu ia nimic.
    func startLesson(_ s: LessonStep = .move) {
        page = nil; enter(.lesson, MissionConfig(zone: "galerii", difficulty: "scanteie", threat: 1, seed: 7), nil, s)
    }
    private var cleared = 0, best = false, descending = false
    @Published private(set) var loadingText = "Se aprinde arena"
    /// Pregătește lupta; `last` = etajul de deasupra, de unde eroul coboară cu viața pe care o are.
    private func enter(_ mode: SimMode, _ m: MissionConfig, _ last: GameSim?, _ step: LessonStep = .move) {
        loadToken += 1; let token = loadToken
        let l = view.loadout, owned = Set(view.relics), combos = view.combos, secrets = view.secrets
        loadingText = mode == .lesson ? "Primii pași" : m.kind == .adancul ? "Etajul \(m.floor)" : "Se aprinde arena"
        screen = .loading; result = nil; leaving = false; pick = 0; lesson = nil; crownShown = false
        Task.detached(priority: .userInitiated) {
            let t = Date(), art = ArenaArt(m, l, mode: mode), took = Date().timeIntervalSince(t)
            await MainActor.run {
                guard token == self.loadToken else { return }
                let s = last?.descend() ?? GameSim(mode: mode, mission: m, loadout: l, tuning: .watch(), lesson: step); s.ownedRelics = owned; s.knownCombos = combos; s.knownSecrets = secrets
                self.health.load = took; self.show(ArenaScene(sim: s, art: art))
                if m.kind == .adancul { self.say(m.isBossFloor ? "Boss" : "Etajul \(m.floor)") }
                self.play(.start)
            }
        }
    }
    private func show(_ sc: ArenaScene) {
        sc.game = self; sc.driver = driver; scene = sc; sc.pace = WatchPace(grade: health.pace.grade, saving: options.saver); fps = sc.pace.step.fps; began = Date(); charge = Self.battery
        let m = sc.sim.mission
        hud = ArenaHUD(waves: m.kind == .adancul ? (m.isBossFloor ? 1 : 2) : GameData.shared.watch.waves.count)
        lesson = sc.sim.lesson.map { LessonHUD(step: $0.step, resting: true) }
        applyOptions(); screen = .arena; settle()
    }
    private func say(_ m: String, _ time: Double = 1.3) { hud.message = m; let t = loadToken; DispatchQueue.main.asyncAfter(deadline: .now() + time) { if t == self.loadToken, self.hud.message == m { self.hud.message = nil } } }
    private func teach(_ t: WatchTip) {
        guard lesson == nil, coach.offer(t) else { return }
        hud.tip = t.text; let k = loadToken
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { if k == self.loadToken { self.hud.tip = nil } }
    }

    /// Apelată de scenă după fiecare pas.
    func after(_ s: GameSim, _ events: [SimEvent], _ dt: Double) {
        player?.play(events, hero: s.hero.pos)
        for e in events {
            switch e {
            case .warn: play(.danger)       // înainte de lovitură
            case .heroHit: play(.hurt)
            case .heroDied: play(.lose)
            case .missionComplete: play(.win)
            case .perfect: play(.perfect); if s.mode == .arena { teach(.perfect) }
            case .relic: if s.mode == .arena { teachPinch() }
            case .telegraph: if s.mode == .arena, s.telegraphs.contains(where: { !$0.harmless && !$0.peaceful && !$0.hitsEnemies && $0.contains(s.hero.pos, radius: 0.3) }) { teach(.danger) }
            case .wave(let n):
                if s.mode == .arena, !(s.mission.kind == .adancul && n == 1) { say("Valul \(n)") }
                if n > 1, crownPicks { teach(.crown) }
            case .lesson(let x): coach.reached(x)
            case .lessonWin: play(.win)
            case .lessonHint: play(.tick)
            case .goal: if s.mode == .lesson { play(.perfect) }
            case .secret(let id, _): if let n = GameData.shared.item(id)?.name { say("Secret: \(n)", 2.4) }; play(.win)
            case .combo(let id, _): if let n = GameData.shared.combos.first(where: { $0.id == id })?.name { say(n, 2) }; play(.win)
            default: break
            }
        }
        if s.mode == .lesson { if s.outcome == .victory { endLesson() }; return }
        var now: [SyncAction] = []
        for r in s.drainRewards() {
            switch r { case .xp(let v): xp += v; case .coins(let v): coins += v; default: now.append(.reward(r)); if case .relic(let id) = r { s.ownedRelics.insert(id) } }
        }
        bankT += dt
        if !now.isEmpty || bankT > 15 || s.outcome != .running { now += bank() }
        record(now)
        if s.outcome != .running { finish(s) }
    }
    private func teachPinch() {
        #if os(watchOS)
        if #available(watchOS 11.0, *) { teach(.pinch) }
        #endif
    }
    /// Tutorialul s-a terminat sau a fost sărit.
    func endLesson() {
        guard lesson != nil else { return }
        coach.finishLesson(); lesson = nil; close(.menu)
    }
    // MARK: Măsurători
    /// Cadrele cerute ecranului: 60, sau 30 când ceasul nu ține pasul ori se economisește bateria.
    @Published private(set) var fps = 60
    private(set) var health = WatchHealth()
    private var began = Date(), charge: Double?
    func paced(_ p: WatchPace) { fps = p.step.fps }
    static var battery: Double? {
        #if os(watchOS)
        let d = WKInterfaceDevice.current(); d.isBatteryMonitoringEnabled = true; let v = d.batteryLevel; return v < 0 ? nil : Double(v)
        #else
        nil
        #endif
    }
    private func measure() {
        guard let s = scene, !s.frozen else { return }
        health.pace = s.pace; health.bytes = s.art.bytes + ArenaSheets.shared.bytes; let t = Date().timeIntervalSince(began) / 60; health.minutes += t
        if let a = charge, let b = Self.battery { health.battery = (health.battery ?? 0) + max(0, a - b) }
    }
    private func close(_ to: Screen) { measure(); loadToken += 1; scene?.isPaused = true; scene = nil; leaving = false; countdown = 0; screen = to }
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
            descending = true; let n = s.mission.floor; cleared = n; best = best || n > view.depthRecord; record([.depth(n)]); play(.step)
            let t = loadToken
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.descending = false; guard t == self.loadToken, self.screen == .arena else { return }; self.measure(); self.scene?.isPaused = true; self.scene = nil; self.enter(.arena, MissionConfig.depth(n + 1, seed: s.mission.seed, rebirth: s.mission.rebirth), s) }
            return
        }
        guard !descending else { return }
        let won = s.outcome == .victory || cleared > 0, e = s.earned
        record([.arena(won: won, kills: s.kills)])
        result = ArenaResult(won: won, xp: e.xp, coins: e.coins, items: e.items, relics: e.relics, kills: s.kills, time: s.earlier + s.time, left: left, floor: s.mission.floor, record: best)
        DispatchQueue.main.asyncAfter(deadline: .now() + (won ? 0.2 : 0.9)) { guard self.screen == .arena else { return }; self.close(.result) }
    }
    /// Abandonul păstrează tot ce s-a câștigat până acum.
    func abandon() {
        guard let s = scene?.sim, s.outcome == .running else { return }
        if s.mode == .lesson { endLesson(); return }
        leaving = false; s.abandon(); after(s, s.drainEvents(), 0)
    }
    func reminded() { coach.reminded(); screen = .menu }

    func play(_ b: Buzz) { if demo == nil { signals.play(b) } }
    private func applySound() {
        guard demo == nil else { return }
        if options.sound { if player == nil { player = SoundPlayer(voices: 6); player?.effects = 0.6; player?.music = 0 }; player?.start() } else { player?.stop() }
    }
    /// Simulatorul de pe telefon se închide.
    func shutDown() { close(.menu); player?.stop(); player = nil }

    // MARK: Capturi
    private func startDemo(_ n: String) {
        coach.finishLesson()
        func stop(_ s: GameSim, _ limit: Int = 4800, _ f: (GameSim) -> Bool) -> ArenaScene {
            var b = ThumbBot(seed: 2)
            for _ in 0..<limit { s.step(1.0 / 60, b.input(s, 1.0 / 60)); if f(s) { break } }
            let sc = ArenaScene(sim: s, art: ArenaArt(s.mission, view.loadout, mode: s.mode)); sc.frozen = true; show(sc); return sc
        }
        switch n {
        case "arena", "arena2", "arena3", "arena4", "arena5", "arena6", "etaj", "coroana", "pauza", "sfat", "buton":
            zone = ["arena2": "bolta", "arena3": "forja", "arena4": "ghetar", "arena5": "orologiu", "arena6": "gradina", "etaj": "galerii"][n] ?? "cisterne"
            let m = n == "etaj" ? MissionConfig.depth(10, seed: 4) : MissionConfig(zone: zone, difficulty: "scanteie", threat: 2, seed: n == "arena" ? 4 : 9)
            let sc = stop(GameSim(mode: .arena, mission: m, loadout: view.loadout, tuning: .watch())) { s in s.enemies.count >= (n == "etaj" ? 1 : 3) && s.hero.swinging && s.hero.swingT > 0.1 && s.telegraphs.contains { !$0.peaceful && !$0.hitsEnemies } }
            hud.wave = sc.sim.wave; hud.hp = sc.sim.hero.hp / sc.sim.stats.maxHP
            switch n { case "coroana": pick = 1; crownShown = true; case "pauza": leaving = true; case "sfat": hud.tip = WatchTip.danger.text; case "buton": options.bigButton = true; default: break }
        case "lectie1", "lectie2", "lectie3", "lectie4", "lectie5":
            let k = LessonStep(rawValue: Int(n.dropFirst(6))! - 1)!
            let sc = stop(GameSim(mode: .lesson, mission: MissionConfig(zone: "galerii", difficulty: "scanteie", threat: 1, seed: 7), loadout: view.loadout, tuning: .watch(), lesson: k)) { s in
                switch k { case .roll: s.telegraphs.contains { $0.t > 0.6 }; case .fight: s.enemies.filter(\.alive).count > 2 && s.telegraphs.contains { !$0.harmless }; default: s.time > 1.5 }
            }
            lesson = LessonHUD(step: sc.sim.lesson!.step)
        case "echipament": page = .gear
        case "optiuni": page = .options
        case "gesturi": page = .gestures
        case "diagnostic": page = .health
        case "amintire": screen = .remind
        case "rezultat": result = ArenaResult(won: true, xp: 96, coins: 41, items: Array(view.inventory.suffix(2)), relics: [], kills: 19, time: 102); screen = .result
        default: break
        }
    }
}
