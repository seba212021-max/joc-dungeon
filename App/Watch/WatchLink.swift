import Foundation
import WatchConnectivity
import VatraCore

/// Legătura cu telefonul. Ceasul trimite doar evenimente; starea oficială vine de la telefon.
final class WatchLink: NSObject, WCSessionDelegate {
    var onSave: ((SaveGame) -> Void)?, pending: (() -> [SyncEvent])?
    func activate() { guard WCSession.isSupported() else { return }; WCSession.default.delegate = self; WCSession.default.activate() }

    /// Evenimentele noi intră în coada sistemului, care le livrează și cu aplicația închisă.
    func queue(_ e: [SyncEvent]) {
        guard !e.isEmpty, WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
        for part in stride(from: 0, to: e.count, by: 80).map({ Array(e[$0..<min($0 + 80, e.count)]) }) {
            if let d = Wire.pack(part) { WCSession.default.transferUserInfo([Wire.events: d]) }
        }
        nudge(e)
    }
    /// Cu telefonul aproape, calea directă e mai rapidă. Dublurile sunt ignorate de telefon.
    private func nudge(_ e: [SyncEvent]) {
        guard WCSession.default.isReachable, let d = Wire.pack(Array(e.prefix(80))) else { return }
        WCSession.default.sendMessage([Wire.events: d], replyHandler: nil, errorHandler: nil)
    }
    /// Retrimite tot ce nu a fost confirmat, dacă sistemul nu mai are nimic pe drum.
    func resend() {
        DispatchQueue.main.async {
            guard WCSession.isSupported(), WCSession.default.activationState == .activated, let e = self.pending?(), !e.isEmpty else { return }
            if WCSession.default.outstandingUserInfoTransfers.isEmpty { self.queue(e) } else { self.nudge(e) }
        }
    }
    private func take(_ m: [String: Any]) {
        guard let d = m[Wire.save] as? Data, let s = Wire.unpackSave(d) else { return }
        DispatchQueue.main.async { self.onSave?(s) }
    }
    func session(_ s: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) { take(s.receivedApplicationContext); resend() }
    func sessionReachabilityDidChange(_ s: WCSession) { if s.isReachable { resend() } }
    func session(_ s: WCSession, didReceiveApplicationContext m: [String: Any]) { take(m) }
    func session(_ s: WCSession, didReceiveMessage m: [String: Any]) { take(m) }
    func session(_ s: WCSession, didReceiveUserInfo m: [String: Any] = [:]) { take(m) }
}
