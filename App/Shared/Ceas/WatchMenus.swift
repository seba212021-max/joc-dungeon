import SwiftUI
import VatraCore
import VatraVoxel

/// Meniul ceasului: pagini întregi, câte o decizie pe fiecare. Coroana sau o glisare trece la următoarea.
struct MenuView: View {
    @EnvironmentObject var game: WatchGame
    private static let first = 4 // paginile dinaintea opțiunilor
    var body: some View {
        GeometryReader { g in
            let n = max(3, Int((g.size.height + 5) / 51)), pages = Self.first + (OptionRow.allCases.count + n - 1) / n, k = min(game.menuPage, pages - 1)
            Pager(index: $game.menuPage, count: pages) {
                switch k {
                case 0: FightPage()
                case 1: HeroPage()
                case 2: GearPage()
                case 3: ChallengePage()
                default: OptionsPage(rows: Array(OptionRow.allCases.dropFirst((k - Self.first) * n).prefix(n)))
                }
            }.onAppear { game.insets = g.safeAreaInsets }
        }.background(WatchBackdrop())
    }
}

/// Răsfoire pe verticală, cu semne la marginea dinspre coroană.
struct Pager<C: View>: View {
    @EnvironmentObject var game: WatchGame
    @Binding var index: Int
    let count: Int
    @ViewBuilder let content: () -> C
    @State private var down = true
    @State private var notch = 0
    var body: some View {
        let k = min(index, count - 1)
        content().padding(.bottom, -8).padding(.leading, 7).padding(.trailing, 12).frame(maxWidth: .infinity, maxHeight: .infinity).foregroundStyle(.white)
            .id(k).transition(.asymmetric(insertion: .move(edge: down ? .bottom : .top).combined(with: .opacity), removal: .opacity))
            .background(CrownCatcher(buzz: false) { turn($0) })
            .overlay(alignment: .trailing) { VStack(spacing: 5) { ForEach(0..<count, id: \.self) { n in Rectangle().fill(n == k ? Color.gold : .white.opacity(0.35)).frame(width: n == k ? 6 : 4, height: n == k ? 6 : 4).rotationEffect(.degrees(45)) } }.padding(.trailing, 2).accessibilityHidden(true) }
            .contentShape(Rectangle())
            .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { v in let y = v.translation.height; if abs(y) > abs(v.translation.width) * 1.3 { go(y < 0 ? 1 : -1) } })
            .accessibilityAdjustableAction { go($0 == .increment ? 1 : -1) }
    }
    /// Două crestături = o pagină, ca o atingere din greșeală a coroanei să nu schimbe nimic.
    private func turn(_ d: Int) { notch += d; if abs(notch) >= 2 { go(notch > 0 ? 1 : -1); notch = 0 } }
    private func go(_ d: Int) { let n = min(count - 1, max(0, min(index, count - 1) + d)); guard n != index else { return }; down = d > 0; withAnimation(.easeOut(duration: 0.2)) { index = n }; game.play(.tick) }
}

/// Rând cu săgeți la capete: valoarea stă la mijloc.
struct ArrowRow<L: View>: View {
    let what: String, height: CGFloat, enabled: Bool, step: (Int) -> Void
    @ViewBuilder let label: () -> L
    var body: some View {
        HStack(spacing: 0) { if enabled { arrow("stanga", -1, "Înapoi") }; label().frame(maxWidth: .infinity); if enabled { arrow("dreapta", 1, "Înainte") } }
            .frame(height: height).background(ArtFrame(.plate))
    }
    private func arrow(_ s: String, _ d: Int, _ l: String) -> some View { Button { step(d) } label: { Symbol(s, 19).frame(width: 44, height: height).contentShape(Rectangle()) }.buttonStyle(CellButton()).accessibilityLabel("\(l), \(what)") }
}
extension View {
    /// Butonul cel mare al paginii.
    func wide(_ h: CGFloat) -> some View { frame(maxWidth: .infinity, minHeight: h) }
}

// MARK: Luptă
private struct FightPage: View {
    @EnvironmentObject var game: WatchGame
    /// Prima atingere pe X întreabă, a doua renunță.
    @State private var sure = false
    var body: some View {
        GeometryReader { g in
            let h = g.size.height, big = max(48, min(64, h * 0.3))
            VStack(spacing: 6) {
                if let o = game.outing {
                    Spacer(minLength: 0)
                    ModeIcon(mode: o.mode, zone: o.mission.zone, size: min(64, h * 0.28)); Text(o.mode.name).font(.carved(17)).foregroundStyle(Color.gold).lineLimit(1).minimumScaleFactor(0.71)
                    Text(sure ? "Renunți? Prada rămâne" : place(o)).font(.chunky(13)).foregroundStyle(sure ? Color.gold : .white.opacity(0.85)).lineLimit(1).minimumScaleFactor(0.93)
                    Spacer(minLength: 0)
                    HStack(spacing: 5) {
                        Button { if sure { sure = false; game.forget() } else { sure = true; game.play(.tick) } } label: { Symbol(sure ? "bifa" : "inchide", 20).frame(width: 46, height: big) }.buttonStyle(WatchButton()).accessibilityLabel(sure ? "Da, renunță" : "Renunță la ieșire")
                        Button { if sure { sure = false } else { game.startArena() } } label: { Text(sure ? "Rămân" : "Continuă").font(.chunky(19, .black)).lineLimit(1).minimumScaleFactor(0.7).wide(big) }.buttonStyle(WatchButton(kind: .primary, down: .primaryDown))
                    }
                } else {
                    let open = game.view.isUnlocked(game.mode), left = game.view.winsLeft(game.mode)
                    // un nume pe două rânduri lasă mai puțin loc iconiței
                    let thin: Bool = g.size.width < 172, long: Bool = game.mode.name.count > (thin ? 10 : 13), icon: CGFloat = long ? min(46, h * (thin ? 0.17 : 0.2)) : min(62, h * 0.27)
                    ArrowRow(what: "modul", height: max(70, h - big - 38), enabled: game.modes.count > 1, step: { game.nextMode($0) }) {
                        VStack(spacing: 3) {
                            ModeIcon(mode: game.mode, zone: game.zone, size: icon).saturation(open ? 1 : 0).opacity(open ? 1 : 0.55)
                            Text(game.mode.name).font(.carved(16)).foregroundStyle(Color.gold).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.75)
                        }
                    }
                    Text(open ? about : "Cere \(Ro.count(left, "victorie", "victorii"))").font(.chunky(13)).foregroundStyle(.white.opacity(0.85)).lineLimit(1).minimumScaleFactor(0.93).frame(height: 18)
                    Button { game.startArena() } label: { HStack(spacing: 6) { Symbol(open ? "sabie" : "lacat", 24); Text(open ? "Luptă" : "Încuiat").font(.chunky(20, .black)) }.wide(big) }.buttonStyle(WatchButton(kind: open ? .primary : .stone, down: open ? .primaryDown : .stoneDown)).disabled(!open)
                }
            }
        }
    }
    private func place(_ o: Outing) -> String { switch o.mode { case .adanc: "Etajul \(o.floor)"; case .expeditie: "Camera \(o.room + 1) din \(o.rooms)"; default: GameData.shared.zone(o.zone).name } }
    private var about: String {
        let z = GameData.shared.zone(game.zone)
        switch game.mode {
        case .arena, .expeditie: return z.name
        case .duel: return GameData.shared.boss(z.boss)?.name ?? z.name
        case .zi: return game.dailyDone ? "Câștigată azi" : GameData.shared.zone(game.daily.zone).name
        case .adanc: return "De la etajul \(game.startFloor)"
        }
    }
}
/// Semnul modului; duelul arată chiar bossul.
struct ModeIcon: View {
    let mode: WatchMode, zone: String, size: CGFloat
    var body: some View {
        if mode == .duel { Image(uiImage: IconCache.boss(GameData.shared.zone(zone).boss)).resizable().scaledToFit().frame(width: size, height: size).accessibilityHidden(true) }
        else { Symbol(["arena": "sabie", "expeditie": "harta", "zi": "stea", "adanc": "craniu"][mode.rawValue] ?? "sabie", size) }
    }
}

// MARK: Erou
private struct HeroPage: View {
    @EnvironmentObject var game: WatchGame
    var body: some View {
        let s = game.view
        GeometryReader { g in
            VStack(spacing: 5) {
                HStack(spacing: 7) {
                    Image(uiImage: IconCache.small(s.loadout)).resizable().scaledToFit().padding(4).frame(width: min(78, g.size.height * 0.38), height: min(78, g.size.height * 0.38)).background(ArtFrame(.unique))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Nivel \(s.level)").font(.carved(18)).foregroundStyle(Color.gold)
                        HStack(spacing: 3) { Symbol("sabie", 18); Text("\(Int(s.loadout.power.rounded()))").font(.chunky(15)) }.accessibilityElement(children: .ignore).accessibilityLabel("Putere \(Int(s.loadout.power.rounded()))")
                        CoinLabel(s.coins, size: 15)
                    }.lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                }
                if let t = rebirth(s) { HStack(spacing: 5) { Symbol("cenusa", 17); Text(t).font(.chunky(13)).lineLimit(2).minimumScaleFactor(0.93) }.foregroundStyle(Color.gold) }
                Spacer(minLength: 0)
                if let i = game.lastChest { HStack(spacing: 6) { ItemCell(item: i, size: 40); Text(i.name()).font(.chunky(13)).foregroundStyle(i.rarity.color).lineLimit(2).minimumScaleFactor(0.93); Spacer(minLength: 0) } }
                Button { game.buyChest() } label: { HStack(spacing: 6) { Symbol("moneda", 20); Text("Cufăr").font(.chunky(16)); Spacer(minLength: 0); CoinLabel(game.chestPrice, size: 14) }.padding(.horizontal, 11).wide(46) }.buttonStyle(WatchButton()).disabled(s.coins < game.chestPrice).opacity(s.coins < game.chestPrice ? 0.55 : 1)
                HStack(spacing: 4) { Symbol(game.unsent == 0 ? "bifa" : "ceas", 14); Text(game.unsent == 0 ? "La fel ca pe telefon" : "Așteaptă telefonul: \(game.unsent)").font(.chunky(12, .medium)) }.foregroundStyle(.white.opacity(0.75)).lineLimit(1)
            }
        }
    }
    /// Renașterea se vede aici, dar se confirmă doar pe telefon.
    private func rebirth(_ s: SaveGame) -> String? { s.canRebirth ? "Renașterea te așteaptă pe telefon" : s.rebirths > 0 ? "Viața \(s.rebirths + 1)" : nil }
}

// MARK: Echipament
private struct GearPage: View {
    @EnvironmentObject var game: WatchGame
    var body: some View {
        let s = game.view, better = s.better
        GeometryReader { g in
            let cell = min(58, (g.size.width - 10) / 3, (g.size.height - 62) / 2)
            VStack(spacing: 5) {
                HStack(spacing: 5) { ForEach(Slot.allCases, id: \.self) { x in Button { game.page = .item(x) } label: { ItemCell(item: s.equippedItem(x), size: cell, fresh: false) }.buttonStyle(CellButton()) } }
                HStack(spacing: 5) { ForEach(0..<3, id: \.self) { k in Button { game.page = .relic(k) } label: { RelicCell(id: s.loadout.relics[k], size: cell) }.buttonStyle(CellButton()).accessibilityLabel("Relicva \(k + 1): " + (s.loadout.relics[k].flatMap { GameData.shared.relic($0)?.name } ?? "loc gol")) } }
                Spacer(minLength: 0)
                if better.isEmpty { HStack(spacing: 5) { Symbol("bifa", 18); Text("Porți ce ai mai bun").font(.chunky(14)) }.foregroundStyle(Color.leaf).wide(46) }
                else { Button { game.equip(better) } label: { Text("Echipează ce e mai bun").font(.chunky(15)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8).padding(.horizontal, 6).wide(48) }.buttonStyle(WatchButton(kind: .primary, down: .primaryDown)) }
            }
        }
    }
}
/// Un obiect mare pe ecran: comparație cu săgeți, o atingere ca să îl echipezi.
struct ItemPage: View {
    @EnvironmentObject var game: WatchGame
    let slot: Slot
    @State private var k = 0
    private var list: [Item] { game.view.inventory.filter { $0.definition().slot == slot }.sorted { ($0.power, $0.rarity, $1.id) > ($1.power, $1.rarity, $0.id) } }
    var body: some View {
        let s = game.view, l = list, on = s.equippedItem(slot)
        Browser(count: l.count, k: $k) { h in
            if l.indices.contains(k) { let i = l[k]
                ItemCell(item: i, size: h, equipped: i.id == on.id, fresh: false)
            }
        } text: {
            if l.indices.contains(k) { let i = l[k]
                Text(i.name()).font(.chunky(15)).foregroundStyle(i.rarity.color).lineLimit(1).minimumScaleFactor(0.8)
                if let x = StatLine.compare(i, from: s.loadout, to: s.loadout.replacing(i)).first {
                    let up = x.new > x.old + 0.04, down = x.new < x.old - 0.04
                    HStack(spacing: 4) { Text("\(x.name) \(Int(x.new.rounded()))"); if up || down { Symbol(up ? "sus" : "jos", 15); Text("\(Int(abs(x.new - x.old).rounded()))").foregroundStyle(up ? Color.leaf : .blood) } }.font(.chunky(14)).monospacedDigit()
                }
            }
        } buttons: {
            if l.indices.contains(k) { let i = l[k]
                if i.id == on.id { HStack(spacing: 4) { Symbol("bifa", 18); Text("Echipat").font(.chunky(15)).foregroundStyle(Color.leaf) }.wide(46) }
                else { Button { game.equip(i) } label: { Text("Echipează").font(.chunky(16)).lineLimit(1).minimumScaleFactor(0.75).wide(46) }.buttonStyle(WatchButton(kind: .primary, down: .primaryDown)) }
                Button { game.page = .improve(i.id) } label: { Symbol("putere", 24).frame(width: 50, height: 46) }.buttonStyle(WatchButton()).accessibilityLabel("Întărește și rune")
            }
        }.onAppear { k = l.firstIndex { $0.id == on.id } ?? 0 }
    }
}
struct RelicPage: View {
    @EnvironmentObject var game: WatchGame
    let slot: Int
    @State private var k = 0
    var body: some View {
        let s = game.view, l = GameData.shared.relics.filter { s.relics.contains($0.id) }, on = s.loadout.relics[slot]
        Browser(count: l.count, k: $k, lines: 3) { h in if l.indices.contains(k) { RelicCell(id: l[k].id, size: h, badge: s.loadout.relics.firstIndex(of: l[k].id).map { "\($0 + 1)" }) } } text: {
            if l.indices.contains(k) {
                Text(l[k].name).font(.chunky(15)).foregroundStyle(Color.gold).lineLimit(1).minimumScaleFactor(0.8)
                Text(l[k].desc).font(.chunky(12, .medium)).multilineTextAlignment(.center).lineLimit(3)
            }
        } buttons: {
            if l.indices.contains(k) {
                if on == l[k].id { Button { game.setRelic(nil, slot: slot) } label: { Text("Scoate").font(.chunky(16)).wide(46) }.buttonStyle(WatchButton()) }
                else { Button { game.setRelic(l[k].id, slot: slot) } label: { Text("Pune pe locul \(slot + 1)").font(.chunky(15)).lineLimit(1).minimumScaleFactor(0.8).wide(46) }.buttonStyle(WatchButton(kind: .primary, down: .primaryDown)) }
            }
        }.onAppear { k = l.firstIndex { $0.id == on } ?? 0 }
    }
}
/// Întărire, apoi câte o pagină pentru fiecare loc de rună.
struct ImprovePage: View {
    @EnvironmentObject var game: WatchGame
    let id: String
    @State private var k = 0
    private struct Choice { var slot: Int, rune: RuneDef }
    var body: some View {
        let s = game.view
        if let i = s.item(id) {
            let runes = i.slots.enumerated().flatMap { n, x in (x.tier > 0 ? x.chosen.map { [$0] } ?? [] : x.options).compactMap { GameData.shared.rune($0) }.map { Choice(slot: n, rune: $0) } }
            Browser(count: runes.count + 1, k: $k, lines: 3) { h in
                if k == 0 { ItemCell(item: i, size: h, fresh: false) } else if runes.indices.contains(k - 1) { Image(uiImage: IconCache.rune(runes[k - 1].rune.id)).resizable().scaledToFit().frame(width: h, height: h) }
            } text: {
                if k == 0 {
                    Text("Putere \(i.power)").font(.chunky(16)).foregroundStyle(Color.gold)
                    if let x = StatLine.compare(i, from: s.loadout.replacing(i), to: s.loadout.replacing(stronger(i))).first { HStack(spacing: 4) { Text(x.name); Symbol("sus", 15); Text("\(Int((x.new - x.old).rounded(.up)))").foregroundStyle(Color.leaf) }.font(.chunky(14)) }
                } else if runes.indices.contains(k - 1) { let c = runes[k - 1], t = i.slots[c.slot].tier
                    HStack(spacing: 4) { Text(c.rune.name).foregroundStyle(Color.gold); ForEach(0..<i.tierCap(c.rune), id: \.self) { n in Rectangle().fill(n < t ? Color.ember : .white.opacity(0.25)).frame(width: 7, height: 7).rotationEffect(.degrees(45)) } }.font(.chunky(15)).lineLimit(1).minimumScaleFactor(0.8)
                    Text(c.rune.text(tier: min(t + 1, i.tierCap(c.rune)))).font(.chunky(12, .medium)).multilineTextAlignment(.center).lineLimit(3)
                }
            } buttons: {
                if k == 0 {
                    if i.power >= s.upgradeCap { Text("La limita vieții acesteia").font(.chunky(13)).multilineTextAlignment(.center).foregroundStyle(.white.opacity(0.8)).wide(46) }
                    else { let ok = s.canUpgrade(i); Button { game.upgrade(i) } label: { HStack(spacing: 6) { Text("Întărește").font(.chunky(16)).lineLimit(1).minimumScaleFactor(0.75); CoinLabel(s.upgradeCost(of: i), size: 13) }.wide(46) }.buttonStyle(WatchButton(kind: ok ? .primary : .stone, down: ok ? .primaryDown : .stoneDown)).disabled(!ok).opacity(ok ? 1 : 0.6) }
                } else if runes.indices.contains(k - 1) { let c = runes[k - 1], t = i.slots[c.slot].tier
                    if t >= i.tierCap(c.rune) { HStack(spacing: 4) { Symbol("bifa", 18); Text("Completă").font(.chunky(15)).foregroundStyle(Color.leaf) }.wide(46) }
                    else { let ok = game.canPut(c.rune.id, i, c.slot), n = c.rune.cost * (t + 1); Button { game.put(c.rune.id, i, c.slot); k = 1 + (first(c.slot, i)) } label: { Text(ok ? "Pune \(Ro.count(n, "punct", "puncte"))" : "Cere \(Ro.count(n, "punct", "puncte"))").font(.chunky(15)).lineLimit(1).minimumScaleFactor(0.8).wide(46) }.buttonStyle(WatchButton(kind: ok ? .primary : .stone, down: ok ? .primaryDown : .stoneDown)).disabled(!ok).opacity(ok ? 1 : 0.6) }
                }
            }
        }
    }
    private func stronger(_ i: Item) -> Item { var x = i; x.power += 1; return x }
    /// După alegere rămâne o singură rună pe locul ei; pagina se mută pe ea.
    private func first(_ slot: Int, _ i: Item) -> Int { i.slots.prefix(slot).reduce(0) { $0 + ($1.tier > 0 ? 1 : $1.options.count) } }
}
/// Un lucru mare la mijloc, săgeți pe laturi, text scurt și butoane jos. Coroana trece la următorul.
struct Browser<I: View, T: View, B: View>: View {
    @EnvironmentObject var game: WatchGame
    let count: Int
    @Binding var k: Int
    var lines: CGFloat = 1 // rânduri de explicație sub nume
    @ViewBuilder let image: (CGFloat) -> I
    @ViewBuilder let text: () -> T
    @ViewBuilder let buttons: () -> B
    var body: some View {
        GeometryReader { g in
            let h = max(46, min(96, g.size.height - 72 - 11 * lines))
            VStack(spacing: 4) {
                HStack(spacing: 0) { arrow("stanga", -1, h, "Înapoi"); image(h).frame(maxWidth: .infinity); arrow("dreapta", 1, h, "Înainte") }.frame(height: h)
                VStack(spacing: 1) { text() }.frame(maxHeight: .infinity)
                HStack(spacing: 5) { buttons() }
            }
        }.padding(.bottom, -8).foregroundStyle(.white).padding(.horizontal, 7).background(CrownCatcher(buzz: false) { turn($0) }).background(WatchBackdrop())
    }
    private func turn(_ d: Int) { guard count > 1 else { return }; k = ((k + d) % count + count) % count; game.play(.tick) }
    @ViewBuilder private func arrow(_ s: String, _ d: Int, _ h: CGFloat, _ l: String) -> some View { if count > 1 { Button { turn(d) } label: { Symbol(s, 21).frame(width: 44, height: h).contentShape(Rectangle()) }.buttonStyle(CellButton()).accessibilityLabel(l) } else { Color.clear.frame(width: 44) } }
}

// MARK: Provocare
private struct ChallengePage: View {
    @EnvironmentObject var game: WatchGame
    var body: some View {
        let s = game.view
        GeometryReader { g in
            let row = max(44, min(60, (g.size.height - 34) / 3))
            VStack(spacing: 6) {
                Text("Provocare").font(.carved(16)).foregroundStyle(Color.gold).lineLimit(1).frame(height: 20)
                if game.mode == .adanc || game.mode == .zi {
                    Spacer(minLength: 0); ModeIcon(mode: game.mode, zone: game.zone, size: 52)
                    Text(game.mode == .adanc ? (s.depthRecord == 0 ? "Fără record încă" : "Record: etajul \(s.depthRecord)") : daily).font(.chunky(14)).multilineTextAlignment(.center).lineLimit(4).minimumScaleFactor(0.86); Spacer(minLength: 0)
                } else {
                    ArrowRow(what: "zona", height: row, enabled: game.openZones.count > 1, step: { game.nextZone($0) }) {
                        VStack(spacing: 1) {
                            Text(GameData.shared.zone(game.zone).name).font(.chunky(14)).multilineTextAlignment(.center).lineLimit(game.openZones.count > 1 ? 2 : 1).minimumScaleFactor(0.86)
                            if game.openZones.count < 2 { Text("Altele: pe telefon").font(.chunky(12, .medium)).foregroundStyle(.white.opacity(0.75)).lineLimit(1) }
                        }
                    }
                    ArrowRow(what: "dificultatea", height: row, enabled: game.openDifficulties.count > 1, step: { game.nextDifficulty($0) }) { Text(GameData.shared.difficulty(game.difficulty).name).font(.chunky(15)).lineLimit(1).minimumScaleFactor(0.8) }
                    ArrowRow(what: "amenințarea", height: row, enabled: true, step: { game.threat = min(6, max(1, game.threat + $0)); game.play(.tick) }) {
                        VStack(spacing: 2) { HStack(spacing: 1) { ForEach(1...6, id: \.self) { k in Symbol("craniu", 13).saturation(k <= game.threat ? 1 : 0).opacity(k <= game.threat ? 1 : 0.3) } }; Text("Amenințare \(game.threat)").font(.chunky(12, .semibold)).lineLimit(1) }
                    }
                }
            }
        }
    }
    private var daily: String { let o = game.daily; return GameData.shared.zone(o.zone).name + "\n" + (o.risks.first.flatMap { GameData.shared.risk($0) }.map { "\($0.name): \($0.desc)" } ?? "") }
}

// MARK: Opțiuni
enum OptionRow: Int, CaseIterable { case look, fps, gestures, lesson, hand, sensitivity, big, pilot, second, sound, health }
private struct OptionsPage: View {
    @EnvironmentObject var game: WatchGame
    let rows: [OptionRow]
    /// Pe ceasurile mici pleacă iconița, iar valoarea trece sub nume, ca niciun text să nu fie tăiat.
    @State private var narrow = false
    var body: some View {
        VStack(spacing: 5) { ForEach(rows, id: \.self) { row($0) }; Spacer(minLength: 0) }
            .background(GeometryReader { g in Color.clear.onAppear { narrow = g.size.width < 172 } })
    }
    @ViewBuilder private func row(_ r: OptionRow) -> some View {
        switch r {
        case .gestures: action("mana", "Gesturi") { game.page = .gestures }
        case .lesson: action("stea", "Reia tutorialul") { game.startLesson() }
        case .hand: choice("mana", "Mâna", game.options.leftHand ? "Stânga" : "Dreapta") { game.options.leftHand.toggle() }
        case .sensitivity: choice("tinta", "Sensibilitate", WatchOptions.names[min(2, max(0, game.options.sensitivity))]) { game.options.sensitivity = (game.options.sensitivity + 1) % 3 }
        case .big: toggle("esenta", "Buton mare", \.bigButton, "Pentru relicvă")
        case .pilot: toggle("timp", "Pilot automat", \.autopilot, "Merge singur")
        case .second: toggle("mana", "Al doilea deget", \.secondFinger, "Dă relicva")
        case .sound: toggle("sunet", "Sunete", \.sound)
        case .look: choice("putere", "Grafică", game.options.look.name, game.options.look == .performance ? "60 FPS" : "30 FPS") { game.options.look = game.options.look.next }
        case .fps: toggle("ceas", "Arată FPS", \.showFPS)
        case .health: action("rotita", "Diagnostic") { game.page = .health }
        }
    }
    private func label(_ s: String, _ t: String, _ sub: String?) -> some View { HStack(spacing: 6) { if !narrow { Symbol(s, 20) }; VStack(alignment: .leading, spacing: 0) { Text(t).font(.chunky(15)).minimumScaleFactor(0.8); if let sub { Text(sub).font(.chunky(12, .medium)).foregroundStyle(.white.opacity(0.75)) } }.lineLimit(1); Spacer(minLength: 2) } }
    private func row<L: View>(_ f: @escaping () -> Void, @ViewBuilder _ l: () -> L) -> some View { let c = HStack(spacing: 4) { l() }.padding(.horizontal, 9).wide(46).background(ArtFrame(.stone)).contentShape(Rectangle()); return Button { f(); game.play(.tick) } label: { c }.buttonStyle(CellButton()) }
    private func action(_ s: String, _ t: String, _ f: @escaping () -> Void) -> some View { row(f) { label(s, t, nil); Symbol("dreapta", 15).opacity(0.7) } }
    @ViewBuilder private func choice(_ s: String, _ t: String, _ v: String, _ sub: String? = nil, _ f: @escaping () -> Void) -> some View {
        if narrow {
            row(f) { VStack(alignment: .leading, spacing: 0) { Text(sub.map { "\(t), \($0)" } ?? t).font(.chunky(14)).minimumScaleFactor(0.86); Text(v).font(.chunky(13)).foregroundStyle(Color.gold) }.lineLimit(1); Spacer(minLength: 2); Symbol("dreapta", 15).opacity(0.7) }
        } else {
            row(f) { label(s, t, sub); Text(v).font(.chunky(14)).foregroundStyle(Color.gold).lineLimit(1).fixedSize() }
        }
    }
    private func toggle(_ s: String, _ t: String, _ k: WritableKeyPath<WatchOptions, Bool>, _ sub: String? = nil) -> some View {
        let on = game.options[keyPath: k]
        return row({ game.options[keyPath: k].toggle() }) {
            label(s, t, sub)
            ZStack(alignment: on ? .trailing : .leading) { ArtFrame(.track).frame(width: 40, height: 24); Rectangle().fill(on ? Color.ember : .gray).frame(width: 17, height: 17).overlay(Rectangle().stroke(Color.ink, lineWidth: 2)).padding(.horizontal, 3) }
        }.accessibilityValue(on ? "Pornit" : "Oprit")
    }
}

// MARK: Drumul
/// Între camere: două uși, o atingere.
struct DoorsView: View {
    @EnvironmentObject var game: WatchGame
    var body: some View {
        if let o = game.outing {
            VStack(spacing: 6) {
                Text("Alege drumul").font(.carved(17)).foregroundStyle(Color.gold).lineLimit(1)
                HStack(spacing: 6) { ForEach(Array(o.doors.enumerated()), id: \.offset) { k, r in
                    Button { game.choose(k) } label: {
                        VStack(spacing: 5) {
                            Symbol(["lupta": "sabie", "elita": "craniu", "comoara": "moneda", "vatra": "inima", "boss": "craniu"][r.rawValue] ?? "sabie", 46)
                            Text(r.name).font(.chunky(17)).lineLimit(1).minimumScaleFactor(0.71)
                            Text(r.gain).font(.chunky(13, .medium)).foregroundStyle(.white.opacity(0.85)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.93)
                        }.padding(.horizontal, 9).padding(.vertical, 6).frame(maxWidth: .infinity, maxHeight: .infinity)
                    }.buttonStyle(WatchButton(kind: .plate, down: .stoneDown))
                } }
                if game.doorTip { Text("Atinge o ușă").font(.chunky(14)).foregroundStyle(Color.gold).frame(height: 18) } else { HStack(spacing: 6) { ForEach(0..<o.rooms, id: \.self) { k in Rectangle().fill(k <= o.room ? Color.ember : .black.opacity(0.6)).frame(width: 8, height: 8).overlay(Rectangle().stroke(Color.gold, lineWidth: 1)).rotationEffect(.degrees(45)) } }.frame(height: 18).accessibilityElement().accessibilityLabel("Camera \(o.room + 1) din \(o.rooms)") }
            }.foregroundStyle(.white).padding(.horizontal, 7).background(WatchBackdrop())
        }
    }
}
