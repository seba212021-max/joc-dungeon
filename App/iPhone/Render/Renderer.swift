import Metal
import MetalKit
import VatraCore
import VatraVoxel

/// Rendererul Metal: umbre, lume, contururi, instanțe, siluete, efecte, bloom și gradare.
/// Pe Ultra are în plus relief, bălți, torțe cu umbre, ocluzie, aer luminat, reflexii și o rezoluție care urcă până la limita telefonului.
final class Renderer {
    let device: MTLDevice
    private let queue: MTLCommandQueue
    /// Stările de desen ale unui nivel. Se compilează abia când nivelul e folosit.
    private struct Kit { let world, main, melting, line, ghost, blend, additive: MTLRenderPipelineState }
    /// `-aer 0…2` la pornire, doar pentru capturi de comparație.
    private static let haze: Float? = UserDefaults.standard.object(forKey: "aer") == nil ? nil : UserDefaults.standard.float(forKey: "aer")
    private struct Grand { let torch, space, smooth, down, up, compose: MTLRenderPipelineState }
    private var kits: [Bool: Kit] = [:], grand: Grand?
    private let shadow, bright, blur, compose: MTLRenderPipelineState
    private let library: MTLLibrary, pixelFormat: MTLPixelFormat
    private let depthWrite, depthRead, depthGreater: MTLDepthStencilState
    private let colors, surfaces: MTLTexture
    private let libVertices, libIndices: MTLBuffer
    private var meshRange: [(vertex: Int, index: Int, count: Int)] = []
    private let frames = DispatchSemaphore(value: 3)
    private var slot = 0
    private var instanceBuffers: [MTLBuffer] = [], fxBuffers: [MTLBuffer] = []
    private let identity: MTLBuffer
    private struct ChunkBuffer { var revision: Int, vertices: MTLBuffer, indices: MTLBuffer, count: Int }
    private var chunkBuffers: [Int: ChunkBuffer] = [:], world: ObjectIdentifier?
    private var shadowMap: MTLTexture?, color: MTLTexture?, resolved: MTLTexture?, depth: MTLTexture?, half: [MTLTexture] = []
    private var geometry: MTLTexture?, geometryResolved: MTLTexture?, torchMap: MTLTexture?, space: [MTLTexture] = [], glow: [MTLTexture] = []
    private var targetKey = ""
    private static let samples = 4, maxInstances = 13_000, torchSide = 2048
    /// Timpul ultimului cadru pe placa video, scris de firul ei.
    private final class Meter: @unchecked Sendable { private let lock = NSLock(); private var ms = 0.0; func put(_ v: Double) { lock.lock(); ms = v; lock.unlock() }; func take() -> Double { lock.lock(); defer { ms = 0; lock.unlock() }; return ms } }
    private let meter = Meter()
    private var governor = ScaleGovernor(.high, fps: 60), governed = ""
    /// Pentru afișarea din Setări: rezoluția folosită și timpul plăcii video.
    private(set) var pixels = (0, 0)
    var gpuTime: Double { governor.gpu }
    /// Ritmul cerut; capturile stau la rezoluția nativă.
    var fps = 60, steady = false

    enum Failure: Error { case unavailable(String) }

    init(device: MTLDevice, pixelFormat: MTLPixelFormat) throws {
        self.device = device
        guard let q = device.makeCommandQueue() else { throw Failure.unavailable("coada de comenzi") }
        queue = q
        let lib = try device.makeLibrary(source: Shaders.source, options: nil)
        library = lib; self.pixelFormat = pixelFormat
        shadow = try Self.pipe(device, lib, "v_shadow", nil, .invalid, depth: true, samples: 1)
        bright = try Self.pipe(device, lib, "v_quad", "f_bright", Self.hdr, depth: false, samples: 1)
        blur = try Self.pipe(device, lib, "v_quad", "f_blur", Self.hdr, depth: false, samples: 1)
        compose = try Self.pipe(device, lib, "v_quad", "f_final", pixelFormat, depth: false, samples: 1)
        func ds(_ c: MTLCompareFunction, _ w: Bool) throws -> MTLDepthStencilState { let d = MTLDepthStencilDescriptor(); d.depthCompareFunction = c; d.isDepthWriteEnabled = w; guard let r = device.makeDepthStencilState(descriptor: d) else { throw Failure.unavailable("adâncime") }; return r }
        depthWrite = try ds(.lessEqual, true); depthRead = try ds(.lessEqual, false); depthGreater = try ds(.greater, false)

        // texturi generate din cod, cu mip-uri făcute pe procesor
        func array(_ px: (Textures.Slice) -> [UInt8]) throws -> MTLTexture {
            let n = Textures.size, td = MTLTextureDescriptor(), levels = 6
            td.textureType = .type2DArray; td.pixelFormat = .rgba8Unorm; td.width = n; td.height = n; td.arrayLength = Textures.count; td.mipmapLevelCount = levels; td.usage = .shaderRead
            guard let t = device.makeTexture(descriptor: td) else { throw Failure.unavailable("texturi") }
            for (k, slice) in Textures.all.enumerated() {
                var p = px(slice), w = n
                for m in 0..<levels {
                    p.withUnsafeBytes { t.replace(region: MTLRegionMake2D(0, 0, w, w), mipmapLevel: m, slice: k, withBytes: $0.baseAddress!, bytesPerRow: w * 4, bytesPerImage: w * w * 4) }
                    guard w > 1 else { break }
                    let h = w / 2; var o = [UInt8](repeating: 0, count: h * h * 4)
                    for y in 0..<h { for x in 0..<h { for c in 0..<4 { let a: Int = (y * 2 * w + x * 2) * 4 + c, b: Int = a + w * 4; var s: Int = Int(p[a]); s += Int(p[a + 4]); s += Int(p[b]); s += Int(p[b + 4]); o[(y * h + x) * 4 + c] = UInt8((s + 2) / 4) } } }
                    p = o; w = h
                }
            }
            return t
        }
        colors = try array(\.color); surfaces = try array(\.surface)

        // toate modelele într-un singur buffer
        var v: [Vertex] = [], idx: [UInt32] = []
        for m in ModelLibrary.shared.meshes { meshRange.append((v.count, idx.count, m.indices.count)); v += m.vertices; idx += m.indices }
        func buffer<T>(_ a: [T]) throws -> MTLBuffer { guard let b = a.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }) else { throw Failure.unavailable("memorie") }; return b }
        libVertices = try buffer(v); libIndices = try buffer(idx); identity = try buffer([Instance(.identity)])
        for _ in 0..<3 {
            guard let a = device.makeBuffer(length: Self.maxInstances * MemoryLayout<Instance>.stride, options: .storageModeShared), let b = device.makeBuffer(length: FXBudget.vertices * MemoryLayout<FXVertex>.stride, options: .storageModeShared) else { throw Failure.unavailable("memorie") }
            instanceBuffers.append(a); fxBuffers.append(b)
        }
    }

    // MARK: Stările de desen
    private enum Mix { case off, alpha, add }
    private static let hdr = MTLPixelFormat.rgba16Float
    /// `extra` = a doua imagine: `true` se scrie, `false` există, dar rămâne neatinsă, `nil` lipsește.
    private static func pipe(_ device: MTLDevice, _ lib: MTLLibrary, _ v: String, _ f: String?, _ format: MTLPixelFormat, depth: Bool, samples: Int, _ mix: Mix = .off, dissolve: Bool = false, ultra: Bool = false, world: Bool = false, extra: Bool? = nil) throws -> MTLRenderPipelineState {
        func fn(_ n: String) throws -> MTLFunction {
            let k = MTLFunctionConstantValues(); for (i, b) in [dissolve, ultra, world].enumerated() { var on = b; k.setConstantValue(&on, type: .bool, index: i) }
            return try lib.makeFunction(name: n, constantValues: k)
        }
        let d = MTLRenderPipelineDescriptor()
        d.label = f ?? v
        d.vertexFunction = try fn(v); if let f { d.fragmentFunction = try fn(f) }
        d.rasterSampleCount = samples
        if format != .invalid { d.colorAttachments[0].pixelFormat = format }
        if let extra { d.colorAttachments[1].pixelFormat = hdr; if !extra { d.colorAttachments[1].writeMask = [] } }
        if depth { d.depthAttachmentPixelFormat = .depth32Float }
        if mix != .off, let a = d.colorAttachments[0] {
            a.isBlendingEnabled = true
            a.sourceRGBBlendFactor = mix == .alpha ? .sourceAlpha : .one; a.destinationRGBBlendFactor = mix == .alpha ? .oneMinusSourceAlpha : .one
            a.sourceAlphaBlendFactor = .zero; a.destinationAlphaBlendFactor = .one
        }
        return try device.makeRenderPipelineState(descriptor: d)
    }
    private func kit(_ ultra: Bool) throws -> Kit {
        if let k = kits[ultra] { return k }
        let s = Self.samples, h = Self.hdr, off: Bool? = ultra ? false : nil, on: Bool? = ultra ? true : nil
        func p(_ v: String, _ f: String, _ m: Mix = .off, dissolve: Bool = false, world: Bool = false, extra: Bool?) throws -> MTLRenderPipelineState { try Self.pipe(device, library, v, f, h, depth: true, samples: s, m, dissolve: dissolve, ultra: ultra, world: world, extra: extra) }
        let main = try p("v_main", "f_main", extra: on)
        let k = Kit(world: ultra ? try p("v_main", "f_main", world: true, extra: on) : main, main: main, melting: try p("v_main", "f_main", dissolve: true, extra: on), line: try p("v_line", "f_line", extra: off), ghost: try p("v_main", "f_ghost", .alpha, extra: off), blend: try p("v_fx", "f_blend", .alpha, extra: off), additive: try p("v_fx", "f_add", .add, extra: off))
        kits[ultra] = k; return k
    }
    private func grandKit() throws -> Grand {
        if let g = grand { return g }
        func p(_ f: String, _ format: MTLPixelFormat, _ extra: Bool? = nil) throws -> MTLRenderPipelineState { try Self.pipe(device, library, "v_quad", f, format, depth: false, samples: 1, extra: extra) }
        let up = MTLRenderPipelineDescriptor(); up.label = "f_up"; up.vertexFunction = library.makeFunction(name: "v_quad"); up.fragmentFunction = library.makeFunction(name: "f_up"); up.colorAttachments[0].pixelFormat = Self.hdr
        if let a = up.colorAttachments[0] { a.isBlendingEnabled = true; a.sourceRGBBlendFactor = .one; a.destinationRGBBlendFactor = .one; a.sourceAlphaBlendFactor = .zero; a.destinationAlphaBlendFactor = .one }
        let g = Grand(torch: try Self.pipe(device, library, "v_torch", nil, .invalid, depth: true, samples: 1), space: try p("f_space", Self.hdr, true), smooth: try p("f_smooth", Self.hdr, true), down: try p("f_down", Self.hdr), up: try device.makeRenderPipelineState(descriptor: up), compose: try p("f_grand", pixelFormat))
        grand = g; return g
    }

    private func syncChunks(_ c: SceneComposer) {
        if world != ObjectIdentifier(c) { world = ObjectIdentifier(c); chunkBuffers.removeAll() }
        for (i, k) in c.chunks.enumerated() where chunkBuffers[i]?.revision != k.revision {
            let v = k.mesh.vertices.withUnsafeBytes { device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }
            let x = k.mesh.indices.withUnsafeBytes { device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }
            if let v, let x { chunkBuffers[i] = ChunkBuffer(revision: k.revision, vertices: v, indices: x, count: k.mesh.indices.count) }
        }
    }
    private func targets(_ w: Int, _ h: Int, _ q: Quality) {
        let key = "\(w)x\(h)-\(q.shadowSize)-\(q.ultra)"
        guard key != targetKey || color == nil else { return }
        targetKey = key
        func make(_ f: MTLPixelFormat, _ w: Int, _ h: Int, samples: Int = 1, transient: Bool = false) -> MTLTexture? {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: f, width: max(1, w), height: max(1, h), mipmapped: false)
            if samples > 1 { d.textureType = .type2DMultisample; d.sampleCount = samples }
            d.usage = transient ? .renderTarget : [.renderTarget, .shaderRead]
            #if targetEnvironment(simulator)
            d.storageMode = .private
            #else
            d.storageMode = transient ? .memoryless : .private
            #endif
            return device.makeTexture(descriptor: d)
        }
        color = make(.rgba16Float, w, h, samples: Self.samples, transient: true); depth = make(.depth32Float, w, h, samples: Self.samples, transient: true)
        resolved = make(.rgba16Float, w, h); half = [make(.rgba16Float, w / 4, h / 4), make(.rgba16Float, w / 4, h / 4)].compactMap { $0 }
        if shadowMap?.width != q.shadowSize { shadowMap = make(.depth32Float, q.shadowSize, q.shadowSize) }
        guard q.ultra else { geometry = nil; geometryResolved = nil; torchMap = nil; space = []; glow = []; return }
        geometry = make(.rgba16Float, w, h, samples: Self.samples, transient: true); geometryResolved = make(.rgba16Float, w, h)
        space = (0..<4).compactMap { _ in make(.rgba16Float, w / 2, h / 2) }; glow = (1...5).compactMap { make(.rgba16Float, w >> $0, h >> $0) }
        if torchMap == nil { torchMap = make(.depth32Float, Self.torchSide, Self.torchSide) }
    }

    func draw(_ f: RenderFrame, composer: SceneComposer, in view: MTKView) {
        let size = view.drawableSize; var q = composer.quality
        // nivelul care nu se poate pregăti cade pe Ridicată, nu oprește jocul
        var kit: Kit, big: Grand?
        do { kit = try self.kit(q.ultra); big = q.ultra ? try grandKit() : nil } catch { NSLog("VATRA renderer: %@", "\(error)"); guard q.ultra, let k = try? self.kit(false) else { return }; q = .high; kit = k; big = nil }
        let mode = "\(q.name)-\(q.shadowSize)-\(fps)"; if mode != governed { governed = mode; governor = ScaleGovernor(q, fps: fps) }
        let heat: Float; switch ProcessInfo.processInfo.thermalState { case .serious: heat = 0.6; case .critical: heat = 1; default: heat = 0 }
        if !steady { _ = governor.sample(meter.take(), heat: heat); if governor.rich { q = q.enriched } }
        guard size.width > 8, size.height > 8 else { return }
        frames.wait()
        guard let cmd = queue.makeCommandBuffer() else { frames.signal(); return }
        let sem = frames, meter = meter
        cmd.addCompletedHandler { b in meter.put((b.gpuEndTime - b.gpuStartTime) * 1000); sem.signal() }
        syncChunks(composer)
        let scale = CGFloat(steady ? q.scale : governor.scale), w = Int(size.width * scale), h = Int(size.height * scale); pixels = (w, h)
        targets(w, h, q)
        guard let color, let depth, let resolved, let shadowMap, half.count == 2 else { cmd.commit(); return }
        slot = (slot + 1) % 3
        let ib = instanceBuffers[slot], fb = fxBuffers[slot]
        var u = f.uniforms, x = UltraUniforms(f, quality: q, width: w, height: h); if let k = Self.haze { x.more.w = k }
        if q.ultra, geometry == nil || geometryResolved == nil || torchMap == nil || space.count < 4 || glow.count < 5 { cmd.commit(); return }

        // instanțe: întâi siluetele, apoi modelele
        var offset = 0
        let ptr = ib.contents().bindMemory(to: Instance.self, capacity: Self.maxInstances)
        func upload(_ b: [Batch]) -> [(mesh: Int, start: Int, count: Int, shadow: Bool, melt: Bool)] {
            b.compactMap { b in
                let n = min(b.instances.count, Self.maxInstances - offset); guard n > 0 else { return nil }
                b.instances.withUnsafeBufferPointer { (ptr + offset).update(from: $0.baseAddress!, count: n) }
                defer { offset += n }
                return (b.mesh, offset, n, b.castsShadow, b.instances.contains { $0.fx.y > 0 })
            }
        }
        let ghosts = upload(f.silhouettes), lines = upload(f.outlines), batches = upload(f.batches)
        let fp = fb.contents().bindMemory(to: FXVertex.self, capacity: FXBudget.vertices)
        let nb = min(f.blended.count, FXBudget.vertices), na = min(f.additive.count, FXBudget.vertices - nb)
        if nb > 0 { f.blended.withUnsafeBufferPointer { fp.update(from: $0.baseAddress!, count: nb) } }
        if na > 0 { f.additive.withUnsafeBufferPointer { (fp + nb).update(from: $0.baseAddress!, count: na) } }

        func drawChunks(_ e: MTLRenderCommandEncoder) {
            e.setVertexBuffer(identity, offset: 0, index: 1)
            for i in f.chunks { if let c = chunkBuffers[i] { e.setVertexBuffer(c.vertices, offset: 0, index: 0); e.drawIndexedPrimitives(type: .triangle, indexCount: c.count, indexType: .uint32, indexBuffer: c.indices, indexBufferOffset: 0) } }
        }
        func drawBatches(_ e: MTLRenderCommandEncoder, _ l: [(mesh: Int, start: Int, count: Int, shadow: Bool, melt: Bool)]) {
            for b in l {
                let m = meshRange[b.mesh]
                e.setVertexBuffer(libVertices, offset: m.vertex * MemoryLayout<Vertex>.stride, index: 0)
                e.setVertexBuffer(ib, offset: b.start * MemoryLayout<Instance>.stride, index: 1)
                e.drawIndexedPrimitives(type: .triangle, indexCount: m.count, indexType: .uint32, indexBuffer: libIndices, indexBufferOffset: m.index * 4, instanceCount: b.count)
            }
        }

        if q.shadows {
            let p = MTLRenderPassDescriptor()
            p.depthAttachment.texture = shadowMap; p.depthAttachment.loadAction = .clear; p.depthAttachment.storeAction = .store; p.depthAttachment.clearDepth = 1
            if let e = cmd.makeRenderCommandEncoder(descriptor: p) {
                e.setRenderPipelineState(shadow); e.setDepthStencilState(depthWrite); e.setCullMode(.none); e.setDepthBias(0.002, slopeScale: 1.5, clamp: 0.01)
                e.setVertexBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 2)
                drawChunks(e); drawBatches(e, batches.filter(\.shadow)); e.endEncoding()
            }
        }
        // hărțile torțelor, câte una pe sfert
        if let big, let torchMap, !f.torches.isEmpty {
            let p = MTLRenderPassDescriptor()
            p.depthAttachment.texture = torchMap; p.depthAttachment.loadAction = .clear; p.depthAttachment.storeAction = .store; p.depthAttachment.clearDepth = 1
            if let e = cmd.makeRenderCommandEncoder(descriptor: p) {
                e.setRenderPipelineState(big.torch); e.setDepthStencilState(depthWrite); e.setCullMode(.none); e.setDepthBias(0.001, slopeScale: 1.2, clamp: 0.01)
                e.setVertexBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 2)
                let side = Self.torchSide / 2
                for (k, t) in f.torches.prefix(q.torches).enumerated() {
                    e.setViewport(MTLViewport(originX: Double(k % 2 * side), originY: Double(k / 2 * side), width: Double(side), height: Double(side), znear: 0, zfar: 1)); e.setScissorRect(MTLScissorRect(x: k % 2 * side, y: k / 2 * side, width: side, height: side))
                    var m = t.viewProj; e.setVertexBytes(&m, length: MemoryLayout<Mat4>.stride, index: 3)
                    // doar ce e în raza torței
                    e.setVertexBuffer(identity, offset: 0, index: 1)
                    for i in f.chunks { let b = composer.chunks[i].mesh; guard b.lo.x < t.p.x + t.r, b.hi.x > t.p.x - t.r, b.lo.z < t.p.z + t.r, b.hi.z > t.p.z - t.r, let c = chunkBuffers[i] else { continue }; e.setVertexBuffer(c.vertices, offset: 0, index: 0); e.drawIndexedPrimitives(type: .triangle, indexCount: c.count, indexType: .uint32, indexBuffer: c.indices, indexBufferOffset: 0) }
                    drawBatches(e, zip(batches, f.batches.filter { !$0.instances.isEmpty }).compactMap { b, s in b.shadow && s.instances.contains { abs($0.m.r0.w - t.p.x) < t.r && abs($0.m.r2.w - t.p.z) < t.r } ? b : nil })
                }
                e.endEncoding()
            }
        }
        let p = MTLRenderPassDescriptor()
        if q.ultra { // înclinare, oglindire, adâncime: pentru ocluzie, aer și reflexii
            p.colorAttachments[1].texture = geometry; p.colorAttachments[1].resolveTexture = geometryResolved; p.colorAttachments[1].loadAction = .clear; p.colorAttachments[1].storeAction = .multisampleResolve
            p.colorAttachments[1].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 50)
        }
        p.colorAttachments[0].texture = color; p.colorAttachments[0].resolveTexture = resolved
        p.colorAttachments[0].loadAction = .clear; p.colorAttachments[0].storeAction = .multisampleResolve
        p.colorAttachments[0].clearColor = MTLClearColor(red: Double(u.abyss.x), green: Double(u.abyss.y), blue: Double(u.abyss.z), alpha: 0)
        p.depthAttachment.texture = depth; p.depthAttachment.loadAction = .clear; p.depthAttachment.storeAction = .dontCare; p.depthAttachment.clearDepth = 1
        if let e = cmd.makeRenderCommandEncoder(descriptor: p) {
            e.setFrontFacing(.counterClockwise)
            e.setVertexBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 2); e.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0)
            var lights = f.lights; if lights.isEmpty { lights = [PointLight(.zero, radius: 0.01, color: .zero, intensity: 0)] }
            lights.withUnsafeBytes { e.setFragmentBytes($0.baseAddress!, length: $0.count, index: 1) }
            e.setFragmentTexture(colors, index: 0); e.setFragmentTexture(shadowMap, index: 1); e.setFragmentTexture(surfaces, index: 2)
            if q.ultra { e.setFragmentBytes(&x, length: MemoryLayout<UltraUniforms>.stride, index: 2); e.setFragmentTexture(torchMap, index: 3) }
            let main = kit.main
            e.setRenderPipelineState(kit.world); e.setDepthStencilState(depthWrite); e.setCullMode(.back)
            drawChunks(e); e.setRenderPipelineState(main)
            if !ghosts.isEmpty { e.setRenderPipelineState(kit.ghost); e.setDepthStencilState(depthGreater); drawBatches(e, ghosts); e.setRenderPipelineState(main); e.setDepthStencilState(depthWrite) }
            // conturul: doar fețele din spate, umflate, sub model
            if !lines.isEmpty { e.setRenderPipelineState(kit.line); e.setCullMode(.front); drawBatches(e, lines); e.setCullMode(.back); e.setRenderPipelineState(main) }
            drawBatches(e, batches.filter { !$0.melt })
            let melt = batches.filter(\.melt); if !melt.isEmpty { e.setRenderPipelineState(kit.melting); drawBatches(e, melt) }
            e.setCullMode(.none); e.setDepthStencilState(depthRead)
            if nb > 0 { e.setRenderPipelineState(kit.blend); e.setVertexBuffer(fb, offset: 0, index: 0); e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: nb) }
            if na > 0 { e.setRenderPipelineState(kit.additive); e.setVertexBuffer(fb, offset: 0, index: 0); e.drawPrimitives(type: .triangle, vertexStart: nb, vertexCount: na) }
            e.endEncoding()
        }
        func full(_ state: MTLRenderPipelineState, from: [MTLTexture], to: MTLTexture, keep: Bool = false, _ setup: (MTLRenderCommandEncoder) -> Void = { _ in }) {
            let p = MTLRenderPassDescriptor(); p.colorAttachments[0].texture = to; p.colorAttachments[0].loadAction = keep ? .load : .dontCare; p.colorAttachments[0].storeAction = .store
            guard let e = cmd.makeRenderCommandEncoder(descriptor: p) else { return }
            e.setRenderPipelineState(state); for (i, t) in from.enumerated() { e.setFragmentTexture(t, index: i) }
            setup(e); e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3); e.endEncoding()
        }
        /// O trecere care scrie două imagini deodată.
        func pair(_ state: MTLRenderPipelineState, from: [MTLTexture], to: (MTLTexture, MTLTexture), _ setup: (MTLRenderCommandEncoder) -> Void = { _ in }) {
            let p = MTLRenderPassDescriptor(); for (i, t) in [to.0, to.1].enumerated() { p.colorAttachments[i].texture = t; p.colorAttachments[i].loadAction = .dontCare; p.colorAttachments[i].storeAction = .store }
            guard let e = cmd.makeRenderCommandEncoder(descriptor: p) else { return }
            e.setRenderPipelineState(state); for (i, t) in from.enumerated() { e.setFragmentTexture(t, index: i) }
            setup(e); e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3); e.endEncoding()
        }
        if let big, let geometryResolved, let torchMap {
            pair(big.space, from: [geometryResolved, resolved, shadowMap, torchMap], to: (space[0], space[1])) { e in
                e.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0); e.setFragmentBytes(&x, length: MemoryLayout<UltraUniforms>.stride, index: 2)
                var lights = f.lights; if lights.isEmpty { lights = [PointLight(.zero, radius: 0.01, color: .zero, intensity: 0)] }
                lights.withUnsafeBytes { e.setFragmentBytes($0.baseAddress!, length: $0.count, index: 1) }
            }
            pair(big.smooth, from: [space[0], space[1], geometryResolved], to: (space[2], space[3]))
            full(bright, from: [resolved], to: glow[0])
            for k in 1..<glow.count { full(big.down, from: [glow[k - 1]], to: glow[k]) }
            for k in (1..<glow.count).reversed() { full(big.up, from: [glow[k]], to: glow[k - 1], keep: true) }
        } else if q.bloom {
            full(bright, from: [resolved], to: half[0])
            for _ in 0..<2 { for (a, b, d) in [(0, 1, SIMD2<Float>(1.4, 0)), (1, 0, SIMD2<Float>(0, 1.4))] { var dir = d; full(blur, from: [half[a]], to: half[b]) { $0.setFragmentBytes(&dir, length: 8, index: 0) } } }
        }
        if let drawable = view.currentDrawable {
            if let big { full(big.compose, from: [resolved, glow[0], space[2], space[3]], to: drawable.texture) { $0.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0); $0.setFragmentBytes(&x, length: MemoryLayout<UltraUniforms>.stride, index: 2) } }
            else { full(compose, from: [resolved, half[0]], to: drawable.texture) { $0.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0) } }
            cmd.present(drawable)
        }
        cmd.commit()
    }
}
