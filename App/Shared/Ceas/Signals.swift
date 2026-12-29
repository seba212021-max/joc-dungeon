import Foundation
#if os(watchOS)
import WatchKit
#else
import UIKit
#endif

/// Semnalele simțite la mână, de la cel mai slab la cel mai important.
enum Buzz: Int { case tick, ready, step, start, hurt, rare, perfect, danger, boss, win, lose }

/// Singurul loc care pornește vibrații. watchOS taie o vibrație când vine alta, deci cea importantă are prioritate, iar cele dese se răresc.
@MainActor final class Signals {
    private var last = Buzz.tick, until = 0.0
    var enabled = true
    func play(_ b: Buzz) {
        let now = ProcessInfo.processInfo.systemUptime
        guard enabled, now >= until || b.rawValue > last.rawValue else { return }
        last = b; until = now + (b == .tick ? 0.06 : b == .danger ? 0.15 : b.rawValue > Buzz.danger.rawValue ? 0.45 : 0.25) // după semn, lovitura și rostogolirea trebuie să se simtă
        #if os(watchOS)
        let h: WKHapticType = switch b { case .tick, .ready: .click; case .step: .directionDown; case .start: .start; case .hurt: .stop; case .rare: .notification; case .perfect: .retry; case .danger: .directionUp; case .boss: .start; case .win: .success; case .lose: .failure }
        WKInterfaceDevice.current().play(h)
        #else
        switch b {
        case .tick, .ready: UISelectionFeedbackGenerator().selectionChanged()
        case .step, .start: UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .hurt: UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        case .perfect, .danger, .rare, .boss: UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        case .win: UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .lose: UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
        #endif
    }
}
