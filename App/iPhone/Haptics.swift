import UIKit
import VatraCore

@MainActor final class Haptics {
    var enabled = true
    private let light = UIImpactFeedbackGenerator(style: .light), medium = UIImpactFeedbackGenerator(style: .medium), heavy = UIImpactFeedbackGenerator(style: .heavy), rigid = UIImpactFeedbackGenerator(style: .rigid), note = UINotificationFeedbackGenerator()
    private var lastHit = 0.0
    func prepare() { [light, medium, heavy, rigid].forEach { $0.prepare() } }
    func tap() { if enabled { light.impactOccurred(intensity: 0.6) } }
    func play(_ events: [SimEvent]) {
        guard enabled else { return }
        for e in events {
            switch e {
            case .hit(_, _, _, let crit, let el, let heavyHit):
                let now = ProcessInfo.processInfo.systemUptime
                guard el == .physical, now - lastHit > 0.06 else { continue }
                lastHit = now
                if crit { rigid.impactOccurred() } else if heavyHit { medium.impactOccurred() } else { light.impactOccurred(intensity: 0.55) }
            case .heroHit: heavy.impactOccurred()
            case .roll: light.impactOccurred(intensity: 0.5)
            case .explosion: medium.impactOccurred(intensity: 0.8)
            case .bossPhase, .bossIntro, .wallBroken, .lastStand: heavy.impactOccurred()
            case .chestOpened, .hearthLit, .missionComplete, .combo, .secret: note.notificationOccurred(.success)
            case .heroDied, .missionFailed: note.notificationOccurred(.error)
            case .telegraph(_, let big): if big { rigid.impactOccurred(intensity: 0.5) }
            case .notReady, .noArrows: light.impactOccurred(intensity: 0.3)
            case .relic, .warp: medium.impactOccurred()
            default: break
            }
        }
    }
}
