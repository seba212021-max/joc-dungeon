import Foundation

public extension Bitmap {
    /// PNG necomprimat (blocuri „stored”), suficient pentru previzualizări și unelte.
    func png() -> Data {
        var raw = [UInt8](); raw.reserveCapacity(height * (width * 4 + 1))
        for y in 0..<height { raw.append(0); raw += data[(y * width * 4)..<((y + 1) * width * 4)] }
        var z: [UInt8] = [0x78, 0x01]; var i = 0
        while i < raw.count { let n = min(65535, raw.count - i); z.append(i + n == raw.count ? 1 : 0); z += [UInt8(n & 255), UInt8(n >> 8), UInt8(~n & 255), UInt8((~n >> 8) & 255)]; z += raw[i..<(i + n)]; i += n }
        var a: UInt32 = 1, b: UInt32 = 0; for v in raw { a = (a + UInt32(v)) % 65521; b = (b + a) % 65521 }
        z += be(b << 16 | a)
        var out: [UInt8] = [137, 80, 78, 71, 13, 10, 26, 10]
        out += chunk("IHDR", be(UInt32(width)) + be(UInt32(height)) + [8, 6, 0, 0, 0]); out += chunk("IDAT", z); out += chunk("IEND", [])
        return Data(out)
    }
    private func be(_ v: UInt32) -> [UInt8] { [UInt8(v >> 24), UInt8(v >> 16 & 255), UInt8(v >> 8 & 255), UInt8(v & 255)] }
    private func chunk(_ t: String, _ d: [UInt8]) -> [UInt8] { let body = Array(t.utf8) + d; return be(UInt32(d.count)) + body + be(Self.crc(body)) }
    private static let table: [UInt32] = (0..<256).map { n in var c = UInt32(n); for _ in 0..<8 { c = c & 1 != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1 }; return c }
    private static func crc(_ d: [UInt8]) -> UInt32 { var c: UInt32 = 0xFFFFFFFF; for b in d { c = table[Int((c ^ UInt32(b)) & 255)] ^ (c >> 8) }; return c ^ 0xFFFFFFFF }
}
