import SwiftUI
import UIKit
import VatraAudio
import VatraCore
import VatraVoxel

/// Ce afișează HUD-ul; se publică de câteva ori pe secundă, doar când se schimbă.
struct HUDState: Equatable {
    struct Boss: Equatable { var id: String, name: String, title: String, hp: Double, phase: Int, marks: [Double] = [] }
    var hp = 1.0, maxHP = 100.0, shield = 0.0, essence = 0.0, lives = 3, coins = 0, level = 1, levelProgress = 0.0
    var boss: Boss?, objective = "", prompt: String?, tutorial: String?, dps: Int?
}
struct Toast: Identifiable, Equatable { let id = UUID(); var text: String, color: Color, icon: UIImage?; static func == (a: Toast, b: Toast) -> Bool { a.id == b.id } }
struct MissionResult { var victory: Bool, mission: MissionConfig, xp: Int, coins: Int, items: [Item], relics: [String], kills: Int, time: Double, levels: Int, tutorial = false, left = false, floor = 0, record = false
    var title: String {
        if tutorial { return "You're ready for the road" }
        if mission.kind == .adancul { return floor > 0 ? "You reached floor \(mission.floor)" : left ? "Back to the surface" : "The Deep held you" }
        if !victory { return left ? "Back to the surface" : "The ember went out" }
        return switch mission.kind { case .supravietuire: "Dawn has come"; case .escorta: "The ember reached the hearth"; case .vanatoare: "The hunt is over"; case .labirint: "You found the way"; case .bosi: "The council is silent"; default: "The hearth burns again" }
    }
    var subtitle: String {
        if tutorial { return "The camp awaits: map, blacksmith, merchant." }
        if mission.kind == .adancul { return record ? "New record: \(Say.count(floor, "floor", "floors"))." : "You keep everything you gathered." }
        return victory ? GameData.shared.zone(mission.zone).name + (mission.kind == .drum ? "" : ". " + GameData.shared.mission(mission.kind).name) : "You keep everything you gathered."
    }
}

@MainActor final class Game: ObservableObject {
    enum Screen: Equatable { case title, playing, loading, result }
    enum Panel: String { case inventory, smith, merchant, map, settings, pause, tree, rebirth, codex, stela }

    /// Tipul de misiune arătat în capturile hărții.
    private(set) var demoMap: MissionKind?
    /// Inscripția deschisă acum.
    private(set) var reading: (text: String, signs: [Int]) = ("", [])
    @Published var screen = Screen.title
    @Published var panel: Panel? { didSet { if panel != oldValue { panelChanged(oldValue) } } }
    @Published private(set) var save: SaveGame
    @Published var settings: GameSettings { didSet { if settings != oldValue { settings.store(); applySettings() } } }
    @Published private(set) var hud = HUDState()
    @Published private(set) var toasts: [Toast] = []
    @Published private(set) var banner: (title: String, subtitle: String)?
    @Published private(set) var result: MissionResult?
    @Published private(set) var loading: (title: String, subtitle: String, tip: String, zone: String?) = ("", "", "", nil)
    /// Ceasul de probă: aplicația de ceas, cu o copie a progresului.
    @Published private(set) var lab: WatchGame?
    @Published var rendererError: String?
    /// Cadrele pe secundă, când sunt cerute în Setări.
    @Published var meter: String?
    @Published private(set) var hasSnapshot = false
    private var reborn = false, called = false
    /// Progresul de pe disc e făcut de o versiune mai nouă: jocul merge, dar nu suprascrie nimic.
    let readOnly: Bool

    private(set) var sim: GameSim, composer: SceneComposer
    let sound = SoundPlayer(), haptics = Haptics(), link = PhoneLink(), pad = PadInput()
    weak var controls: ControlsView?
    private let store: SaveStore, disk = DispatchQueue(label: "vatra.salvare", qos: .utility)
    private var hudT = 0.0, saveT = 0.0, dirty = false, finishT = 0.0, startXP = 0, floorKills = 0, deepest = 0, record = false, bannerT = 0.0, titleTime = 0.0, transition = 0
    private var held = Input(), written: SaveGame?, gateTold = false, tideTold = false, fromPause = false, repeatT = 0.0, menuDir = (0, 0)
    private(set) var frozen = false
    let demo: String?
    private(set) var auto: AutoPlay?

    init() {
        let args = ProcessInfo.processInfo.arguments
        func arg(_ n: String) -> String? { args.firstIndex(of: n).flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil } }
        demo = arg("-demo")
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent(demo == nil ? "Vatra" : "VatraDemo")
        store = SaveStore(directory: dir)
        let opened = demo.map { (save: DemoSave.make($0), readOnly: false) } ?? store.open(), s = opened.save
        readOnly = opened.readOnly; save = s; settings = GameSettings.load()
        sim = GameSim(mode: .camp, mission: MissionConfig(zone: "galerii", difficulty: "scanteie", threat: 1, seed: 1), loadout: s.loadout, campChest: s.campChestReady)
        composer = SceneComposer(sim)
        if save.merchant.items.isEmpty { save.refreshMerchant(seed: UInt64.random(in: 1 ... .max)) }
        applySettings()
        link.currentSave = { [weak self] in self?.written }
        link.onEvents = { [weak self] in self?.receive($0) }
        if let demo { startDemo(demo, zone: arg("-zona") ?? "galerii") } else { dirty = true; flush(); link.deaf = arg("-auto") == "renaste"; link.activate(); IconCache.warmUp() }
        hasSnapshot = store.readSnapshot() != nil
        haptics.prepare(); PadMenu.shared.feedback = { [weak self] in self?.haptics.tap() }
        // pornire directă și joc automat, folosite de probele din CI
        if let n = arg("-auto"), demo == nil { if n == "tutorial" { startTutorial() } else { auto = AutoPlay.start(n, self) } }
        for n in [UIApplication.willResignActiveNotification, UIApplication.didEnterBackgroundNotification] {
            NotificationCenter.default.addObserver(forName: n, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.sleep() } }
        }
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { guard let self else { return }; if let l = self.lab { l.wake() } else { self.sound.start(); self.updateMusic() } } }
        sound.start(); updateMusic()
    }

    /// Câte zone au fost terminate măcar o dată: tabăra crește cu fiecare.
    private var campStage: Int { GameData.shared.zones.filter { save.everCleared.contains($0.id) }.count }

    /// Pe titlu privirea se mută spre stânga scenei, ca eroul și vatra să rămână în dreapta textului.
    private static let titleView = F3(-2.7, 0, 0.9)

    // MARK: Cadru
    var paused: Bool { screen != .playing || (panel != nil && sim.mode != .camp) }
    func tick(_ real: Double) {
        let playing = screen == .playing && panel == nil && lab == nil
        controls?.show(playing)
        if lab != nil { held = Input(); if dirty { saveT -= real; if saveT <= 0 { flush() } }; return }
        if UIApplication.shared.isIdleTimerDisabled != (playing && !frozen) { UIApplication.shared.isIdleTimerDisabled = playing && !frozen }
        let dt = min(real, 1.0 / 20)
        if composer.showcase != nil { composer.updateShowcase(dt) }
        if frozen { controls?.refresh(sim, save.loadout, composer); return }
        sound.update(dt)
        composer.cameraOffset = screen == .title ? Self.titleView + F3(Float(cos(titleTime * 0.12)), 0, Float(sin(titleTime * 0.12))) * 0.5 : .zero
        titleTime += dt
        if demo == nil { composer.campStage = campStage }
        composer.framing = sim.mode == .camp ? .zero : SceneComposer.fightFraming
        if playing {
            PadMenu.shared.hide()
            // Apăsările scurte așteaptă următorul pas de simulare, ca să nu se piardă în oprirea de la lovituri.
            held.merge(pad.read(controls))
            if pad.takeMenu() { panel = sim.mode == .camp ? .inventory : .pause }
        } else { held = Input(); controls?.clear(); menuInput(dt) }
        if screen == .loading || composer.showcase != nil || (paused && screen != .title && screen != .result) { if dirty { saveT -= dt; if saveT <= 0 { flush() } }; return }
        if composer.consumeHitStop(dt) { composer.update(dt * 0.12, sim) } else {
            let n = dt > 1.0 / 45 ? 2 : 1
            for k in 0..<n { var i = held; if k > 0 { i.roll = false; i.potion = false; i.relic = nil; i.interact = false }; sim.step(dt / Double(n), i) }
            if let auto, sim.mode != .camp, playing { for _ in 0..<n * AutoPlay.speed where sim.outcome == .running { sim.step(dt / Double(n), auto.input(sim, dt / Double(n))) } }
            held = Input()
            let ev = sim.drainEvents()
            composer.consume(ev, sim)
            if screen != .title { sound.play(ev, hero: sim.hero.pos); haptics.play(ev); ev.forEach(handle) }
            composer.update(dt, sim)
            collect()
        }
        controls?.refresh(sim, save.loadout, composer)
        hudT -= dt; if hudT <= 0 { hudT = 1.0 / 12; refreshHUD() }
        if bannerT > 0 { bannerT -= dt; if bannerT <= 0 { withAnimation(.easeOut(duration: 0.4)) { banner = nil } } }
        if dirty { saveT -= dt; if saveT <= 0 { flush() } }
        if sim.outcome != .running && screen == .playing { finishT += dt; if finishT > (sim.outcome == .victory ? 1.8 : 1.2) { finishMission() } }
    }

    /// Controller în meniuri: direcția mută cadrul, A apasă, B sau Meniu închide.
    private func menuInput(_ dt: Double) {
        let m = pad.menu(), d = abs(m.dx) > abs(m.dy) ? (m.dx > 0.5 ? 1 : m.dx < -0.5 ? -1 : 0, 0) : (0, m.dy > 0.5 ? -1 : m.dy < -0.5 ? 1 : 0)
        repeatT -= dt
        if d != menuDir || repeatT <= 0 {
            if d != (0, 0) { PadMenu.shared.move(d.0, d.1); repeatT = d == menuDir ? 0.14 : 0.36 }
            menuDir = d
        }
        if pad.takeBack() { if panel != nil { close() } } else if pad.takePress() { PadMenu.shared.press() }
    }
    /// Închide meniul; Setările și Inventarul deschise din Pauză se întorc în Pauză.
    func close() { panel = fromPause ? .pause : nil }

    private func handle(_ e: SimEvent) {
        switch e {
        case .interact(let k):
            switch k { case .blacksmith: panel = .smith; case .merchant: panel = .merchant; case .map: panel = .map; case .hearth: sim.collectRemaining(); collect(); panel = save.canRebirth ? .rebirth : .tree; case .stela: if let p = sim.nearby { read(p) }; default: break }
        case .bossIntro(let id): if let b = GameData.shared.boss(id) { show(b.name, b.title); sound.play(.boss) }
        case .bossPhase(let p, _): show("Phase \(p + 1)", "The attacks change")
        case .bossDefeated: updateMusic(boss: false)
        case .chestOpened(let p, _): if sim.mode == .camp { openCampChest(at: p) }
        case .gateOpened: if sim.mode == .mission && !gateTold { gateTold = true; toast("The boss gate has opened", .orange) }
        case .hearthLit(_, let n): if sim.mode == .mission { let t = sim.props.filter { $0.kind == .hearth }.count; toast(n < t ? "Hearth lit: \(n) of \(t)" : "All hearths are burning!", .orange) }
        case .respawn: updateMusic(boss: false); toast("Lives left: \(sim.lives)", .red)
        case .goal(let k, let n): toast("\(sim.mission.kind == .bosi ? "Bosses defeated" : "Elites defeated"): \(k) of \(n)", .orange, IconCache.symbol("craniu"))
        case .nextBoss: toast("The next boss approaches", .red, IconCache.symbol("craniu"))
        case .allyDied: toast("The apprentice has fallen", .red)
        case .tide(let up): if up, !tideTold { tideTold = true; toast("The water rises! Get to the middle of the room", .cyan) }
        case .wave(let n): if sim.mission.kind == .supravietuire, n == 1 { show("The Siege", "Hold out until dawn") }
        case .noArrows: toast("You are out of arrows", .gray)
        default: break
        }
    }
    private func read(_ p: Prop) { reading = sim.inscription(p); panel = .stela }
    /// Zona ascunsă: dificultatea și amenințarea se potrivesc singure cu puterea ta.
    func enterHidden() {
        let d = GameData.shared, z = d.secrets.zone; guard save.hiddenZoneOpen else { return }
        let all = d.difficulties.filter { save.isUnlocked(zone: z, difficulty: $0.id) }.flatMap { x in (1...6).map { MissionConfig(zone: z, difficulty: x.id, threat: $0, seed: UInt64.random(in: 1 ... .max), rebirth: save.rebirths) } }
        startMission(all.filter { $0.power() <= save.loadout.power + 1 }.max { $0.power() < $1.power() } ?? all[0])
    }
    private func collect() {
        let r = sim.drainRewards()
        guard !r.isEmpty, demo == nil, sim.mode != .tutorial || !save.tutorialDone else { return } // tutorialul reluat nu dă iar prada
        let before = save.level
        for x in r {
            let known: Bool = { if case .relic(let id) = x { return save.relics.contains(id) }; return false }()
            save.apply(x)
            switch x {
            case .item(let i): toast(i.name(), i.rarity.color, IconCache.item(i))
            case .relic(let id): if let d = GameData.shared.relic(id) { toast(known ? "\(d.name): already yours, you get coins" : "New relic: \(d.name)", .cyan, IconCache.relic(id)); if !known { sim.ownedRelics.insert(id) } }
            case .combo(let id): if let c = GameData.shared.combos.first(where: { $0.id == id }) { show("Combo: \(c.name)", c.desc) }
            case .secret(let id): if let d = GameData.shared.item(id) { show("Secret discovered", d.name) }
            default: break
            }
        }
        if save.level > before { levelUp(save.level - before) }
        touch()
    }
    private func levelUp(_ n: Int) { sound.play(.levelUp); composer.celebrate(sim); show("Level \(save.level)", "You have \(Say.count(n * GameData.shared.progression.runePointsPerLevel, "new rune point", "new rune points"))") }
    private func refreshHUD() {
        var h = HUDState()
        let s = sim, d = GameData.shared
        h.hp = max(0, s.hero.hp); h.maxHP = s.stats.maxHP; h.shield = s.hero.shield; h.essence = s.hero.essence / d.progression.hero.essenceMax; h.lives = s.lives; h.coins = save.coins
        let l = Formula.level(xp: save.xp); h.level = l.level; h.levelProgress = Double(l.into) / Double(max(1, l.need))
        if s.bossActive, let id = s.bossID, let b = s.enemies.first(where: { $0.id == id }), let def = b.boss { h.boss = .init(id: def.id, name: def.name, title: def.title, hp: (b.hp / b.maxHP * 200).rounded() / 200, phase: b.phase, marks: def.phases.dropFirst().map(\.below)) }
        switch s.mode {
        case .mission:
            let exit = s.props.contains { $0.kind == .exit }
            if let o = s.objective {
                let count = o.time.map { ": \(Int($0) / 60):" + String(format: "%02d", Int($0) % 60) } ?? (s.mission.kind == .escorta && !exit ? ", health \(o.count)%" : o.total > 1 ? ": \(o.count) of \(o.total)" : "")
                h.objective = (s.mission.kind == .adancul ? "Floor \(s.mission.floor). " : "") + (s.hearthGuarded && !exit ? "Defeat the hearth's guards" : o.text + count)
            }
        case .tutorial: h.tutorial = s.tutorial.text
        case .camp: if s.dummyTime > 0.5 { h.dps = Int(s.dummyDamage / max(1, s.dummyTime)) }
        case .arena, .lesson: break
        }
        if let n = s.nearby { h.prompt = switch n.kind { case .blacksmith: "Blacksmith"; case .merchant: "Merchant"; case .map: "Map"; case .hearth: "Hearth"; case .stela: "Read"; case .exit: s.mission.kind == .adancul ? "Descend to floor \(s.mission.floor + 1)" : "Leave to the surface"; default: nil } }
        controls?.prompt = h.prompt
        if h != hud { hud = h }
    }

    // MARK: Mesaje
    func toast(_ t: String, _ c: Color, _ i: UIImage? = nil) {
        let x = Toast(text: t, color: c, icon: i)
        withAnimation(.spring(duration: 0.3)) { toasts.append(x); if toasts.count > 4 { toasts.removeFirst() } }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { withAnimation(.easeIn(duration: 0.3)) { self.toasts.removeAll { $0.id == x.id } } }
    }
    private func show(_ t: String, _ s: String) { withAnimation(.spring(duration: 0.4)) { banner = (t, s) }; bannerT = 2.6 }

    // MARK: Navigare
    func play() {
        sound.play(.tap); haptics.tap()
        if save.tutorialDone { enterCamp() } else { startTutorial() }
    }
    func openWatchLab(fresh: Bool = false, demo: String? = nil) {
        lab?.shutDown()
        if fresh { UserDefaults(suiteName: WatchGame.labStore)?.removePersistentDomain(forName: WatchGame.labStore) }
        sound.stop(); lab = WatchGame(sandbox: save, demo: demo); UIApplication.shared.isIdleTimerDisabled = true
    }
    func closeWatchLab() { lab?.shutDown(); lab = nil; UIApplication.shared.isIdleTimerDisabled = false; sound.start(); updateMusic() }
    func startTutorial() { go(.tutorial, MissionConfig(zone: "galerii", difficulty: "scanteie", threat: 1, seed: 7), "First Steps", "Less than a minute") }
    func skipTutorial() { panel = nil; edit { $0.tutorialDone = true }; enterCamp() }
    func startMission(_ m: MissionConfig) {
        let d = GameData.shared, z = d.zone(m.zone), hard = "\(d.difficulty(m.difficulty).name), threat \(m.threat)"
        if m.kind == .adancul { go(.mission, m, "Floor \(m.floor)", "\(z.name). \(m.isBossFloor ? "A boss waits here" : "The Endless Deep")") }
        else { go(.mission, m, z.name, (m.kind == .drum ? "" : d.mission(m.kind).name + ". ") + hard + (m.risks.isEmpty ? "" : ", \(Say.count(m.risks.count, "risk", "risks"))")) }
    }
    /// Etajul următor din Adânc: eroul păstrează viața, esența și săgețile pe care le are.
    private func descend() {
        let done = sim.mission.floor, last = sim
        sound.play(.hearth); go(.mission, MissionConfig.depth(done + 1, seed: last.mission.seed, rebirth: last.mission.rebirth), "Floor \(done + 1)", (done + 1) % Int(GameData.shared.mission(.adancul).every ?? 10) == 0 ? "A boss waits here" : GameData.shared.zone(MissionConfig.depth(done + 1, seed: 1).zone).name, after: last)
    }
    func enterCamp() { go(.camp, sim.mission, "The Camp", "The fire is still burning") }
    private static let tips = ["The third hit of a combo is the strongest.", "Cracked walls hide secret rooms.", "The steles of the depths tell the truth, but in riddles.", "Recycling an item gives back all its rune points.", "Rolling passes through attacks if you start it in time.", "A full red circle means the blow is landing now.", "Essence comes from defeated enemies and powers strong relics.", "A lit hearth heals you and becomes your return point.", "On the watch you play short arenas. Everything you win arrives here too.", "Risks chosen on the map bring you better loot.", "An intact seal protects everyone around it. Break it first.", "Near a light, the heartbeat cannot touch you.", "Honey holds you in place, but rolling sets you free.", "In the Deep, after each boss you can start from there."]
    private func go(_ mode: SimMode, _ m: MissionConfig, _ title: String, _ sub: String, after last: GameSim? = nil) {
        if screen == .playing { sim.collectRemaining(); collect() } // prada rămasă pe jos vine cu tine
        flush(); transition += 1
        let token = transition, l = save.loadout, chest = save.campChestReady, owned = Set(save.relics), combos = save.combos, secrets = save.secrets, q = settings
        loading = (title, sub, Self.tips.randomElement()!, mode == .mission ? m.zone : nil)
        withAnimation(.easeOut(duration: 0.2)) { screen = .loading; panel = nil; banner = nil; result = nil }
        struct Box: @unchecked Sendable { let s: GameSim, c: SceneComposer }
        struct Last: @unchecked Sendable { let s: GameSim? }
        let old = Last(s: last), started = startXP
        Task.detached(priority: .userInitiated) {
            let t0 = Date()
            let s = old.s?.descend() ?? GameSim(mode: mode, mission: m, loadout: l, campChest: chest); s.ownedRelics = owned; s.knownCombos = combos; s.knownSecrets = secrets
            let b = Box(s: s, c: SceneComposer(s))
            let left = (mode == .camp ? 0.5 : 1.3) - Date().timeIntervalSince(t0)
            if left > 0 { try? await Task.sleep(nanoseconds: UInt64(left * 1e9)) }
            await MainActor.run {
                guard token == self.transition else { return }
                self.sim = b.s; self.composer = b.c; self.finishT = 0; self.gateTold = false; self.held = Input(); self.startXP = old.s == nil ? self.save.level : started; self.tideTold = false
                self.apply(q); self.hud = HUDState(); self.refreshHUD(); self.updateMusic()
                withAnimation(.easeIn(duration: 0.35)) { self.screen = .playing }
                if mode == .mission { self.show(title, sub) }
                if self.reborn, mode == .camp { self.reborn = false; self.composer.celebrate(b.s); self.show("Life \(self.save.rebirths + 1)", "The ember burns once more") }
                else if mode == .camp, self.save.canRebirth, !self.called { self.called = true; self.toast("The hearth calls you: you can be reborn", .orange, IconCache.symbol("cenusa")) }
            }
        }
    }
    func abandon() { panel = nil; sim.abandon(); collect(); finishMission(left: true) }
    private func finishMission(left: Bool = false) {
        collect()
        if sim.mode == .mission, sim.mission.kind == .adancul, sim.outcome == .victory {
            let n = sim.mission.floor, k = sim.kills - floorKills; floorKills = sim.kills
            record = record || n > save.depthRecord; deepest = n
            edit { $0.floorCleared(n); $0.kills += k }; descend(); return
        }
        let win = sim.outcome == .victory, tut = sim.mode == .tutorial
        if tut { edit { $0.tutorialDone = true } }
        else if win { let seed = UInt64.random(in: 1 ... .max), m = sim.mission; edit { $0.missionCompleted(m, seed: seed); $0.kills += sim.kills } }
        else if sim.mission.kind == .adancul, deepest > 0 { let seed = UInt64.random(in: 1 ... .max); var m = sim.mission; m.floor = deepest; edit { $0.missionCompleted(m, seed: seed); $0.kills += sim.kills - floorKills }; sound.play(record ? .levelUp : .defeat) }
        else if !left { sound.play(.defeat) }
        let e = sim.earned
        result = MissionResult(victory: win, mission: sim.mission, xp: e.xp, coins: e.coins, items: e.items, relics: e.relics, kills: sim.kills, time: sim.earlier + sim.time, levels: save.level - startXP, tutorial: tut, left: left, floor: deepest, record: record)
        deepest = 0; record = false; floorKills = 0
        sound.play(.tabara); flush()
        withAnimation(.easeOut(duration: 0.35)) { screen = .result; panel = nil }
    }
    /// Aceeași misiune, cu altă hartă; în Adânc se reia de la ultimul etaj de pornire atins.
    func again(_ m: MissionConfig) {
        var q = m; q.seed = UInt64.random(in: 1 ... .max)
        if m.kind == .adancul { q = MissionConfig.depth(save.depthStarts.last { $0 <= m.floor } ?? 1, seed: q.seed, rebirth: save.rebirths) }
        startMission(q)
    }
    private func openCampChest(at p: Vec2) {
        guard save.campChestReady else { return }
        let i = save.campChest(seed: UInt64.random(in: 1 ... .max))
        edit { $0.apply(Reward.item(i)); $0.campChestOpened() }
        toast("Hidden chest: \(i.name())", i.rarity.color, IconCache.item(i)); sound.play(i.rarity >= .unic ? .itemUnique : .itemRare)
    }
    /// Scena 3D din spatele meniului deschis; `item` = obiectul arătat mare.
    func present(_ item: Item?) {
        let kind: Showcase.Kind? = switch panel { case .inventory: .hero; case .smith: .smith; case .merchant: .merchant; default: nil }
        guard let kind, screen != .result else { composer.showcase = nil; return }
        var s = Showcase(kind: kind, loadout: save.loadout, item: kind == .hero ? nil : item)
        if let old = composer.showcase, old.kind == kind { s.angle = kind == .hero || old.item?.id == item?.id ? old.angle : 0 }
        // centrul coloanei din stânga, măsurat pe tot ecranul
        let w = max(UIScreen.main.bounds.width, UIScreen.main.bounds.height), wide = w >= 740
        s.center = Float(((wide ? 62 : 12) + Self.stageWidth(kind) / 2) / w * 2 - 1); s.zoom = Float(Self.stageWidth(kind) / (kind == .hero ? 250 : 318)); composer.showcase = s
    }
    static func stageWidth(_ k: Showcase.Kind) -> CGFloat { let wide = max(UIScreen.main.bounds.width, UIScreen.main.bounds.height) >= 740; return k == .hero ? (wide ? 250 : 180) : (wide ? 270 : 190) }
    func turn(_ d: CGFloat) { composer.showcase?.angle += Float(d) * 0.012 }
    /// Întărirea unui obiect: bani, sunet și trei lovituri de ciocan.
    func forge(_ id: String) { edit { $0.upgrade(id) }; sound.play(.upgrade); haptics.tap(); composer.startForging(); present(save.item(id)) }
    /// Renașterea: întâi copia de siguranță, verificată, apoi schimbarea. Fără copie nu se întâmplă nimic.
    func rebirth(keep: [String]) -> Bool {
        guard save.canRebirth, !readOnly else { return false }
        do { try store.snapshot(save) } catch { NSLog("VATRA copie: %@", "\(error)"); return false }
        var s = save
        guard s.rebirth(keep: keep, seed: UInt64.random(in: 1 ... .max)) else { return false }
        save = s; touch(); hasSnapshot = true; called = false
        sound.play(.hearth); haptics.play([.missionComplete]); reborn = true
        enterCamp()
        return true
    }
    /// Copia făcută înaintea ultimei renașteri.
    func restoreSnapshot() {
        sim.collectRemaining(); collect()
        guard let s = store.restoreSnapshot(over: save), !readOnly else { sound.play(.denied); return }
        save = s; touch(); panel = nil; enterCamp()
    }
    private func panelChanged(_ old: Panel?) {
        present(nil)
        sound.play(panel == nil ? .back : .tap)
        fromPause = panel != nil && panel != .pause && (old == .pause || fromPause)
        if panel == nil, old != nil, sim.mode == .camp { sim.ownedRelics = Set(save.relics); flush() }
    }
    private func updateMusic(boss: Bool? = nil) {
        if boss ?? sim.bossActive { sound.play(.boss); return }
        sound.play(sim.mode == .camp || sim.mode == .tutorial ? .tabara : Track(rawValue: sim.mission.zone) ?? .tabara)
    }

    // MARK: Progres
    /// Orice modificare a progresului trece pe aici: se salvează și ajunge la ceas.
    func edit(_ f: (inout SaveGame) -> Void) {
        f(&save); touch(); saveT = min(saveT, 0.4)
        if sim.mode == .camp || sim.mode == .mission { sim.equip(save.loadout) }
    }
    private func touch() { if !dirty { dirty = true; saveT = 4 } }
    func flush() {
        guard dirty, demo == nil, !readOnly else { return }
        dirty = false; save.revision += 1
        let s = save, st = store
        disk.async {
            // Ceasul află noua stare abia după ce e sigură pe disc; altfel ar șterge evenimente pe care telefonul le poate pierde.
            do { try st.write(s); DispatchQueue.main.async { self.written = s; self.link.push(s) } }
            catch { NSLog("VATRA salvare: %@", "\(error)"); DispatchQueue.main.async { self.dirty = true; self.saveT = 5 } }
        }
    }
    private func receive(_ e: [SyncEvent]) {
        guard !readOnly else { return }
        let before = save
        let n = save.apply(batch: e)
        if n > 0 {
            dirty = true; flush(); if sim.mode == .camp || sim.mode == .mission { sim.equip(save.loadout) }
            let c = save.coins - before.coins, k = save.inventory.count - before.inventory.count
            toast("From the watch: \(c >= 0 ? "+" : "−")\(Say.count(abs(c), "coin", "coins"))" + (k > 0 ? ", \(Say.count(k, "item", "items"))" : ""), .green)
            if save.level > before.level { levelUp(save.level - before.level) }
        } else if let w = written { link.push(w) } // confirmare repetată pentru evenimente deja aplicate
    }
    private func sleep() {
        lab?.sleep()
        if screen == .playing && sim.mode != .camp && panel == nil && demo == nil { panel = .pause }
        let app = UIApplication.shared, task = app.beginBackgroundTask()
        flush(); disk.sync {}; sound.stop()
        DispatchQueue.main.async { app.endBackgroundTask(task) } // după trimiterea către ceas
    }
    private func applySettings() { apply(settings) }
    private func apply(_ s: GameSettings) {
        composer.quality = s.level; composer.reduceEffects = s.reduceEffects; composer.shakeScale = Float(s.shake); composer.showNumbers = s.numbers
        sound.effects = Float(s.sound); sound.music = Float(s.music); haptics.enabled = s.haptics
    }

    // MARK: Scene pentru capturi
    private func startDemo(_ name: String, zone: String) {
        settings.quality = UserDefaults.standard.object(forKey: "calitate") == nil ? 3 : UserDefaults.standard.integer(forKey: "calitate") // -calitate 0…3
        let world = name == "arbore" || name.hasPrefix("renastere") ? "tabara" : name == "pauza" ? "lupta" : ["stela", "pietre", "lupta", "viata", "boss", "cufar", "nivel", "vatra", "vindecare", "mecanica"].contains(name) || name.hasPrefix("misiune-") || name.hasPrefix("efect-") || name.hasPrefix("relicva-") ? name : "tabara"
        let (s, c) = Demo.scene(world, zone: zone)
        sim = s; composer = c; composer.quality = settings.level
        screen = name == "titlu" ? .title : .playing
        if screen == .title { composer.cameraOffset = Self.titleView; for _ in 0..<90 { composer.update(1.0 / 60, sim) } }
        frozen = name != "liber"
        refreshHUD()
        switch name {
        case "inventar", "mitic", "rune": panel = .inventory
        case "fierar": panel = .smith
        case "negustor": panel = .merchant
        case "harta": panel = .map
        case "misiuni": demoMap = .vanatoare; panel = .map
        case "adanc": demoMap = .adancul; panel = .map
        case "rezultat-adanc": result = MissionResult(victory: false, mission: MissionConfig.depth(24, seed: 1), xp: 2140, coins: 960, items: Array(save.inventory.suffix(6)), relics: [], kills: 171, time: 1310, levels: 2, floor: 23, record: true); screen = .result
        case "setari": panel = .settings
        case let n where n.hasPrefix("ceas-"): openWatchLab(demo: String(n.dropFirst(5)))
        case "codex", "codex-secrete": panel = .codex
        case "stela": if let p = s.props.first(where: { $0.kind == .stela && $0.tag < 100 }) { read(p) }
        case "arbore": panel = .tree
        case "renastere", "renastere-sigur": panel = .rebirth
        case "pauza": panel = .pause
        case "rezultat": result = MissionResult(victory: true, mission: s.mission, xp: 640, coins: 212, items: Array(save.inventory.suffix(4)), relics: ["toiag"], kills: 58, time: 402, levels: 1); screen = .result
        default: break
        }
    }
}
