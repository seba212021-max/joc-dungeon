import GameController
import UIKit
import VatraCore
import VatraVoxel

/// Joystick virtual și butoane, desenate cu straturi și citite direct din atingeri simultane.
final class ControlsView: UIView {
    enum Key: Hashable { case attack, bow, roll, potion, relic(Int), interact }
    /// Un buton = un strat propriu, ca apăsarea și pulsul să fie simple transformări.
    private final class Button {
        let key: Key, root = CALayer(), disc = CALayer(), sweep = CAShapeLayer(), icon = CALayer(), text = CATextLayer(), pulse = CALayer(), badge = CALayer()
        var center = CGPoint.zero, radius: CGFloat = 30, pressed = false, iconID = "", look = "", wasReady = true
        var facets: Int { if case .relic = key { 8 } else { 0 } }
        init(_ k: Key) {
            key = k
            for l in [pulse, disc, icon, sweep, badge, text] as [CALayer] { l.contentsScale = UIScreen.main.scale; root.addSublayer(l) }
            disc.magnificationFilter = .nearest; pulse.magnificationFilter = .nearest; pulse.opacity = 0
            sweep.fillColor = UIColor.clear.cgColor; sweep.strokeColor = UIColor(red: 0.03, green: 0.01, blue: 0.05, alpha: 0.6).cgColor; sweep.strokeEnd = 0
            badge.backgroundColor = UIColor(red: 0.07, green: 0.05, blue: 0.09, alpha: 0.92).cgColor; badge.borderColor = UIColor(red: 0.72, green: 0.50, blue: 0.24, alpha: 1).cgColor; badge.borderWidth = 1.5; badge.cornerRadius = 3
            text.alignmentMode = .center; text.foregroundColor = UIColor.white.cgColor; text.shadowOpacity = 1; text.shadowRadius = 1.5; text.shadowOffset = .zero
        }
        func layout() {
            let d = radius * 2, i = d * 0.68, inner = radius * 0.78, m = CGPoint(x: radius, y: radius)
            root.bounds = CGRect(x: 0, y: 0, width: d, height: d); root.position = center
            disc.frame = root.bounds; icon.frame = CGRect(x: m.x - i / 2, y: m.y - i / 2, width: i, height: i)
            pulse.frame = root.bounds.insetBy(dx: -radius * 0.35, dy: -radius * 0.35)
            sweep.path = UIBezierPath(arcCenter: m, radius: inner / 2, startAngle: -.pi / 2, endAngle: .pi * 1.5, clockwise: true).cgPath; sweep.lineWidth = inner
            look = ""
        }
        /// Cifra: mare în mijloc cât timp butonul se reface, mică pe o plăcuță din ramă când arată săgețile sau esența cerută.
        func label(_ s: String?, big: Bool, _ tone: UIColor = .white) {
            let f = UIFont.systemFont(ofSize: big ? radius * 0.72 : 12, weight: .heavy), r = UIFont(descriptor: f.fontDescriptor.withDesign(.rounded) ?? f.fontDescriptor, size: f.pointSize)
            text.font = r; text.fontSize = r.pointSize; text.string = s ?? ""
            let h = r.lineHeight; text.frame = big ? CGRect(x: 0, y: radius - h / 2, width: radius * 2, height: h) : CGRect(x: radius - 14, y: radius * 2 - h * 0.78, width: 28, height: h)
            badge.isHidden = big || s == nil; badge.frame = text.frame.insetBy(dx: 0, dy: -0.5); text.foregroundColor = (big ? UIColor.white : tone).cgColor
        }
        func flash() {
            let s = CABasicAnimation(keyPath: "transform.scale"); s.fromValue = 0.72; s.toValue = 1.25
            let o = CABasicAnimation(keyPath: "opacity"); o.fromValue = 1; o.toValue = 0
            let g = CAAnimationGroup(); g.animations = [s, o]; g.duration = 0.5; g.timingFunction = CAMediaTimingFunction(name: .easeOut); pulse.add(g, forKey: "gata")
        }
    }
    private var buttons: [Key: Button] = [:], touches: [UITouch: Key] = [:]
    private var stickTouch: UITouch?, origin = CGPoint.zero, knob = CGPoint.zero
    private let base = CALayer(), aim = CALayer(), thumb = CALayer(), promptBack = CALayer(), promptText = CATextLayer()
    private static let stickSize: CGFloat = 124, thumbSize: CGFloat = 54
    private var pressed: Set<Key> = []
    private(set) var stick = CGVector.zero
    var prompt: String? { didSet { if prompt != oldValue { setNeedsLayout() } } }
    /// Butoanele se estompează când se joacă cu un controller.
    var dimmed = false { didSet { if dimmed != oldValue { layer.opacity = dimmed ? 0.25 : 1 } } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true; backgroundColor = .clear
        for (l, img) in [(base, IconCache.image("stick") { UIArt.stickBase(Int(Self.stickSize)) }), (aim, IconCache.image("aim") { UIArt.stickAim(Int(Self.stickSize)) }), (thumb, IconCache.image("thumb") { UIArt.stickThumb(Int(Self.thumbSize)) })] {
            l.contents = img.cgImage; l.magnificationFilter = .nearest; l.bounds = CGRect(origin: .zero, size: img.size); layer.addSublayer(l)
        }
        for k in [Key.attack, .bow, .roll, .potion, .relic(0), .relic(1), .relic(2)] { let b = Button(k); buttons[k] = b; layer.addSublayer(b.root) }
        promptBack.contents = Art.sized(.primary, 190, 50).cgImage; promptBack.magnificationFilter = .nearest
        promptText.contentsScale = UIScreen.main.scale; promptText.font = UIFont.systemFont(ofSize: 18, weight: .heavy); promptText.fontSize = 18; promptText.alignmentMode = .center; promptText.foregroundColor = UIColor(red: 1, green: 0.97, blue: 0.9, alpha: 1).cgColor
        promptText.shadowOpacity = 1; promptText.shadowRadius = 1.5; promptText.shadowOffset = CGSize(width: 0, height: 1)
        layer.addSublayer(promptBack); layer.addSublayer(promptText)
        isAccessibilityElement = false
    }
    required init?(coder: NSCoder) { fatalError() }

    private var restPoint: CGPoint { CGPoint(x: safeAreaInsets.left + 96, y: bounds.height - max(safeAreaInsets.bottom, 12) - 92) }
    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin(); CATransaction.setDisableActions(true); defer { CATransaction.commit() }
        for s in HUDLayout.buttons(width: bounds.width, height: bounds.height, right: safeAreaInsets.right, bottom: safeAreaInsets.bottom) {
            let k: Key = switch s.key { case .attack: .attack; case .bow: .bow; case .roll: .roll; case .potion: .potion; case .relic(let n): .relic(n) }
            guard let b = buttons[k] else { continue }
            // raze întregi și centre pe jumătăți de punct: pixelii desenați rămân egali
            b.radius = s.r.rounded(); b.center = CGPoint(x: s.x.rounded(), y: s.y.rounded()); b.layout()
        }
        if stickTouch == nil { origin = restPoint; knob = origin }
        drawStick(); layoutPrompt()
    }
    private var promptRect: CGRect {
        // pe telefoane înguste se mută spre stânga, ca să nu acopere relicvele
        let limit = buttons[.relic(0)].map { $0.center.x - $0.radius - 12 } ?? bounds.width, right = min(bounds.midX + 95, limit)
        return CGRect(x: (right - 190).rounded(), y: bounds.height - max(safeAreaInsets.bottom, 12) - 74, width: 190, height: 50)
    }
    private func layoutPrompt() {
        let on = prompt != nil
        promptBack.isHidden = !on; promptText.isHidden = !on
        promptBack.frame = promptRect
        promptText.string = prompt; promptText.frame = promptRect.insetBy(dx: 6, dy: 14)
    }
    private func drawStick() {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let on = stickTouch != nil, moving = hypot(stick.dx, stick.dy) > 0.01
        base.position = origin; aim.position = origin; thumb.position = knob
        base.opacity = on ? 0.95 : 0.55; thumb.opacity = on ? 1 : 0.7; aim.opacity = moving ? Float(0.35 + 0.65 * hypot(stick.dx, stick.dy)) : 0
        if moving { aim.setAffineTransform(CGAffineTransform(rotationAngle: atan2(stick.dy, stick.dx))) }
        CATransaction.commit()
    }

    // MARK: Atingeri
    override func touchesBegan(_ t: Set<UITouch>, with event: UIEvent?) {
        for x in t {
            let p = x.location(in: self)
            if prompt != nil && promptRect.insetBy(dx: -10, dy: -10).contains(p) { pressed.insert(.interact); touches[x] = .interact; continue }
            // cel mai apropiat buton, cu o margine generoasă
            let hit = buttons.values.filter { !$0.root.isHidden }.map { ($0, hypot(p.x - $0.center.x, p.y - $0.center.y) - $0.radius) }.filter { $0.1 < 12 }.min { $0.1 < $1.1 }
            if let b = hit?.0 { touches[x] = b.key; pressed.insert(b.key); b.pressed = true }
            else if p.x < bounds.width * 0.48 && stickTouch == nil { stickTouch = x; origin = p; knob = p; stick = .zero; drawStick() }
        }
    }
    override func touchesMoved(_ t: Set<UITouch>, with event: UIEvent?) {
        guard let s = stickTouch, t.contains(s) else { return }
        let p = s.location(in: self), r: CGFloat = 56
        var d = CGVector(dx: p.x - origin.x, dy: p.y - origin.y); let l = hypot(d.dx, d.dy)
        if l > r { // baza urmărește degetul, ca joystick-ul să nu „scape”
            origin.x += d.dx * (1 - r / l); origin.y += d.dy * (1 - r / l); d = CGVector(dx: d.dx * r / l, dy: d.dy * r / l)
        }
        knob = CGPoint(x: origin.x + d.dx, y: origin.y + d.dy)
        let m = min(1, l / r); stick = m < 0.14 ? .zero : CGVector(dx: d.dx / max(l, 1) * (l > r ? l / r : 1), dy: d.dy / max(l, 1) * (l > r ? l / r : 1))
        let n = hypot(stick.dx, stick.dy); if n > 0.001 { stick = CGVector(dx: stick.dx / n * m, dy: stick.dy / n * m) }
        drawStick()
    }
    override func touchesEnded(_ t: Set<UITouch>, with event: UIEvent?) { release(t) }
    override func touchesCancelled(_ t: Set<UITouch>, with event: UIEvent?) { release(t) }
    private func release(_ t: Set<UITouch>) {
        for x in t { if x == stickTouch { stickTouch = nil; stick = .zero; origin = restPoint; knob = origin; drawStick() } else if let k = touches.removeValue(forKey: x) { buttons[k]?.pressed = touches.values.contains(k) } }
    }
    func clear() { pressed.removeAll() }
    /// La deschiderea unui meniu, degetele rămase pe ecran nu mai contează.
    func show(_ on: Bool) {
        guard isHidden == on else { return }
        isHidden = !on
        if !on { touches.removeAll(); pressed.removeAll(); buttons.values.forEach { $0.pressed = false }; stickTouch = nil; stick = .zero; origin = restPoint; knob = origin; drawStick() }
    }
    func held(_ k: Key) -> Bool { touches.values.contains(k) }
    /// Apăsările de la ultimul cadru, chiar dacă degetul s-a ridicat între timp.
    func takePressed() -> Set<Key> { defer { pressed.removeAll() }; return pressed }

    // MARK: Aspect
    func refresh(_ s: GameSim, _ l: Loadout, _ view: SceneComposer) {
        CATransaction.begin(); CATransaction.setDisableActions(true); defer { CATransaction.commit() }
        let h = s.hero, d = GameData.shared
        // un buton cu un dușman sub el se retrage, ca lupta să se vadă
        let foes = s.enemies.filter { $0.alive && $0.state != .asleep && $0.pos.distance(h.pos) < 9 }.map { e in let q = view.screen(e.pos, Float(0.6 * e.scale)); return CGPoint(x: CGFloat(q.x) * bounds.width, y: CGFloat(q.y) * bounds.height) }
        func style(_ b: Button, _ accent: UIArt.Accent, cd: Double, ready: Bool, label: String?, icon: String, _ img: () -> UIImage) {
            if b.iconID != icon { b.iconID = icon; b.icon.contents = img().cgImage }
            let state: UIArt.DiscState = b.pressed ? .pressed : cd > 0.001 ? .cooldown : ready ? .ready : .empty, veiled = foes.contains { hypot($0.x - b.center.x, $0.y - b.center.y) < b.radius + 16 }, look = "\(accent.rawValue)-\(state.rawValue)-\(label ?? "")-\(veiled)"
            if b.look != look {
                b.look = look; b.disc.contents = Art.disc(Int(b.radius), accent, state, facets: b.facets).cgImage
                // retras cât timp nu e atins, ca lupta să se vadă prin el
                b.root.opacity = state == .pressed ? 1 : veiled ? 0.42 : state == .ready ? 0.88 : 0.72; b.icon.opacity = state == .ready || state == .pressed ? 1 : 0.45
                b.label(label, big: state == .cooldown, accent == .arcane ? UIColor(red: 0.5, green: 0.88, blue: 1, alpha: 1) : UIColor(red: 0.86, green: 1, blue: 0.74, alpha: 1)); b.root.setAffineTransform(b.pressed ? CGAffineTransform(scaleX: 0.93, y: 0.93) : .identity)
            }
            b.sweep.strokeEnd = CGFloat(max(0, min(1, cd)))
            let now = cd <= 0.001 && ready
            if now && !b.wasReady { b.pulse.contents = IconCache.image("pulse-\(accent.rawValue)") { UIArt.pulse(radius: 40, accent) }.cgImage; b.flash() }
            b.wasReady = now
        }
        if let b = buttons[.attack] { style(b, .ember, cd: 0, ready: h.alive, label: nil, icon: l.melee.def + l.melee.rarity.rawValue) { IconCache.item(l.melee) } }
        if let b = buttons[.bow] { style(b, .leaf, cd: 0, ready: h.arrows > 0, label: "\(h.arrows)", icon: l.ranged.def + l.ranged.rarity.rawValue) { IconCache.item(l.ranged) } }
        if let b = buttons[.roll] { style(b, .sky, cd: h.rollCD / max(0.1, s.stats.rollCooldown), ready: h.rollCD <= 0, label: nil, icon: "rostogol") { IconCache.symbol("rostogol") } }
        if let b = buttons[.potion] { style(b, .blood, cd: h.potionCD / max(0.1, s.stats.potionCooldown), ready: h.potionCD <= 0, label: h.potionCD > 0 ? "\(Int(h.potionCD.rounded(.up)))" : nil, icon: "potiune") { IconCache.relic("potiune") } }
        for k in 0..<3 {
            guard let b = buttons[.relic(k)] else { continue }
            let id = k < s.loadout.relics.count ? s.loadout.relics[k] : nil, def = id.flatMap { d.relic($0) }
            b.root.isHidden = def == nil
            guard let id, let def else { continue }
            style(b, .arcane, cd: h.relicCD[k] / max(0.1, h.relicMax[k]), ready: s.canUseRelic(k), label: h.relicCD[k] > 0 ? "\(Int(h.relicCD[k].rounded(.up)))" : def.essence > 0 ? "\(Int(def.essence))" : nil, icon: "relicva-" + id) { IconCache.relic(id) }
        }
    }
}

/// Unește atingerile, controllerul și tastatura într-un singur `Input`.
@MainActor final class PadInput {
    private var before: Set<String> = [], edges: Set<String> = [], down: Set<String> = []
    private(set) var connected = false
    /// Direcția ecranului în lumea izometrică.
    static func world(_ x: Double, _ y: Double) -> Vec2 { let k = 0.70710678; return Vec2((x - y) * k, (-x - y) * k) }

    private func poll() -> CGVector {
        var m = CGVector.zero; down.removeAll()
        if let g = GCController.current?.extendedGamepad ?? GCController.controllers().first?.extendedGamepad {
            connected = true
            m = CGVector(dx: Double(g.leftThumbstick.xAxis.value) + Double(g.dpad.xAxis.value), dy: Double(g.leftThumbstick.yAxis.value) + Double(g.dpad.yAxis.value))
            for (n, b) in [("attack", g.buttonA), ("attack2", g.buttonX), ("roll", g.buttonB), ("interact", g.buttonY), ("bow", g.rightTrigger), ("potion", g.leftTrigger), ("r0", g.leftShoulder), ("r1", g.rightShoulder), ("menu", g.buttonMenu)] where b.isPressed { down.insert(n) }
            if g.rightThumbstick.yAxis.value > 0.6 || g.rightThumbstickButton?.isPressed == true { down.insert("r2") }
        } else { connected = false }
        if let k = GCKeyboard.coalesced?.keyboardInput {
            func on(_ c: GCKeyCode) -> Bool { k.button(forKeyCode: c)?.isPressed ?? false }
            m.dx += (on(.keyD) ? 1 : 0) - (on(.keyA) ? 1 : 0); m.dy += (on(.keyW) ? 1 : 0) - (on(.keyS) ? 1 : 0)
            for (n, c) in [("attack", GCKeyCode.keyJ), ("bow", .keyK), ("roll", .spacebar), ("potion", .keyQ), ("interact", .keyE), ("r0", .one), ("r1", .two), ("r2", .three), ("menu", .escape)] where on(c) { down.insert(n) }
        }
        edges.formUnion(down.subtracting(before)); before = down
        return m
    }
    private func take(_ n: String) -> Bool { edges.remove(n) != nil }
    func takeMenu() -> Bool { take("menu") }
    func takeBack() -> Bool { let a = take("roll"), b = take("menu"); return a || b }
    /// Direcția pentru meniuri.
    func menu() -> CGVector { let m = poll(); edges.formIntersection(["roll", "menu", "attack"]); return m }
    func takePress() -> Bool { take("attack") }

    func read(_ c: ControlsView?) -> Input {
        let g = poll()
        var i = Input()
        c?.dimmed = connected
        let t = c?.stick ?? .zero, p = c?.takePressed() ?? []
        i.move = Self.world(Double(t.dx) + g.dx, Double(-t.dy) + g.dy).limited(1)
        if hypot(g.dx, g.dy) < 0.15 && hypot(t.dx, t.dy) < 0.01 { i.move = .zero }
        func on(_ k: ControlsView.Key) -> Bool { p.contains(k) || c?.held(k) == true }
        i.attack = on(.attack) || down.contains("attack") || down.contains("attack2")
        i.shoot = on(.bow) || down.contains("bow")
        let e = (take("roll"), take("potion"), take("interact"), take("r0"), take("r1"), take("r2"))
        i.roll = p.contains(.roll) || e.0; i.potion = p.contains(.potion) || e.1; i.interact = p.contains(.interact) || e.2
        i.relic = p.contains(.relic(0)) || e.3 ? 0 : p.contains(.relic(1)) || e.4 ? 1 : p.contains(.relic(2)) || e.5 ? 2 : nil
        edges.subtract(["attack", "attack2", "bow"])
        return i
    }
}
