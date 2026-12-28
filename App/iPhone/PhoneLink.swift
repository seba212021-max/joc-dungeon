import Foundation
import WatchConnectivity
import VatraCore

/// Legătura cu ceasul. Telefonul trimite starea oficială; ceasul trimite evenimente cu ID unic.
final class PhoneLink: NSObject, WCSessionDelegate {
    var onEvents: (([SyncEvent]) -> Void)?, currentSave: (() -> SaveGame?)?
    /// Starea legăturii, pentru jurnalul probelor.
    private var trouble = ""
    /// Pentru probe: telefonul se poartă ca și cum ar fi departe de ceas și doar numără ce a ratat.
    var deaf = false, missed = 0
    var status: String { let w = WCSession.default; return "activare \(w.activationState.rawValue), împerecheat \(w.isPaired), ceas instalat \(w.isWatchAppInstalled), aproape \(w.isReachable) \(trouble)" }
    func activate() { guard WCSession.isSupported() else { return }; WCSession.default.delegate = self; WCSession.default.activate() }
    func push(_ s: SaveGame) {
        guard WCSession.isSupported(), !deaf else { return }
        let w = WCSession.default
        guard w.activationState == .activated, w.isPaired, w.isWatchAppInstalled, let d = Wire.pack(s) else { return }
        do { try w.updateApplicationContext([Wire.save: d]) } catch { trouble = "\(error)"; NSLog("VATRA legătură: %@", "\(error)") } // doar ultima stare contează
        if w.isReachable { w.sendMessage([Wire.save: d], replyHandler: nil, errorHandler: nil) }
    }
    func pushCurrent() { DispatchQueue.main.async { if let s = self.currentSave?() { self.push(s) } } }
    private func take(_ m: [String: Any]) {
        guard let d = m[Wire.events] as? Data, let e = Wire.unpackEvents(d), !e.isEmpty else { return }
        DispatchQueue.main.async { if self.deaf { self.missed += e.count } else { self.onEvents?(e) } }
    }
    func session(_ s: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) { take(s.receivedApplicationContext); pushCurrent() }
    func sessionDidBecomeInactive(_ s: WCSession) {}
    func sessionDidDeactivate(_ s: WCSession) { s.activate() }
    func sessionWatchStateDidChange(_ s: WCSession) { pushCurrent() }
    func sessionReachabilityDidChange(_ s: WCSession) { if s.isReachable { pushCurrent() } }
    func session(_ s: WCSession, didReceiveUserInfo m: [String: Any] = [:]) { take(m) }
    func session(_ s: WCSession, didReceiveApplicationContext m: [String: Any]) { take(m) }
    func session(_ s: WCSession, didReceiveMessage m: [String: Any]) { take(m) }
}
