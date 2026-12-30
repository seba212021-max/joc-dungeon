import SwiftUI
import VatraAudio
import VatraCore
import VatraVoxel
#if os(watchOS)
import WatchKit
#endif

struct ArenaHUD: Equatable {
    var hp = 1.0, shield = false, wave = 0, waves = 5, ready = true, cooldown = 0.0, boss: Double?, message: String?, tip: String?, fps: String?
}
/// Ce arată tutorialul deasupra luptei.
struct LessonHUD: Equatable { var step: LessonStep, hand = true, slow = false, resting = false, won = false
    /// Spre ce parte a ecranului e lumina din prima lecție (0 = dreapta, apoi din 45 în 45 de grade spre sus); pentru VoiceOver.
    var way: Int?
    /// Lecția a doua reluată fără deget pe ecran: întâi trebuie tras, apoi ridicat.
    var lifted = false
    /// Câte reușite din câte cere lecția.
    var count = 0, of = 0
    var text: String { lifted ? "Trage puțin, apoi ridică degetul" : step.text }
    static let ways = ["dreapta", "dreapta sus", "sus", "stânga sus", "stânga", "stânga jos", "jos", "dreapta jos"]
}
struct ArenaResult { var won: Bool, xp: Int, coins: Int, items: [Item], relics: [String], kills: Int, time: Double, left = false, floor = 0, record = false, mode = WatchMode.arena, ease = false }

/// Opțiunile ceasului; țin de ceas, nu de personaj.
struct WatchOptions: Codable, Equatable {
    var leftHand = false, sensitivity = 1, bigButton = false, autopilot = false, secondFinger = false, sound = true
    /// Performanță = 60 de cadre; Calitate = 30, cu tot ce poate ceasul; Economie = 30, cu efecte puține.
    var look = WatchLook.performance, showFPS = false
    static let names = ["Mică", "Normală", "Mare"]
    init() {}
    /// O opțiune nouă nu le șterge pe cele alese deja.
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self); func get<T: Decodable>(_ k: CodingKeys, _ v: T) -> T { (try? c.decodeIfPresent(T.self, forKey: k)) ?? v }
        leftHand = get(.leftHand, false); sensitivity = get(.sensitivity, 1); bigButton = get(.bigButton, false); autopilot = get(.autopilot, false); secondFinger = get(.secondFinger, false); sound = get(.sound, true); look = get(.look, .performance); showFPS = get(.showFPS, false)
        // înainte exista doar „Economie”, pornită sau oprită
        if !c.contains(.look), let o = try? d.container(keyedBy: Old.self), (try? o.decode(Bool.self, forKey: .saver)) == true { look = .saver }
    }
    private enum Old: String, CodingKey { case saver }
}
/// Ce s-a măsurat în ultima luptă, pentru ecranul de diagnostic.
struct WatchHealth { var pace = WatchPace(), bytes = 0, late = 0, load = 0.0, minutes = 0.0, battery: Double? }

/// Starea aplicației de ceas: progresul văzut de jucător, lupta curentă, sincronizarea.
/// Pe telefon rulează același cod, cu `sandbox`: o copie a progresului, care nu se scrie și nu se trimite nicăieri.
@MainActor final class WatchGame: ObservableObject {
    enum Screen { case menu, loading, arena, doors, result, remind }
    enum Page: Hashable { case item(Slot), relic(Int), improve(String), gestures, health }
    /// Pagina meniului, răsfoită cu coroana.
    @Published var menuPage = 0
    @Published var screen = Screen.menu
    @Published var page: Page?
    @Published private(set) var view: SaveGame
    @Published private(set) var unsent = 0
    @Published var hud = ArenaHUD() { didSet { if hud.ready, !oldValue.ready, lesson == nil, screen == .arena { play(.ready) } } }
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
    private func settle() { guard scene?.frozen != true else { return }; scene?.asleep = leaving || dimmed || !awake || countdown > 0; let s = scene?.asleep == true; if s { pad.cancel() }; if still != s { still = s } }
    /// Lupta stă: nu se mai desenează niciun cadru.
    @Published private(set) var still = false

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
        mode = prefs.string(forKey: "mod").flatMap(WatchMode.init) ?? .arena; if !view.isUnlocked(mode) { mode = .arena }
        outing = demo == nil ? read("iesire", prefs) : nil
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
    func equip(_ i: Item) { equip([i]) }
    func equip(_ l: [Item]) { guard !l.isEmpty else { return }; record(l.map { .equip(itemID: $0.id, at: view.equipTime($0.definition().slot)) }); play(.step); ArenaArt.warm(view.loadout) }
    func setRelic(_ id: String?, slot: Int) { record([.relics(view.relics(with: id, slot: slot), at: view.relicTime())]); play(.step) }
    func upgrade(_ i: Item) {
        guard view.canUpgrade(i) else { play(.lose); return }
        record([.upgrade(itemID: i.id, cost: view.upgradeCost(of: i))]); play(.win); player?.play(.upgrade)
    }
    /// Se poate pune încă o treaptă în runa aceasta?
    func canPut(_ r: String, _ i: Item, _ slot: Int) -> Bool { var s = view; return s.investRune(item: i.id, slot: slot, rune: r) }
    func put(_ r: String, _ i: Item, _ slot: Int) { guard canPut(r, i, slot) else { play(.lose); return }; record([.rune(itemID: i.id, slot: slot, rune: r)]); play(.win) }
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
    func openDifficulties(in z: String) -> [String] { GameData.shared.difficulties.map(\.id).filter { view.isUnlocked(zone: z, difficulty: $0) } }
    var openDifficulties: [String] { openDifficulties(in: zone) }
    var difficulty: String { openDifficulties.contains(chosen) ? chosen : openDifficulties.last ?? "scanteie" }
    func nextDifficulty(_ d: Int = 1) { let o = openDifficulties; guard !o.isEmpty else { return }; chosen = o[((o.firstIndex(of: difficulty) ?? 0) + d + o.count) % o.count]; threat = bestThreat; play(.tick) }
    // MARK: Modul
    @Published var mode = WatchMode.arena { didSet { prefs.set(mode.rawValue, forKey: "mod") } }
    /// Modurile, în ordine; cele închise se văd, ca să știi ce urmează, dar nu mai departe de primul.
    var modes: [WatchMode] { let o = WatchMode.allCases.filter { view.isUnlocked($0) }; return o + WatchMode.allCases.filter { !view.isUnlocked($0) }.prefix(1) }
    func nextMode(_ d: Int = 1) { let m = modes; mode = m[((m.firstIndex(of: mode) ?? 0) + d + m.count) % m.count]; play(.tick) }
    var startFloor: Int { view.depthStarts.last { MissionConfig.depth($0, seed: 1).power() <= view.loadout.power + 1 } ?? 1 }
    /// Provocarea de azi a fost deja câștigată?
    var dailyDone: Bool { coach.daily == Outing.today() }
    var daily: Outing { Outing.daily(Outing.today(), for: view, zones: openZones) }
    /// Ieșirea începută și neterminată. Stă și pe disc.
    @Published private(set) var outing: Outing? { didSet { if demo == nil, outing != oldValue { if let o = outing { keep(o, "iesire") } else { prefs.removeObject(forKey: "iesire") } } } }
    private func planned() -> Outing {
        var o = mode == .zi ? daily : Outing(mode, zone: zone, difficulty: difficulty, threat: threat, seed: UInt64.random(in: 1 ... UInt64(UInt32.max)), rebirth: view.rebirths)
        if mode == .adanc { o.floor = startFloor }
        return o
    }
    var bestThreat: Int { (1...6).last { MissionConfig(zone: zone, difficulty: difficulty, threat: $0, seed: 1).power() <= view.loadout.power + 1 } ?? 1 }
    func nextZone(_ d: Int = 1) { let o = openZones; zone = o[((o.firstIndex(of: zone) ?? 0) + d + o.count) % o.count]; threat = bestThreat; play(.tick) }

    // MARK: Relicva aleasă și coroana
    /// Locurile cu relicve echipate, în ordinea lor.
    var relicSlots: [Int] { (scene?.sim.loadout.relics ?? view.loadout.relics).enumerated().compactMap { $1 == nil ? nil : $0 } }
    @Published private var pick = 0
    /// Relicva aleasă rămâne aleasă și în camera următoare.
    private var liked: String?
    /// Iconița arătată o clipă lângă coroană.
    @Published private(set) var crownShown = false
    private var crownToken = 0
    var slot: Int? { let r = relicSlots; return r.isEmpty ? nil : r[((pick % r.count) + r.count) % r.count] }
    var relicID: String? { slot.flatMap { scene?.sim.loadout.relics[$0] ?? view.loadout.relics[$0] } }
    /// Coroana alege relicva doar când sunt cel puțin două.
    var crownPicks: Bool { relicSlots.count > 1 && lesson == nil }
    func turnCrown(_ by: Int) {
        guard screen == .arena, crownPicks, by != 0 else { return }
        pick += by; liked = relicID; crownShown = true; crownToken += 1; let t = crownToken
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) { if t == self.crownToken { self.crownShown = false } }
    }

    // MARK: Degetul
    private var pad = TouchPad(TouchReader())
    /// Colțul din stânga sus: o atingere aici deschide pauza. Tragerea și glisarea merg și de aici.
    static let corner = CGSize(width: 58, height: 52)
    private func applyOptions() {
        let s = GameData.shared.touch.sensitivity
        pad.reader.sensitivity = s[min(s.count - 1, max(0, options.sensitivity))]; pad.secondFinger = options.secondFinger; if let s = scene, s.pace.look != options.look { s.pace = s.pace.next(options.look); fps = s.pace.step.fps }
        scene?.controls.pilot = options.autopilot && scene?.sim.mode != .lesson ? scene?.controls.pilot ?? Bot(seed: 5, skill: 0.55) : nil
    }
    func touch(_ id: AnyHashable, _ phase: TouchPad.Phase, _ p: CGPoint, _ t: Double) {
        guard let s = scene, !s.frozen else { return }
        // pauza merge și în numărătoarea de la revenire, când lupta încă stă
        if phase == .ended, !pad.reader.down, p.x < Self.corner.width, p.y < Self.corner.height { pause(); return }
        guard !s.asleep else { return }
        pad.reader.helping = s.sim.lesson?.helping() ?? false
        let was = pad.reader.down, c = pad.handle(id, phase, Vec2(p.x, p.y), t), r = pad.reader
        s.finger = r.down ? p : nil
        s.controls.stick = r.stick.length > 0 ? ArenaScene.direction(r.stick.x, r.stick.y) * r.stick.length : .zero
        if was, !r.down, let g = r.last {
            if g == .tap || g == .press, p.x < Self.corner.width, p.y < Self.corner.height { pause(); return }
            s.sim.touched(g)
        }
        switch c { case .roll(let d): s.controls.askRoll(ArenaScene.direction(d.x, d.y), s.sim); case .relic: useRelic(); case nil: break }
    }
    /// Ecranul se schimbă: un deget rămas apăsat nu mai are ce comanda.
    private func letGo() { pad.cancel(); scene?.finger = nil; scene?.controls.stick = .zero }
    /// Sistemul a întrerupt gestul: eroul se oprește, nicio comandă.
    func touchLost() { guard pad.reader.down else { return }; pad.cancel(); scene?.finger = nil; scene?.controls.stick = .zero }
    /// Atingerea, butonul mare, al doilea deget și atingerea dublă a degetelor ajung toate aici.
    func useRelic() { guard let s = scene, !s.asleep else { return }; s.controls.slot = slot; s.controls.askRelic(s.sim) }

    // MARK: Pauză
    func pause() { guard screen == .arena, !leaving else { return }; leaving = true; countToken += 1; countdown = 0; settle(); play(.tick) }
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
    func sleep() { if screen == .arena { record(bank()); remember() }; awake = false; countdown = 0; settle(); player?.stop(); if real { disk.sync {} } }
    func wake() {
        awake = true; if options.sound { player?.start() }
        if screen == .arena, !leaving, scene?.asleep == true { resume() } else { settle() }
        #if os(watchOS)
        link.resend()
        #endif
    }

    // MARK: Lupta
    /// Pornește modul ales sau, dacă a rămas o ieșire neterminată, o continuă.
    func startArena(easy: Bool = false) {
        guard view.isUnlocked(mode) || outing != nil else { play(.lose); return }
        page = nil; menuPage = 0; result = nil; xp = 0; coins = 0; bankT = 0
        if outing?.choosing == true { screen = .doors; return }
        if outing == nil {
            var o = planned(); o.easy = easy; coach.startFight(); o.first = o.mode == .arena ? coach.firstFight() : nil
            outing = o; meet(); cleared = 0; best = false
        } else { cleared = max(0, (outing?.floor ?? 0) - startedFrom) }
        fight(nil)
    }
    /// Cel mult un dușman nou pe luptă.
    private func meet() { guard var o = outing else { return }; o.pool = coach.meet(o.mission, cleared: view.everCleared); outing = o }
    /// Renunță la ieșirea neterminată; prada ei e deja la erou.
    func forget() { outing = nil; play(.tick) }
    /// Ține minte unde a rămas lupta.
    private func remember() { guard let s = scene?.sim, s.mode == .arena, var o = outing else { return }; o.mark(s); outing = o }
    /// Tutorialul, de la lecția dată. Nu dă și nu ia nimic.
    func startLesson(_ s: LessonStep = .move) {
        page = nil
        enter(.lesson, MissionConfig(zone: "galerii", difficulty: "scanteie", threat: 1, seed: 7), "Primii pași") { l in GameSim(mode: .lesson, mission: MissionConfig(zone: "galerii", difficulty: "scanteie", threat: 1, seed: 7), loadout: l, tuning: .watch(), lesson: s) }
    }
    private var cleared = 0, best = false, moving = false
    private var startedFrom: Int { get { prefs.integer(forKey: "etaj-start") } set { prefs.set(newValue, forKey: "etaj-start") } }
    @Published private(set) var loadingText = "Se aprinde arena"
    /// Camera de acum a ieșirii; `last` = lupta dinainte, de unde eroul vine cu viața pe care o are.
    private func fight(_ last: GameSim?) {
        guard let o = outing else { return }
        if last == nil, cleared == 0, o.mode == .adanc { startedFrom = o.floor }
        let m = o.mission, b = o.brief()
        let text: String = switch o.mode { case .adanc: "Etajul \(m.floor)"; case .expeditie: b.boss != nil ? "Bossul te așteaptă" : "Camera \(o.room + 1) din \(o.rooms)"; case .duel: "Bossul te așteaptă"; case .zi: "Provocarea zilei"; case .arena: "Se aprinde arena" }
        enter(.arena, m, text, boss: b.boss) { l in o.sim(l, after: last) }
    }
    /// Pregătește lupta în fundal.
    private func enter(_ mode: SimMode, _ m: MissionConfig, _ text: String, boss: String? = nil, _ make: @escaping @Sendable (Loadout) -> GameSim) {
        loadToken += 1; let token = loadToken
        let l = view.loadout, owned = Set(view.relics), combos = view.combos, secrets = view.secrets
        loadingText = text; screen = .loading; result = nil; leaving = false; pick = 0; lesson = nil; crownShown = false; letGo()
        let pool = mode == .lesson ? nil : outing?.brief().pool
        Task.detached(priority: .userInitiated) {
            let t = Date(), art = ArenaArt(m, l, mode: mode, boss: boss, pool: pool), took = Date().timeIntervalSince(t)
            await MainActor.run {
                guard token == self.loadToken else { return }
                let s = make(l); s.ownedRelics = owned.union(s.ownedRelics); s.knownCombos = combos; s.knownSecrets = secrets
                self.health.load = took; self.show(ArenaScene(sim: s, art: art))
                if let b = boss.flatMap({ GameData.shared.boss($0) }) { self.say(b.name, 2) } else if m.kind == .adancul { self.say("Etajul \(m.floor)") }
                else if mode == .arena, let r = m.risks.first.flatMap({ GameData.shared.risk($0) }) { self.say(r.name, 2) }
                self.play(.start)
            }
        }
    }
    // MARK: Drumul
    func choose(_ k: Int) {
        guard screen == .doors, var o = outing, o.doors.indices.contains(k) else { return }
        o.choose(k); doorTip = false; outing = o; meet(); play(.step); fight(resting); resting = nil
    }
    private var resting: GameSim?
    private func show(_ sc: ArenaScene) {
        sc.game = self; sc.driver = driver; still = false; scene = sc; sc.pace = health.pace.next(options.look); sc.pace.hold = demo != nil; pick = liked.flatMap { x in relicSlots.firstIndex { sc.sim.loadout.relics[$0] == x } } ?? 0; letGo(); _ = ArenaSheets.shared.takeLate(); fps = sc.pace.step.fps; began = Date(); charge = Self.battery
        hud = ArenaHUD(waves: sc.sim.brief.boss != nil ? 1 : sc.sim.brief.waves.count)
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
            case .notReady: if lesson == nil { play(.tick) } // comanda a fost auzită, dar nu se poate încă
            case .bossPhase: play(.boss)
            case .heroDied: play(.lose)
            case .missionComplete: play(.win)
            case .perfect: play(.perfect); if s.mode == .arena { teach(.perfect) }
            case .relic: if s.mode == .arena { teachPinch() }
            case .telegraph: if s.mode == .arena, s.telegraphs.contains(where: { !$0.harmless && !$0.peaceful && !$0.hitsEnemies && $0.contains(s.hero.pos, radius: 0.3) }) { teach(.danger) }
            case .wave(let n):
                if s.mode == .arena, n > 1 { say("Valul \(n)") }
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
            switch r { case .xp(let v): xp += v; case .coins(let v): coins += v; default:
                now.append(.reward(r))
                // prada rară se simte și se citește
                if case .relic(let id) = r { s.ownedRelics.insert(id); play(.rare); say(GameData.shared.relic(id)?.name ?? "Relicvă nouă", 2) }
                if case .item(let i) = r, i.rarity >= .unic { play(.rare); say(i.name(), 2) }
            }
        }
        bankT += dt
        if !now.isEmpty || bankT > 15 || s.outcome != .running { now += bank(); remember() }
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
        health.pace = s.pace; health.bytes = s.art.bytes + ArenaSheets.shared.bytes; health.late = ArenaSheets.shared.takeLate(); let t = Date().timeIntervalSince(began) / 60; health.minutes += t
        NSLog("VATRA ritm: %d fps, cel mai lent %d ms, imagini %d MB, cadre citite pe loc %d", Int(s.pace.fps.rounded()), Int(s.pace.worst * 1000), health.bytes >> 20, health.late)
        if let a = charge, let b = Self.battery { health.battery = (health.battery ?? 0) + max(0, a - b) }
    }
    private func close(_ to: Screen) { measure(); letGo(); loadToken += 1; scene?.isPaused = true; scene = nil; leaving = false; countdown = 0; screen = to }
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
        guard !moving, var o = outing else { return }
        if s.outcome == .victory, o.mode == .adanc {
            // etaj terminat: recordul se trimite pe loc, apoi scena următoare
            let n = o.floor; cleared += 1; best = best || n > view.depthRecord; record([.depth(n)]); play(.step)
            o.floor = n + 1; o.wave = 0; o.bossLeft = 1; keepHero(&o, s); outing = o; meet(); leave { self.fight(s) }
            return
        }
        if s.outcome == .victory, !o.cleared() {
            // cameră terminată: alegi drumul, sau mergi direct la boss
            keepHero(&o, s); if o.doors.count == 1 { o.choose(0); outing = o; meet(); leave { self.fight(s) } } else { outing = o; resting = s; if coach.offer(.doors) { doorTip = true }; leave { self.close(.doors) } }
            return
        }
        let won = s.outcome == .victory || cleared > 0, e = s.earned; var more: [SyncAction] = [.arena(won: won, kills: s.kills)], xp = e.xp, coins = e.coins
        if o.mode == .zi, s.outcome == .victory, case let day = o.day ?? Outing.today(), coach.daily != day {
            let d = GameData.shared.outings; more += [.reward(.xp(d.dailyXP)), .reward(.coins(d.dailyCoins))]; xp += d.dailyXP; coins += d.dailyCoins; coach.dailyWon(day)
        }
        if !left { coach.ended(won: won) }
        outing = nil; record(more)
        result = ArenaResult(won: won, xp: xp, coins: coins, items: e.items, relics: e.relics, kills: s.kills, time: s.earlier + s.time, left: left, floor: s.mission.floor, record: best, mode: o.mode, ease: !won && !left && !o.easy && coach.offersEase())
        DispatchQueue.main.asyncAfter(deadline: .now() + (won ? 0.2 : 0.9)) { guard self.screen == .arena else { return }; self.close(.result) }
    }
    /// Viața cu care a ieșit din cameră, pentru reluarea de după închiderea aplicației.
    private func keepHero(_ o: inout Outing, _ s: GameSim) {
        o.health = max(0.05, min(1, s.hero.hp / s.stats.maxHP)); o.arrows = s.hero.arrows; o.time = s.earlier + s.time; o.kills = s.kills; o.xp = s.earned.xp; o.coins = s.earned.coins; o.items = s.earned.items; o.relics = s.earned.relics
    }
    @Published private(set) var doorTip = false
    /// Pata de mărimea degetului, pentru capturile de verificare.
    private(set) var fingerSpot = false
    /// O clipă de liniște după victorie, apoi scena următoare.
    private func leave(_ then: @escaping @MainActor () -> Void) {
        moving = true; let t = loadToken
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.moving = false; guard t == self.loadToken, self.screen == .arena else { return }; self.measure(); self.scene?.isPaused = true; self.scene = nil; then() }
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
    private func startDemo(_ name: String) {
        coach.finishLesson()
        // „cal-…”: aceeași captură, în modul Calitate
        let n = name.hasPrefix("cal-") ? String(name.dropFirst(4)) : name; if n != name { options.look = .quality; options.showFPS = true }
        func stop(_ s: GameSim, _ limit: Int = 4800, _ f: (GameSim) -> Bool) -> ArenaScene {
            var b = ThumbBot(seed: 2)
            for _ in 0..<limit { s.step(1.0 / 60, b.input(s, 1.0 / 60)); if f(s) { break } }
            let sc = ArenaScene(sim: s, art: ArenaArt(s.mission, view.loadout, mode: s.mode, boss: s.brief.boss)); sc.frozen = true; show(sc); return sc
        }
        switch n {
        // captura unei lupte: `lupta-<zona>`, `boss-<zona>`, `etaj`, sau „cisterne” cu ceva deschis deasupra
        case _ where n.hasPrefix("lupta-") || n.hasPrefix("boss-") || ["arena", "etaj", "coroana", "pauza", "sfat", "buton", "deget"].contains(n):
            let p = n.split(separator: "-").map(String.init), duel = p[0] == "boss"
            zone = p.count > 1 ? p[1] : n == "etaj" ? "galerii" : "cisterne"
            let m = n == "etaj" ? MissionConfig.depth(10, seed: 4) : MissionConfig(zone: zone, difficulty: "scanteie", threat: 2, seed: n == "arena" ? 4 : 9)
            var o = Outing(n == "etaj" ? .adanc : duel ? .duel : .arena, zone: zone, difficulty: "scanteie", threat: 2, seed: m.seed); o.floor = 10
            let s = o.sim(view.loadout)
            // pericolul vine de sub deget: cazul cel mai greu de citit
            func below(_ s: GameSim) -> Bool { s.enemies.count >= 2 && s.telegraphs.contains { t in let d = Iso.project(t.pos - s.hero.pos).y; return !t.peaceful && !t.hitsEnemies && t.t > 0.3 && d < -0.6 && d > -3 } }
            let sc = stop(s) { s in n == "deget" ? below(s) : s.enemies.count >= (duel || n == "etaj" ? 1 : 3) && s.time > (duel ? 6 : 0) && s.hero.swinging && s.hero.swingT > 0.1 && s.telegraphs.contains { !$0.peaceful && !$0.hitsEnemies } }
            hud.wave = sc.sim.wave; hud.hp = sc.sim.hero.hp / sc.sim.stats.maxHP
            switch n { case "coroana": pick = 1; crownShown = true; case "pauza": leaving = true; case "sfat": hud.tip = WatchTip.danger.text; case "buton": options.bigButton = true; case "deget": fingerSpot = true; sc.finger = CGPoint(x: 125, y: 193); default: break }
        case "lectie1", "lectie2", "lectie3", "lectie4", "lectie5":
            let k = LessonStep(rawValue: Int(n.dropFirst(6))! - 1)!
            let sc = stop(GameSim(mode: .lesson, mission: MissionConfig(zone: "galerii", difficulty: "scanteie", threat: 1, seed: 7), loadout: view.loadout, tuning: .watch(), lesson: k)) { s in
                switch k { case .roll: s.telegraphs.contains { $0.t > 0.6 }; case .fight: s.enemies.filter(\.alive).count > 2 && s.telegraphs.contains { !$0.harmless }; default: s.time > 1.5 }
            }
            if k == .strike { sc.finger = CGPoint(x: 104, y: 190) }
            lesson = LessonHUD(step: sc.sim.lesson!.step)
        case "echipament": menuPage = 2
        case "optiuni", "optiuni2", "optiuni3": menuPage = n == "optiuni" ? 4 : n == "optiuni2" ? 5 : 6
        case "erou": menuPage = 1
        case "provocare": menuPage = 3
        case "obiect": page = .item(.melee)
        case "relicva": page = .relic(1)
        case "intarire": page = .improve(view.loadout.melee.id)
        case "continua": var o = Outing(.expeditie, zone: "cisterne", difficulty: "scanteie", threat: 2, seed: 6); _ = o.cleared(); o.choose(0); outing = o
        case "drumuri": var o = Outing(.expeditie, zone: "cisterne", difficulty: "scanteie", threat: 2, seed: 6); _ = o.cleared(); outing = o; screen = .doors
        case "duel", "zi", "adanc", "expeditie": mode = WatchMode(rawValue: n)!
        case "gesturi": page = .gestures
        case "diagnostic": page = .health
        case "amintire": screen = .remind
        case "infrangere": result = ArenaResult(won: false, xp: 31, coins: 12, items: [], relics: [], kills: 7, time: 48, ease: true); screen = .result
        case "rezultat": result = ArenaResult(won: true, xp: 96, coins: 41, items: Array(view.inventory.suffix(2)), relics: [], kills: 19, time: 102); screen = .result
        default: break
        }
    }
}
