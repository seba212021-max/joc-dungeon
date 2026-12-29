// Rulează shaderele ceasului în SpriteKit adevărat, pe Mac, și compară rezultatul cu perechea Swift; apoi citește cadrele WebP cu ImageIO.
// Se compilează împreună cu App/Shared/Ceas/SafeShader.swift, ca main.swift. Argumente: <dosarul de la „vatra-tool shadere”> <dosarul pentru imagini> [foaie.vatra …]
import Foundation
import SpriteKit
import Metal
import ImageIO

struct Case: Decodable { let name, shader: String, w, h: Int, tex: [String: String], val: [String: [Float]], expect: String }
let dir = URL(fileURLWithPath: CommandLine.arguments[1]), out = URL(fileURLWithPath: CommandLine.arguments[2]); try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!
func say(_ s: String) { print(s); fflush(stdout) }
func image(_ u: URL) -> CGImage { let s = CGImageSourceCreateWithURL(u as CFURL, nil)!; let i = CGImageSourceCreateImageAtIndex(s, 0, nil)!; return i.copy(colorSpace: sRGB) ?? i }
func pixels(_ i: CGImage) -> [UInt8] {
    var b = [UInt8](repeating: 0, count: i.width * i.height * 4)
    b.withUnsafeMutableBytes { p in let g = CGContext(data: p.baseAddress, width: i.width, height: i.height, bitsPerComponent: 8, bytesPerRow: i.width * 4, space: sRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!; g.draw(i, in: CGRect(x: 0, y: 0, width: i.width, height: i.height)) }
    return b
}
func texture(_ n: String) -> SKTexture { let t = SKTexture(cgImage: image(dir.appendingPathComponent(n))); t.filteringMode = n.hasPrefix("zgomot") || n.hasPrefix("ziduri") ? .linear : .nearest; return t }
/// Ca în aplicație: valorile se creează goale și se umplu după ce shaderul există.
func fill(_ u: SKUniform, _ v: [Float]) {
    let n = uniform(u.name, v); switch v.count { case 1: u.floatValue = n.floatValue; case 2: u.vectorFloat2Value = n.vectorFloat2Value; case 3: u.vectorFloat3Value = n.vectorFloat3Value; case 16: u.matrixFloat4x4Value = n.matrixFloat4x4Value; default: u.vectorFloat4Value = n.vectorFloat4Value }
}
func uniform(_ k: String, _ v: [Float]) -> SKUniform {
    switch v.count {
    case 1: SKUniform(name: k, float: v[0])
    case 2: SKUniform(name: k, vectorFloat2: SIMD2(v[0], v[1]))
    case 3: SKUniform(name: k, vectorFloat3: SIMD3(v[0], v[1], v[2]))
    case 16: SKUniform(name: k, matrixFloat4x4: matrix_float4x4(columns: (SIMD4(v[0], v[1], v[2], v[3]), SIMD4(v[4], v[5], v[6], v[7]), SIMD4(v[8], v[9], v[10], v[11]), SIMD4(v[12], v[13], v[14], v[15]))))
    default: SKUniform(name: k, vectorFloat4: SIMD4(v[0], v[1], v[2], v[3]))
    }
}
let gpu = MTLCreateSystemDefaultDevice()!, queue = gpu.makeCommandQueue()!; say("placa: \(gpu.name)")
/// Desenează un caz și întoarce pixelii, de sus în jos.
func draw(_ c: Case, _ source: String, _ val: [String: [Float]]) -> [UInt8] {
    let all = val.filter { $0.key.hasPrefix("u_") }.map { ($0.value, uniform($0.key, [Float](repeating: 0, count: $0.value.count))) }, list = c.tex.filter { $0.key != "u_texture" }.map { SKUniform(name: $0.key, texture: texture($0.value)) } + all.map(\.1)
    let at = val.filter { $0.key.hasPrefix("a_") }, names = at.map { SKAttribute(name: $0.key, type: [1: .float, 2: .vectorFloat2, 3: .vectorFloat3][$0.value.count] ?? .vectorFloat4) }
    let sh: SKShader; if ProcessInfo.processInfo.environment["SIMPLU"] != nil { sh = SKShader(source: source, uniforms: list); sh.attributes = names } else { sh = SKShader.safe(source, list, names) }; for (v, u) in all { fill(u, v) }
    let n = SKSpriteNode(color: .white, size: CGSize(width: c.w, height: c.h)); if let t = c.tex["u_texture"] { n.texture = texture(t) }
    n.size = CGSize(width: c.w, height: c.h); n.anchorPoint = .zero; n.shader = sh
    for (k, v) in at { n.setValue(v.count == 1 ? SKAttributeValue(float: v[0]) : v.count == 2 ? SKAttributeValue(vectorFloat2: SIMD2(v[0], v[1])) : v.count == 3 ? SKAttributeValue(vectorFloat3: SIMD3(v[0], v[1], v[2])) : SKAttributeValue(vectorFloat4: SIMD4(v[0], v[1], v[2], v[3])), forAttribute: k) }
    let s = SKScene(size: CGSize(width: c.w, height: c.h)); s.scaleMode = .fill; s.backgroundColor = .black; s.addChild(n)
    let r = SKRenderer(device: gpu); r.scene = s; r.update(atTime: 0)
    let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: c.w, height: c.h, mipmapped: false); d.usage = [.renderTarget, .shaderRead]; d.storageMode = .shared; let t = gpu.makeTexture(descriptor: d)!
    let p = MTLRenderPassDescriptor(); p.colorAttachments[0].texture = t; p.colorAttachments[0].loadAction = .clear; p.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1); p.colorAttachments[0].storeAction = .store
    // de câteva ori: SpriteKit poate compila shaderul în fundal
    for k in 0..<4 { let b = queue.makeCommandBuffer()!; r.update(atTime: Double(k) / 30); r.render(withViewport: CGRect(x: 0, y: 0, width: c.w, height: c.h), commandBuffer: b, renderPassDescriptor: p); b.commit(); b.waitUntilCompleted(); if k == 0 { Thread.sleep(forTimeInterval: 0.5) } }
    var o = [UInt8](repeating: 0, count: c.w * c.h * 4); t.getBytes(&o, bytesPerRow: c.w * 4, from: MTLRegionMake2D(0, 0, c.w, c.h), mipmapLevel: 0); for i in stride(from: 0, to: o.count, by: 4) { o.swapAt(i, i + 2); o[i + 3] = 255 }; return o
}
func diff(_ a: [UInt8], _ b: [UInt8]) -> (Double, Double) { var s = 0, far = 0, n = 0; for i in 0..<a.count where i % 4 != 3 { let d = abs(Int(a[i]) - Int(b[i])); s += d; n += 1; if d > 24 { far += 1 } }; return (Double(s) / Double(n), 100 * Double(far) / Double(n)) }
func save(_ o: [UInt8], _ w: Int, _ h: Int, _ n: String) { let i = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: sRGB, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: CGDataProvider(data: Data(o) as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!; let d = CGImageDestinationCreateWithURL(out.appendingPathComponent(n + ".png") as CFURL, "public.png" as CFString, 1, nil)!; CGImageDestinationAddImage(d, i, nil); CGImageDestinationFinalize(d) }

var bad = 0
for c in try! JSONDecoder().decode([Case].self, from: Data(contentsOf: dir.appendingPathComponent("cazuri.json"))) {
    let src = try! String(contentsOf: dir.appendingPathComponent(c.shader + ".glsl"), encoding: .utf8), o = draw(c, src, c.val), e = pixels(image(dir.appendingPathComponent(c.expect))), (m, f) = diff(o, e), ok = m < 3 && f < 4
    if !ok { bad += 1; save(o, c.w, c.h, "spritekit-" + c.name) }
    var raw = ""; if !ok, let t = c.tex["u_texture"] { raw = String(format: ", față de imaginea neluminată %.2f", diff(o, pixels(image(dir.appendingPathComponent(t)))).0) }
    say("\(ok ? "ok   " : "DIFERĂ") \(c.name) medie \(String(format: "%.2f", m)) departe \(String(format: "%.2f", f))%\(raw)")
}
// cadrele: fiecare trebuie să se poată citi, cu mărimea ei
struct Frame: Decodable { let w, h: Int, at: Int?, n: Int? }; struct Info: Decodable { let body, shadow: [Int: Frame] }
for p in CommandLine.arguments.dropFirst(3) {
    let d = try! Data(contentsOf: URL(fileURLWithPath: p)); func u(_ i: Int) -> Int { (0..<4).reduce(0) { $0 | Int(d[i + $1]) << (8 * $1) } }
    let n = u(4), start = 8 + 4 * n, head = u(8), i = try! JSONDecoder().decode(Info.self, from: d[start..<(start + head)]), base = start + head; var fail = 0, all = 0, empty = 0, why = ""; let t = Date()
    for f in Array(i.body.values) + Array(i.shadow.values) {
        guard let at = f.at, let k = f.n else { continue }; all += 1
        guard let s = CGImageSourceCreateWithData(d.subdata(in: (base + at)..<(base + at + k)) as CFData, nil), let c = CGImageSourceCreateImageAtIndex(s, 0, nil) else { fail += 1; why = "nu se deschide"; continue }
        if c.width != f.w || c.height != f.h { fail += 1; why = "\(c.width)x\(c.height) în loc de \(f.w)x\(f.h)"; continue }
        let q = pixels(c); if !stride(from: 3, to: q.count, by: 4).contains(where: { q[$0] > 0 }) { empty += 1 }
    }
    if fail + empty > 0 { bad += 1 }; say("\(fail + empty > 0 ? "DIFERĂ" : "ok   ") \((p as NSString).lastPathComponent): \(all) cadre, \(fail) necitite, \(empty) goale \(why), \(String(format: "%.2f", Date().timeIntervalSince(t) * 1000 / Double(max(1, all)))) ms pe cadru")
}
exit(bad > 0 ? 1 : 0)
