import Foundation
import VatraCore
#if canImport(ImageIO)
import CoreGraphics
import ImageIO
#endif

/// Imaginile ceasului, pregătite la build: un antet JSON și câteva bucăți de date.
public struct Pack: Sendable {
    public var head = Data(), blobs: [Data] = []
    static let magic = Array("VTR1".utf8)
    public func encoded() -> Data {
        var o = Data(Self.magic); func u32(_ n: Int) { withUnsafeBytes(of: UInt32(n).littleEndian) { o.append(contentsOf: $0) } }
        u32(blobs.count + 1); for b in [head] + blobs { u32(b.count) }; for b in [head] + blobs { o.append(b) }
        return o
    }
    public init() {}
    public init?(_ d: Data) {
        let b = [UInt8](d); guard b.count > 8, Array(b[0..<4]) == Self.magic else { return nil }
        func u32(_ i: Int) -> Int { Int(b[i]) | Int(b[i + 1]) << 8 | Int(b[i + 2]) << 16 | Int(b[i + 3]) << 24 }
        let n = u32(4); var at = 8 + n * 4, out: [Data] = []; guard n > 0, n < 64, b.count >= at else { return nil }
        for k in 0..<n { let l = u32(8 + k * 4); guard at + l <= b.count else { return nil }; out.append(Data(b[at..<(at + l)])); at += l }
        head = out[0]; blobs = Array(out.dropFirst())
    }

    /// Primul octet spune cum e strânsă bucata: 0 = deloc, 1 = LZFSE.
    static func squeeze(_ b: [UInt8]) -> Data {
        #if canImport(ImageIO)
        if let z = try? (Data(b) as NSData).compressed(using: .lzfse) as Data { return Data([1]) + z }
        #endif
        return Data([0]) + Data(b)
    }
    static func expand(_ d: Data) -> [UInt8]? {
        guard let k = d.first else { return nil }; let r = d.dropFirst()
        if k == 0 { return [UInt8](r) }
        #if canImport(ImageIO)
        return (try? (Data(r) as NSData).decompressed(using: .lzfse) as Data).map { [UInt8]($0) }
        #else
        return nil
        #endif
    }
    /// Imagine fără transparență: JPEG pe Apple (0 = brut, 2 = JPEG).
    static func photo(_ b: Bitmap, quality: Double) -> Data {
        #if canImport(ImageIO)
        if let p = CGDataProvider(data: Data(b.data) as CFData), let c = CGImage(width: b.width, height: b.height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: b.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: p, decode: nil, shouldInterpolate: false, intent: .defaultIntent) {
            let o = NSMutableData(); if let w = CGImageDestinationCreateWithData(o, "public.jpeg" as CFString, 1, nil) { CGImageDestinationAddImage(w, c, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary); if CGImageDestinationFinalize(w) { return Data([2]) + (o as Data) } }
        }
        #endif
        return Data([0]) + Data(b.data)
    }
    static func photo(_ d: Data, _ w: Int, _ h: Int) -> Bitmap? {
        guard let k = d.first else { return nil }; var b = Bitmap(w, h)
        if k == 0 { b.data = [UInt8](d.dropFirst()); return b.data.count == w * h * 4 ? b : nil }
        #if canImport(ImageIO)
        guard let s = CGImageSourceCreateWithData(Data(d.dropFirst()) as CFData, nil), let c = CGImageSourceCreateImageAtIndex(s, 0, nil), c.width == w, c.height == h else { return nil }
        let ok = b.data.withUnsafeMutableBytes { p -> Bool in
            guard let g = CGContext(data: p.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
            g.draw(c, in: CGRect(x: 0, y: 0, width: w, height: h)); return true
        }
        guard ok else { return nil }; for i in stride(from: 3, to: b.data.count, by: 4) { b.data[i] = 255 }; return b
        #else
        return nil
        #endif
    }

    // MARK: Paletă
    /// Cel mult 255 de culori alese prin tăierea cutiei celei mai întinse; indicele 0 e transparent.
    static func palette(_ b: Bitmap) -> (colors: [UInt8], index: [UInt8]) {
        var bins: [UInt32: (n: Int, s: SIMD4<Int>)] = [:]
        for i in stride(from: 0, to: b.data.count, by: 4) where b.data[i + 3] > 3 {
            let k = UInt32(b.data[i] >> 2) << 18 | UInt32(b.data[i + 1] >> 2) << 12 | UInt32(b.data[i + 2] >> 2) << 6 | UInt32(b.data[i + 3] >> 2)
            let v = SIMD4(Int(b.data[i]), Int(b.data[i + 1]), Int(b.data[i + 2]), Int(b.data[i + 3])); if let q = bins[k] { bins[k] = (q.n + 1, q.s &+ v) } else { bins[k] = (1, v) }
        }
        struct Item { var key: UInt32, n: Int, v: SIMD4<Int> }
        let items = bins.map { Item(key: $0.key, n: $0.value.n, v: $0.value.s / $0.value.n) }.sorted { $0.key < $1.key }
        // o cutie = elementele ei, axa cea mai întinsă și cât de mult greșește
        struct Box { var l: [Item], axis = 0, cost = 0.0
            init(_ l: [Item]) { self.l = l; var lo = SIMD4<Int>(repeating: 999), hi = SIMD4<Int>.zero, n = 0; for i in l { lo = pointwiseMin(lo, i.v); hi = pointwiseMax(hi, i.v); n += i.n }; let d = hi &- lo; axis = (0..<4).max { d[$0] < d[$1] }!; cost = l.count < 2 ? 0 : Double(d[axis]) * Double(n).squareRoot() }
        }
        var boxes = items.isEmpty ? [] : [Box(items)]
        while boxes.count < 255, let k = boxes.indices.max(by: { boxes[$0].cost < boxes[$1].cost }), boxes[k].cost > 0 {
            let a = boxes[k].axis, l = boxes[k].l.sorted { ($0.v[a], $0.key) < ($1.v[a], $1.key) }, total = l.reduce(0) { $0 + $1.n }; var s = 0, cut = 1
            for (i, x) in l.enumerated() { s += x.n; if s * 2 >= total { cut = min(l.count - 1, max(1, i + 1)); break } }
            boxes[k] = Box(Array(l[..<cut])); boxes.append(Box(Array(l[cut...])))
        }
        var colors = [UInt8](repeating: 0, count: 1024), where_: [UInt32: UInt8] = [:]
        for (k, x) in boxes.enumerated() { var s = SIMD4<Int>.zero, n = 0; for i in x.l { s &+= i.v &* i.n; n += i.n; where_[i.key] = UInt8(k + 1) }; for e in 0..<4 { colors[(k + 1) * 4 + e] = UInt8(s[e] / max(1, n)) } }
        var index = [UInt8](repeating: 0, count: b.width * b.height)
        for i in index.indices where b.data[i * 4 + 3] > 3 { let j = i * 4; index[i] = where_[UInt32(b.data[j] >> 2) << 18 | UInt32(b.data[j + 1] >> 2) << 12 | UInt32(b.data[j + 2] >> 2) << 6 | UInt32(b.data[j + 3] >> 2)] ?? 0 }
        return (colors, index)
    }
}

public extension Stage {
    /// Numele fișierului pentru o arenă; tutorialul are locul lui.
    static func file(_ zone: String, _ arena: Int?) -> String { arena.map { "scena-\(zone)-\($0)" } ?? "scena-lectie" }
    func packed() -> Data {
        var p = Pack(); p.head = try! JSONEncoder().encode(info)
        // relieful, la jumătate, ca trei imagini cenușii una sub alta: JPEG-ul nu mai amestecă planurile
        let w = info.width / 2, h = info.height / 2; var g = Bitmap(w, h * 3)
        for q in 0..<3 { for y in 0..<h { for x in 0..<w {
            var s = 0; for (i, j) in [(0, 0), (1, 0), (0, 1), (1, 1)] { let v = Int(relief.data[((y * 2 + j) * info.width + x * 2 + i) * 4 + q]); s = q == 2 ? max(s, v * 4) : s + v }
            let o = ((q * h + y) * w + x) * 4; for e in 0..<3 { g.data[o + e] = UInt8(s / 4) }; g.data[o + 3] = 255
        } } }
        var mask = [UInt8](repeating: 0, count: cutouts.width * cutouts.height); for i in mask.indices { mask[i] = cutouts.data[i * 4 + 3] }
        p.blobs = [Pack.photo(color, quality: 0.84), Pack.photo(g, quality: 0.8), Pack.squeeze(mask)]
        return p.encoded()
    }
    init?(packed d: Data) {
        guard let p = Pack(d), p.blobs.count == 3, let i = try? JSONDecoder().decode(Info.self, from: p.head), let c = Pack.photo(p.blobs[0], i.width, i.height), let g = Pack.photo(p.blobs[1], i.width / 2, i.height / 2 * 3), let m = Pack.expand(p.blobs[2]) else { return nil }
        let w = i.width / 2, h = i.height / 2; var r = Bitmap(w, h), o = Bitmap(Stage.sheet, max(8, m.count / Stage.sheet))
        for k in 0..<(w * h) { for q in 0..<3 { r.data[k * 4 + q] = g.data[(q * w * h + k) * 4] }; r.data[k * 4 + 3] = 255 }
        for q in i.pieces { for y in 0..<q.h { for x in 0..<q.w { let a = (q.y + y) * o.width + q.x + x; if m[a] > 0 { let b = ((q.by + y) * i.width + q.bx + x) * 4; for e in 0..<4 { o.data[a * 4 + e] = c.data[b + e] } } } } }
        self.init(color: c, relief: r, cutouts: o, info: i)
    }
}

public extension Sheet {
    static func file(_ name: String) -> String { "foaie-" + name }
    /// `exact` păstrează culorile întregi (eroul, ținut pe disc); altfel 255 de culori pe pagină.
    func packed(exact: Bool = false) -> Data {
        var p = Pack(); p.head = try! JSONEncoder().encode(info)
        p.blobs = pages.map { b in if exact { return Pack.squeeze(b.data) }; let (c, i) = Pack.palette(b); return Pack.squeeze(c + i) }
        return p.encoded()
    }
    init?(packed d: Data) {
        guard let p = Pack(d), let i = try? JSONDecoder().decode(Info.self, from: p.head), i.sizes.count == p.blobs.count else { return nil }
        info = i; pages = []
        for (s, z) in zip(i.sizes, p.blobs) {
            guard let q = Pack.expand(z) else { return nil }; let n = s[0] * s[1]; var b = Bitmap(s[0], s[1])
            if q.count == n * 4 { b.data = q } else {
                guard q.count == n + 1024 else { return nil }
                b.data.withUnsafeMutableBytes { o in q.withUnsafeBytes { q in let o = o.bindMemory(to: UInt32.self), c = q.baseAddress!.assumingMemoryBound(to: UInt32.self); for k in 0..<n { o[k] = c[Int(q[1024 + k])] } } }
            }
            pages.append(b)
        }
    }
}

public extension Bitmap {
    /// Culorile înmulțite dinainte cu alfa, cum le vrea placa video.
    func premultiplied() -> Bitmap {
        var o = self
        for i in stride(from: 0, to: data.count, by: 4) { let a = Int(data[i + 3]); if a == 255 { continue }; for q in 0..<3 { o.data[i + q] = UInt8(Int(data[i + q]) * a / 255) } }
        return o
    }
}
