import SwiftUI
import UIKit
import VatraCore
import VatraVoxel

extension Bitmap {
    var cgImage: CGImage? {
        guard let p = CGDataProvider(data: Data(data) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue), provider: p, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}

/// Iconițe randate o singură dată din modelele voxel.
enum IconCache {
    private static let cache = NSCache<NSString, UIImage>()
    static func image(_ key: String, _ make: () -> Bitmap) -> UIImage {
        if let i = cache.object(forKey: key as NSString) { return i }
        let i = make().cgImage.map { UIImage(cgImage: $0) } ?? UIImage()
        cache.setObject(i, forKey: key as NSString)
        return i
    }
    static func item(_ i: Item) -> UIImage { let d = i.definition(), u = i.rarity >= .unic; return image("i-\(d.id)-\(u)") { Icons.item(d, unic: u, size: 128) } }
    static func relic(_ id: String) -> UIImage { image("r-\(id)") { Icons.relic(id, size: 128) } }
    static func rune(_ id: String) -> UIImage { image("u-\(id)") { Icons.rune(id) } }
    static func sign(_ k: Int) -> UIImage { image("n-\(k)") { Icons.sign(k) } }
    static func symbol(_ id: String) -> UIImage { image("s-\(id)") { Icons.symbol(id, size: 96) } }
    static func depths(_ w: Int, _ h: Int) -> UIImage { image("depths-\(w)-\(h)") { DepthMap.image(w, h) } }
    static func portrait(_ id: String) -> UIImage { image("p-\(id)") { Icons.portrait(id, size: 128) } }
    static func boss(_ id: String) -> UIImage { image("b-\(id)") { Icons.boss(id, size: 200) } }
    static func hero(_ l: Loadout) -> UIImage { image("h-\(l.armor.def)-\(l.melee.def)-\(min(5, l.rebirths))") { Icons.hero(l, size: 420) } }
    /// Portret mic, pentru ceas.
    static func small(_ l: Loadout) -> UIImage { image("s-\(l.armor.def)-\(l.melee.def)-\(min(5, l.rebirths))") { Icons.hero(l, size: 130) } }
    /// Pregătește iconițele în fundal, ca meniurile să se deschidă imediat.
    static func warmUp() {
        DispatchQueue.global(qos: .utility).async {
            let d = GameData.shared
            Icons.symbolIDs.forEach { _ = symbol($0) }; UIArt.Frame.allCases.forEach { _ = Art.image($0) }
            d.runes.forEach { _ = rune($0.id) }; d.relics.forEach { _ = relic($0.id) }; _ = relic("potiune")
            for i in d.items { for r in [Rarity.comun, .unic] { _ = item(Item(id: "", def: i.id, rarity: r, power: 1)) } }
            d.bosses.forEach { _ = boss($0.id); _ = portrait($0.id) }
        }
    }
}
extension Rarity {
    var color: Color { switch self { case .comun: Color(red: 0.72, green: 0.78, blue: 0.86); case .rar: Color(red: 0.36, green: 0.69, blue: 1); case .unic: Color(red: 1, green: 0.63, blue: 0.2); case .mitic: Color(red: 1, green: 0.47, blue: 0.82) } }
}
