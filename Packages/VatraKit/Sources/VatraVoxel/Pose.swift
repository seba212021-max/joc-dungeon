import Foundation
import VatraCore

/// Starea animației unei entități, tradusă în transformări pentru fiecare parte.
public struct Pose: Sendable {
    public var time: Float = 0, walk: Float = 0, speed: Float = 0
    public var attack: Float = -1, combo = 0, style = "sword"  // progresul loviturii, 0..1
    public var windup: Float = 0                                 // pregătirea atacului la inamici
    public var strike: Float = 0                                 // imediat după lovitură, 1 → 0
    public var roll: Float = -1, draw: Float = 0, squash: Float = 0, scale: Float = 1, open: Float = 0, dead: Float = 0, cast: Float = 0, phase = 0
    public init() {}
}

public enum Animator {
    /// Întoarce transformarea fiecărei părți plus cea a mâinii care ține arma.
    public static func solve(_ m: Model, root: Affine, _ p: Pose) -> (parts: [Affine], hand: Affine, offhand: Affine) {
        let w = sin(p.walk * 6.2832), sp = min(1, p.speed), breathe = sin(p.time * 2.4)
        var body = root
        switch m.gait {
        case .biped, .crawler:
            let bob = abs(w) * 0.05 * sp + breathe * 0.008 * (1 - sp)
            body = body * .move(0, bob, 0) * .rotX(0.10 * sp - 0.28 * p.windup + 0.35 * p.strike) * .rotZ(w * 0.04 * sp)
        case .blob:
            let q = sin(p.time * 5 + p.walk * 6.28) * (0.05 + 0.09 * sp) - 0.25 * p.windup + 0.3 * p.strike
            body = body * .scale(1 - q * 0.5, 1 + q, 1 - q * 0.5)
        case .flyer: body = body * .move(0, sin(p.time * 5) * 0.09, 0) * .rotX(0.2 * sp - 0.5 * p.windup + 0.5 * p.strike)
        case .floaty: body = body * .move(0, sin(p.time * 2.2) * 0.07 + 0.05, 0) * .rotX(0.08 * sp - 0.18 * p.windup + 0.2 * p.strike) * .rotZ(sin(p.time * 1.7) * 0.04)
        case .crystal: body = body * .move(0, sin(p.time * 2) * 0.04, 0)
        case .still: body = body * .rotZ(sin(p.time * 30) * 0.12 * p.strike) * .rotX(-0.25 * p.strike)
        }
        if p.roll >= 0 { let h: Float = 0.42; body = root * .move(0, h + 0.18 * sin(p.roll * .pi), 0) * .rotX(p.roll * 2 * .pi) * .scale(0.86) * .move(0, -h, 0) }
        if p.squash != 0 { body = body * .scale(1 + p.squash * 0.3, 1 - p.squash * 0.4, 1 + p.squash * 0.3) }
        if p.cast > 0 { let k = sin(p.cast * .pi); body = body * .move(0, 0.10 * k, 0) * .rotX(-0.22 * k) } // relicvă: se arcuiește și ridică brațele
        // rotația trunchiului la lovitură: întâi se trage înapoi, apoi se aruncă în față
        var twist: Float = 0
        if p.attack >= 0 {
            let a = ease(p.attack), pull = sin(min(1, p.attack / 0.16) * .pi) * 0.22
            body = body * .move(0, -0.03 * a * (1 - p.attack), -0.10 * pull + 0.16 * sin(max(0, p.attack - 0.12) / 0.88 * .pi))
            switch p.combo { case 0: twist = mix(0.7, -0.8, a); case 1: twist = mix(-0.8, 0.8, a); default: twist = mix(0.35, -0.35, a) }
            twist += (p.combo == 1 ? -1 : 1) * pull
            body = body * .rotY(twist * 0.6) * .rotX(p.combo == 2 ? mix(-0.25, 0.4, a) * (1 - max(0, p.attack - 0.7) * 3) : 0.12)
        }
        var out: [Affine] = [], hand = body, off = body
        for q in m.parts {
            var t = body * .move(q.joint)
            switch q.role {
            case .body, .still, .float: break
            case .head: t = t * .rotX(breathe * 0.03 + (p.windup * 0.3)) * .rotY(-twist * 0.4)
            case .cape: // rămâne în urma mișcării
                let lag = min(1, p.speed) * 0.62 + (p.attack >= 0 ? 0.45 * sin(p.attack * .pi) : 0) + 0.4 * p.strike - 0.25 * p.windup
                t = t * .rotX(0.10 + lag + 0.05 * sin(p.time * 2.3) + 0.09 * sp * sin(p.walk * 12.566)) * .rotZ(0.05 * sin(p.time * 1.7) + w * 0.07 * sp) * .rotY(-twist * 0.35)
            case .robe: t = t * .rotX(0.16 * sp + 0.03 * sin(p.time * 2)) * .rotZ(w * 0.10 * sp) * .scale(1 + 0.03 * sin(p.time * 2.4), 1, 1 + 0.05 * sp)
            case .orbit: t = t * .move(0, 0.05 * sin(p.time * 1.9), 0) * .rotY(p.time * (0.9 + 5 * p.windup)) * .scale(1 - 0.18 * p.windup + 0.25 * p.strike)
            case .tentacle: t = t * .rotX(0.35 * sp + 0.10 * sin(p.time * 2.1 + q.joint.y * 30)) * .rotZ(0.12 * sin(p.time * 1.6 + Float(q.mesh))) * .scale(1 + 0.12 * sin(p.time * 2.2), 1 - 0.12 * sin(p.time * 2.2) + 0.25 * p.windup, 1 + 0.12 * sin(p.time * 2.2))
            case .legL: t = m.gait == .crawler ? t * .rotX(w * 0.35 * sp) : t * .rotX(w * 0.85 * sp)
            case .legR: t = m.gait == .crawler ? t * .rotX(-w * 0.35 * sp) : t * .rotX(-w * 0.85 * sp)
            case .wingL: t = t * .rotZ(sin(p.time * 42) * 0.7)
            case .wingR: t = t * .rotZ(-sin(p.time * 42) * 0.7)
            case .spin: t = t * .rotY(p.time * (1.2 + 9 * p.windup)) * .move(0, sin(p.time * 2) * 0.05, 0)
            case .lid: t = t * .rotX(-1.9 * ease(p.open))
            case .armR:
                if p.attack >= 0 { t = t * swing(p) } else if p.cast > 0 { t = t * .rotX(-2.9 * sin(min(1, p.cast * 1.4) * .pi / 2)) * .rotZ(-0.35) } else if p.draw > 0 { t = t * .rotX(-1.45) * .rotY(0.5 * p.draw) } else { t = t * .rotX(-w * 0.7 * sp - 0.15 - 2.3 * p.windup + 1.1 * p.strike) * .rotZ(-0.08) }
                hand = t * .move(m.hand)
            case .armL:
                if p.attack >= 0 && p.style == "daggers" { var o = p; o.attack = max(0, p.attack - 0.12); t = t * swing(o) }
                else if p.attack >= 0 { t = t * .rotX(p.style == "hammer" || p.style == "greatsword" || p.style == "axe" ? -1.2 : 0.5) }
                else if p.cast > 0 { t = t * .rotX(-2.9 * sin(min(1, p.cast * 1.4) * .pi / 2)) * .rotZ(0.35) } else if p.draw > 0 { t = t * .rotX(-1.55) } else { t = t * .rotX(w * 0.7 * sp - 0.15 - 2.0 * p.windup + 1.0 * p.strike) * .rotZ(0.08) }
                off = t * .move(m.hand)
            }
            out.append(t)
        }
        return (out, hand, off)
    }
    public static func ease(_ x: Float) -> Float { smooth(0.12, 0.55, x) }
    private static func swing(_ p: Pose) -> Affine {
        let a = ease(p.attack)
        if p.style == "spear" { let k = sin(min(1, p.attack * 1.6) * .pi); return .rotX(-1.5) * .move(0, -0.25 * k + 0.1, 0) }
        switch p.combo {
        case 0: return .rotY(mix(-1.5, 1.4, a)) * .rotX(-1.45)
        case 1: return .rotY(mix(1.4, -1.5, a)) * .rotX(-1.4)
        default: return .rotX(mix(-3.0, -0.55, a))
        }
    }
}
/// Rotația modelului (fața pe +z) pentru un unghi din simulare.
public func yaw(_ a: Double) -> Float { Float(.pi / 2 - a) }
