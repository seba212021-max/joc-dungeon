import Foundation
import VatraCore

/// Formatul mesajelor WatchConnectivity. Salvarea merge comprimată, evenimentele ca listă.
enum Wire {
    static let save = "salvare", events = "evenimente"
    static func pack(_ s: SaveGame) -> Data? { (try? JSONEncoder().encode(s)).flatMap { try? ($0 as NSData).compressed(using: .zlib) as Data } }
    static func unpackSave(_ d: Data) -> SaveGame? { (try? (d as NSData).decompressed(using: .zlib) as Data).flatMap { try? Migration.decode($0) } }
    static func pack(_ e: [SyncEvent]) -> Data? { try? JSONEncoder().encode(e) }
    static func unpackEvents(_ d: Data) -> [SyncEvent]? { try? JSONDecoder().decode([SyncEvent].self, from: d) }
}
