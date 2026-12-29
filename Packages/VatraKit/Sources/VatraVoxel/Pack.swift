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

    /// Unde începe și unde se termină fiecare bucată, fără să citească fișierul întreg.
    static func parts(_ d: Data) -> [Range<Int>]? {
        guard d.count > 8, Array(d.prefix(4)) == magic else { return nil }
        func u32(_ i: Int) -> Int { let k = d.startIndex + i; return Int(d[k]) | Int(d[k + 1]) << 8 | Int(d[k + 2]) << 16 | Int(d[k + 3]) << 24 }
        let n = u32(4); var at = 8 + n * 4, o: [Range<Int>] = []; guard n > 0, n < 64, d.count >= at else { return nil }
        for k in 0..<n { let l = u32(8 + k * 4); guard at + l <= d.count else { return nil }; o.append((d.startIndex + at)..<(d.startIndex + at + l)); at += l }
        return o
    }

    /// Primul octet spune cum e strânsă bucata: 0 = deloc, 1 = LZFSE, 3 = deflate (așa o lasă `scripts/pack-atlas.py`).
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
        return (try? (Data(r) as NSData).decompressed(using: k == 3 ? .zlib : .lzfse) as Data).map { [UInt8]($0) }
        #else
        return nil
        #endif
    }
    /// Imagine fără transparență: 0 = brut, 2 = orice format știut de sistem (JPEG și PNG din `scripts/pack-atlas.py`; watchOS nu citește WebP).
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
        var far = Bitmap(w, h); for y in 0..<h { for x in 0..<w { let v = deep.data[(y * 2 * info.width + x * 2) * 4], o = (y * w + x) * 4; for e in 0..<3 { far.data[o + e] = v }; far.data[o + 3] = 255 } }
        var mask = [UInt8](repeating: 0, count: cutouts.width * cutouts.height); for i in mask.indices { mask[i] = cutouts.data[i * 4 + 3] }
        p.blobs = [Pack.photo(color, quality: 0.84), Pack.photo(g, quality: 0.8), Pack.squeeze(mask), Pack.photo(far, quality: 0.95)]
        return p.encoded()
    }
    init?(packed d: Data) {
        guard let p = Pack(d), p.blobs.count == 4, let i = try? JSONDecoder().decode(Info.self, from: p.head), let c = Pack.photo(p.blobs[0], i.width, i.height), let g = Pack.photo(p.blobs[1], i.width / 2, i.height / 2 * 3), let m = Pack.expand(p.blobs[2]), let e = Pack.photo(p.blobs[3], i.width / 2, i.height / 2) else { return nil }
        let w = i.width / 2, h = i.height / 2; var r = Bitmap(w, h), o = Bitmap(Stage.sheet, max(8, m.count / Stage.sheet))
        for k in 0..<(w * h) { for q in 0..<3 { r.data[k * 4 + q] = g.data[(q * w * h + k) * 4] }; r.data[k * 4 + 3] = 255 }
        for q in i.pieces { for y in 0..<q.h { for x in 0..<q.w { let a = (q.y + y) * o.width + q.x + x; if m[a] > 0 { let b = ((q.by + y) * i.width + q.bx + x) * 4; for e in 0..<4 { o.data[a * 4 + e] = c.data[b + e] } } } } }
        self.init(color: c, relief: r, cutouts: o, deep: e, info: i)
    }
}

public extension Sheet {
    static func file(_ name: String) -> String { "foaie-" + name }
    /// Paginile așa cum sunt, ca un cadru să se poată citi de pe disc fără să se deschidă toată foaia.
    func packed() -> Data { var p = Pack(); p.head = try! JSONEncoder().encode(info); p.blobs = pages.map { Data([0]) + Data($0.data) }; return p.encoded() }
}
/// O foaie rămasă pe disc: în memorie stă doar lista cadrelor, iar imaginile se citesc pe rând.
public struct SheetFile: Sendable {
    public let info: Sheet.Info
    private let d: Data, parts: [Range<Int>]
    public init?(_ d: Data) {
        guard let p = Pack.parts(d), p.count > 1, let i = try? JSONDecoder().decode(Sheet.Info.self, from: d.subdata(in: p[0])) else { return nil }
        let l = Array(p.dropFirst())
        for f in Array(i.body.values) + Array(i.shadow.values) {
            guard f.w > 0, f.h > 0 else { return nil }
            if let n = f.n { guard let a = f.at, a >= 0, n > 0, a + n <= l[0].count else { return nil } }
            else { guard l.indices.contains(f.p), i.sizes.indices.contains(f.p), f.x >= 0, f.y >= 0, f.x + f.w <= i.sizes[f.p][0], f.y + f.h <= i.sizes[f.p][1], l[f.p].count == i.sizes[f.p][0] * i.sizes[f.p][1] * 4 + 1 else { return nil } }
        }
        info = i; self.d = d; parts = l
    }
    /// Imaginea unui cadru, cu alfa deja înmulțit.
    public func image(_ f: Sheet.Frame) -> Bitmap? {
        guard let n = f.n, let at = f.at else {
            var o = Bitmap(f.w, f.h); let W = info.sizes[f.p][0], s = parts[f.p].lowerBound + 1
            for y in 0..<f.h { let a = s + ((f.y + y) * W + f.x) * 4; o.data.replaceSubrange((y * f.w * 4)..<((y + 1) * f.w * 4), with: d[a..<(a + f.w * 4)]) }
            return o.premultiplied()
        }
        #if canImport(ImageIO)
        let a = parts[0].lowerBound + at
        if n > 5, d[a] == 4 { // culorile JPEG, apoi opacitatea fără pierderi
            let j = (0..<4).reduce(0) { $0 | Int(d[a + 1 + $1]) << (8 * $1) }; guard j > 0, j + 5 < n else { return nil }
            var c = Data([2]); c.append(d.subdata(in: (a + 5)..<(a + 5 + j)))
            guard var o = Pack.photo(c, f.w, f.h), let m = Pack.expand(d.subdata(in: (a + 5 + j)..<(a + n))), m.count == f.w * f.h else { return nil }
            for i in m.indices { let v = Int(m[i]); o.data[i * 4 + 3] = m[i]; if v < 255 { for q in 0..<3 { o.data[i * 4 + q] = UInt8(Int(o.data[i * 4 + q]) * v / 255) } } }
            return o
        }
        guard let s = CGImageSourceCreateWithData(d.subdata(in: a..<(a + n)) as CFData, nil), let c = CGImageSourceCreateImageAtIndex(s, 0, nil), c.width == f.w, c.height == f.h else { return nil }
        var o = Bitmap(f.w, f.h)
        let ok = o.data.withUnsafeMutableBytes { p -> Bool in
            guard let g = CGContext(data: p.baseAddress, width: f.w, height: f.h, bitsPerComponent: 8, bytesPerRow: f.w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            g.setBlendMode(.copy); g.draw(c, in: CGRect(x: 0, y: 0, width: f.w, height: f.h)); return true
        }
        return ok ? o : nil
        #else
        return nil
        #endif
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
