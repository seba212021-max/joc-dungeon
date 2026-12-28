import GameController
import UIKit
import VatraCore

/// Joystick virtual și butoane, desenate cu straturi și citite direct din atingeri simultane.
final class ControlsView: UIView {
    enum Key: Hashable { case attack, bow, roll, potion, relic(Int), interact }
    private final class Button {
        let key: Key, disc = CAShapeLayer(), ring = CAShapeLayer(), sweep = CAShapeLayer(), icon = CALayer(), text = CATextLayer()
        var center = CGPoint.zero, radius: CGFloat = 30, enabled = true, pressed = false, iconID = ""
        init(_ k: Key) {
            key = k
            for l in [disc, icon, sweep, ring, text] as [CALayer] { l.contentsScale = UIScreen.main.scale }
            sweep.fillColor = UIColor.clear.cgColor; sweep.strokeColor = UIColor(white: 0, alpha: 0.62).cgColor; sweep.strokeEnd = 0
            ring.fillColor = UIColor.clear.cgColor; ring.lineWidth = 3
            text.font = UIFont.systemFont(ofSize: 14, weight: .heavy); text.fontSize = 14; text.alignmentMode = .center; text.foregroundColor = UIColor.white.cgColor
            text.shadowOpacity = 1; text.shadowRadius = 2; text.shadowOffset = .zero
        }
        func layout() {
            let r = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
            disc.path = UIBezierPath(ovalIn: r).cgPath; ring.path = UIBezierPath(ovalIn: r.insetBy(dx: 1.5, dy: 1.5)).cgPath
            sweep.path = UIBezierPath(arcCenter: center, radius: radius / 2, startAngle: -.pi / 2, endAngle: .pi * 1.5, clockwise: true).cgPath; sweep.lineWidth = radius
            let i = radius * 1.36; icon.frame = CGRect(x: center.x - i / 2, y: center.y - i / 2, width: i, height: i)
            text.frame = CGRect(x: center.x - 40, y: center.y + radius - 17, width: 80, height: 18)
        }
    }
    private var buttons: [Key: Button] = [:], touches: [UITouch: Key] = [:]
    private var stickTouch: UITouch?, origin = CGPoint.zero, knob = CGPoint.zero
    private let base = CAShapeLayer(), thumb = CAShapeLayer(), promptBack = CAShapeLayer(), promptText = CATextLayer()
    private var pressed: Set<Key> = []
    private(set) var stick = CGVector.zero
    var prompt: String? { didSet { if prompt != oldValue { setNeedsLayout() } } }
    /// Butoanele se estompează când se joacă cu un controller.
    var dimmed = false { didSet { if dimmed != oldValue { layer.opacity = dimmed ? 0.25 : 1 } } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true; backgroundColor = .clear
        for l in [base, thumb] { l.lineWidth = 3; layer.addSublayer(l) }
        base.fillColor = UIColor(white: 0, alpha: 0.28).cgColor; base.strokeColor = UIColor(white: 1, alpha: 0.35).cgColor
        thumb.fillColor = UIColor(red: 1, green: 0.62, blue: 0.25, alpha: 0.85).cgColor; thumb.strokeColor = UIColor(white: 1, alpha: 0.7).cgColor
        for k in [Key.attack, .bow, .roll, .potion, .relic(0), .relic(1), .relic(2)] {
            let b = Button(k); buttons[k] = b
            for l in [b.disc, b.icon, b.sweep, b.ring, b.text] as [CALayer] { layer.addSublayer(l) }
        }
        promptBack.fillColor = UIColor(red: 1, green: 0.62, blue: 0.2, alpha: 0.95).cgColor
        promptText.contentsScale = UIScreen.main.scale; promptText.font = UIFont.systemFont(ofSize: 18, weight: .heavy); promptText.fontSize = 18; promptText.alignmentMode = .center; promptText.foregroundColor = UIColor(red: 0.16, green: 0.08, blue: 0.04, alpha: 1).cgColor
        layer.addSublayer(promptBack); layer.addSublayer(promptText)
        isAccessibilityElement = false
    }
    required init?(coder: NSCoder) { fatalError() }

    private var small: Bool { bounds.height < 360 }
    private var restPoint: CGPoint { CGPoint(x: safeAreaInsets.left + 96, y: bounds.height - max(safeAreaInsets.bottom, 12) - 92) }
    override func layoutSubviews() {
        super.layoutSubviews()
        let k: CGFloat = small ? 0.88 : 1, right = bounds.width - max(safeAreaInsets.right, 16), bottom = bounds.height - max(safeAreaInsets.bottom, 12)
        let a = CGPoint(x: right - 62 * k, y: bottom - 60 * k)
        func set(_ key: Key, _ r: CGFloat, _ dx: CGFloat, _ dy: CGFloat) { guard let b = buttons[key] else { return }; b.radius = r * k; b.center = CGPoint(x: a.x - dx * k, y: a.y - dy * k); b.layout() }
        set(.attack, 52, 0, 0); set(.roll, 37, 104, -14); set(.bow, 37, 82, 74); set(.potion, 32, 4, 104)
        set(.relic(0), 30, 184, -20); set(.relic(1), 30, 168, 50); set(.relic(2), 30, 148, 118)
        if stickTouch == nil { origin = restPoint; knob = origin }
        drawStick(); layoutPrompt()
    }
    private var promptRect: CGRect {
        // pe telefoane înguste se mută spre stânga, ca să nu acopere relicvele
        let limit = buttons[.relic(0)].map { $0.center.x - $0.radius - 12 } ?? bounds.width, right = min(bounds.midX + 95, limit)
        return CGRect(x: right - 190, y: bounds.height - max(safeAreaInsets.bottom, 12) - 74, width: 190, height: 50)
    }
    private func layoutPrompt() {
        let on = prompt != nil
        promptBack.isHidden = !on; promptText.isHidden = !on
        promptBack.path = UIBezierPath(roundedRect: promptRect, cornerRadius: 12).cgPath
        promptText.string = prompt; promptText.frame = promptRect.insetBy(dx: 6, dy: 14)
    }
    private func drawStick() {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        base.path = UIBezierPath(ovalIn: CGRect(x: origin.x - 58, y: origin.y - 58, width: 116, height: 116)).cgPath
        thumb.path = UIBezierPath(ovalIn: CGRect(x: knob.x - 27, y: knob.y - 27, width: 54, height: 54)).cgPath
        base.opacity = stickTouch == nil ? 0.6 : 1; thumb.opacity = stickTouch == nil ? 0.6 : 1
        CATransaction.commit()
    }

    // MARK: Atingeri
    override func touchesBegan(_ t: Set<UITouch>, with event: UIEvent?) {
        for x in t {
            let p = x.location(in: self)
            if prompt != nil && promptRect.insetBy(dx: -10, dy: -10).contains(p) { pressed.insert(.interact); touches[x] = .interact; continue }
            // cel mai apropiat buton, cu o margine generoasă
            let hit = buttons.values.map { ($0, hypot(p.x - $0.center.x, p.y - $0.center.y) - $0.radius) }.filter { $0.1 < 12 }.min { $0.1 < $1.1 }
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
    func refresh(_ s: GameSim, _ l: Loadout) {
        CATransaction.begin(); CATransaction.setDisableActions(true); defer { CATransaction.commit() }
        let h = s.hero, d = GameData.shared
        func style(_ b: Button, _ color: UIColor, cd: Double, ready: Bool, label: String?, icon: String, _ img: () -> UIImage) {
            if b.iconID != icon { b.iconID = icon; b.icon.contents = img().cgImage; b.icon.magnificationFilter = icon.hasPrefix("rune") ? .nearest : .linear }
            b.disc.fillColor = (b.pressed ? color.withAlphaComponent(0.7) : UIColor(red: 0.08, green: 0.06, blue: 0.1, alpha: 0.6)).cgColor
            b.ring.strokeColor = color.withAlphaComponent(ready ? 1 : 0.35).cgColor
            b.icon.opacity = ready ? 1 : 0.5; b.sweep.strokeEnd = CGFloat(max(0, min(1, cd)))
            b.text.string = label ?? ""
            let k: CGFloat = b.pressed ? 0.94 : 1; b.icon.setAffineTransform(CGAffineTransform(scaleX: k, y: k))
        }
        if let b = buttons[.attack] { style(b, .init(red: 1, green: 0.55, blue: 0.2, alpha: 1), cd: 0, ready: h.alive, label: nil, icon: l.melee.def + l.melee.rarity.rawValue) { IconCache.item(l.melee) } }
        if let b = buttons[.bow] { style(b, .init(red: 0.6, green: 0.85, blue: 0.4, alpha: 1), cd: 0, ready: h.arrows > 0, label: "\(h.arrows)", icon: l.ranged.def + l.ranged.rarity.rawValue) { IconCache.item(l.ranged) } }
        if let b = buttons[.roll] { style(b, .init(red: 0.55, green: 0.85, blue: 1, alpha: 1), cd: h.rollCD / max(0.1, s.stats.rollCooldown), ready: h.rollCD <= 0, label: nil, icon: "rune-avant") { IconCache.rune("avant") } }
        if let b = buttons[.potion] { style(b, .init(red: 1, green: 0.35, blue: 0.42, alpha: 1), cd: h.potionCD / max(0.1, s.stats.potionCooldown), ready: h.potionCD <= 0, label: h.potionCD > 0 ? "\(Int(h.potionCD.rounded(.up)))" : nil, icon: "potiune") { IconCache.relic("potiune") } }
        for k in 0..<3 {
            guard let b = buttons[.relic(k)] else { continue }
            let id = k < s.loadout.relics.count ? s.loadout.relics[k] : nil, def = id.flatMap { d.relic($0) }
            for x in [b.disc, b.ring, b.icon, b.sweep, b.text] as [CALayer] { x.isHidden = def == nil }
            guard let id, let def else { continue }
            style(b, .init(red: 0.75, green: 0.5, blue: 1, alpha: 1), cd: h.relicCD[k] / max(0.1, h.relicMax[k]), ready: s.canUseRelic(k), label: h.relicCD[k] > 0 ? "\(Int(h.relicCD[k].rounded(.up)))" : def.essence > 0 ? "◆\(Int(def.essence))" : nil, icon: "relicva-" + id) { IconCache.relic(id) }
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
