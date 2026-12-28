import Foundation

/// Font pixelat 3×5, desenat manual, pentru cifrele de damage și etichete din lume.
public enum PixelFont {
    static let glyphs: [Character: [UInt8]] = [
        "0": [7, 5, 5, 5, 7], "1": [2, 6, 2, 2, 7], "2": [7, 1, 7, 4, 7], "3": [7, 1, 3, 1, 7], "4": [5, 5, 7, 1, 1], "5": [7, 4, 7, 1, 7], "6": [7, 4, 7, 5, 7], "7": [7, 1, 2, 2, 2], "8": [7, 5, 7, 5, 7], "9": [7, 5, 7, 1, 7],
        "+": [0, 2, 7, 2, 0], "-": [0, 0, 7, 0, 0], "!": [2, 2, 2, 0, 2], ".": [0, 0, 0, 0, 2], "%": [5, 1, 2, 4, 5], "k": [4, 5, 6, 6, 5],
        "E": [7, 4, 6, 4, 7], "S": [7, 4, 7, 1, 7], "C": [7, 4, 4, 4, 7], "H": [5, 5, 7, 5, 5], "I": [7, 2, 2, 2, 7], "V": [5, 5, 5, 5, 2], "A": [2, 5, 7, 5, 5], "B": [6, 5, 6, 5, 6], "L": [4, 4, 4, 4, 7], "O": [7, 5, 5, 5, 7], "T": [7, 2, 2, 2, 2], "D": [6, 5, 5, 5, 6], "U": [5, 5, 5, 5, 7], "N": [5, 7, 7, 7, 5], "R": [6, 5, 6, 5, 5], " ": [0, 0, 0, 0, 0],
    ]
    /// Pătrățele aprinse, în unități de pixel; x crește spre dreapta, y în sus.
    public static func pixels(_ s: String) -> (cells: [(Float, Float)], width: Float) {
        var out: [(Float, Float)] = [], x: Float = 0
        for c in s {
            if c == "V" { // V are cinci pixeli lățime, ca vârful să nu semene cu U
                for (r, row) in ["#...#", "#...#", ".#.#.", ".#.#.", "..#.."].enumerated() { for (b, q) in row.enumerated() where q == "#" { out.append((x + Float(b), Float(4 - r))) } }; x += 6; continue
            }
            let g = glyphs[c] ?? glyphs[" "]!; for r in 0..<5 { for b in 0..<3 where g[r] & (4 >> UInt8(b)) != 0 { out.append((x + Float(b), Float(4 - r))) } }; x += c == "." || c == "!" ? 3 : 4 }
        return (out, x - 1)
    }
}
