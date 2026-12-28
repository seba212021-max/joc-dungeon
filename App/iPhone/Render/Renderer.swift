import Metal
import MetalKit
import VatraCore
import VatraVoxel

/// Rendererul Metal: umbre, lume, contururi, instanțe, siluete, efecte, bloom și gradare.
final class Renderer {
    let device: MTLDevice
    private let queue: MTLCommandQueue
    private let main, melting, line, shadow, ghost, blend, additive, bright, blur, compose: MTLRenderPipelineState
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
    private var targetKey = ""
    private static let samples = 4, maxInstances = 9000

    enum Failure: Error { case unavailable(String) }

    init(device: MTLDevice, pixelFormat: MTLPixelFormat) throws {
        self.device = device
        guard let q = device.makeCommandQueue() else { throw Failure.unavailable("coada de comenzi") }
        queue = q
        let lib = try device.makeLibrary(source: Shaders.source, options: nil)
        func fn(_ n: String, dissolve: Bool = false) throws -> MTLFunction {
            let k = MTLFunctionConstantValues(); var on = dissolve; k.setConstantValue(&on, type: .bool, index: 0)
            return try lib.makeFunction(name: n, constantValues: k)
        }
        enum Mix { case off, alpha, add }
        func pipe(_ v: String, _ f: String?, _ format: MTLPixelFormat, depth: Bool, samples: Int, _ mix: Mix = .off, dissolve: Bool = false) throws -> MTLRenderPipelineState {
            let d = MTLRenderPipelineDescriptor()
            d.label = f ?? v
            d.vertexFunction = try fn(v); if let f { d.fragmentFunction = try fn(f, dissolve: dissolve) }
            d.rasterSampleCount = samples
            if format != .invalid { d.colorAttachments[0].pixelFormat = format }
            if depth { d.depthAttachmentPixelFormat = .depth32Float }
            if mix != .off, let a = d.colorAttachments[0] {
                a.isBlendingEnabled = true
                a.sourceRGBBlendFactor = mix == .alpha ? .sourceAlpha : .one; a.destinationRGBBlendFactor = mix == .alpha ? .oneMinusSourceAlpha : .one
                a.sourceAlphaBlendFactor = .zero; a.destinationAlphaBlendFactor = .one
            }
            return try device.makeRenderPipelineState(descriptor: d)
        }
        let hdr = MTLPixelFormat.rgba16Float, s = Self.samples
        main = try pipe("v_main", "f_main", hdr, depth: true, samples: s)
        melting = try pipe("v_main", "f_main", hdr, depth: true, samples: s, dissolve: true)
        line = try pipe("v_line", "f_line", hdr, depth: true, samples: s)
        ghost = try pipe("v_main", "f_ghost", hdr, depth: true, samples: s, .alpha)
        blend = try pipe("v_fx", "f_blend", hdr, depth: true, samples: s, .alpha)
        additive = try pipe("v_fx", "f_add", hdr, depth: true, samples: s, .add)
        shadow = try pipe("v_shadow", nil, .invalid, depth: true, samples: 1)
        bright = try pipe("v_quad", "f_bright", hdr, depth: false, samples: 1)
        blur = try pipe("v_quad", "f_blur", hdr, depth: false, samples: 1)
        compose = try pipe("v_quad", "f_final", pixelFormat, depth: false, samples: 1)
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

    private func syncChunks(_ c: SceneComposer) {
        if world != ObjectIdentifier(c) { world = ObjectIdentifier(c); chunkBuffers.removeAll() }
        for (i, k) in c.chunks.enumerated() where chunkBuffers[i]?.revision != k.revision {
            let v = k.mesh.vertices.withUnsafeBytes { device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }
            let x = k.mesh.indices.withUnsafeBytes { device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }
            if let v, let x { chunkBuffers[i] = ChunkBuffer(revision: k.revision, vertices: v, indices: x, count: k.mesh.indices.count) }
        }
    }
    private func targets(_ w: Int, _ h: Int, _ q: Quality) {
        let key = "\(w)x\(h)-\(q.shadowSize)"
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
        shadowMap = make(.depth32Float, q.shadowSize, q.shadowSize)
    }

    func draw(_ f: RenderFrame, composer: SceneComposer, in view: MTKView) {
        let size = view.drawableSize, q = composer.quality
        guard size.width > 8, size.height > 8 else { return }
        frames.wait()
        guard let cmd = queue.makeCommandBuffer() else { frames.signal(); return }
        let sem = frames
        cmd.addCompletedHandler { _ in sem.signal() }
        syncChunks(composer)
        targets(Int(size.width * CGFloat(q.scale)), Int(size.height * CGFloat(q.scale)), q)
        guard let color, let depth, let resolved, let shadowMap, half.count == 2 else { cmd.commit(); return }
        slot = (slot + 1) % 3
        let ib = instanceBuffers[slot], fb = fxBuffers[slot]
        var u = f.uniforms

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
        let p = MTLRenderPassDescriptor()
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
            e.setRenderPipelineState(main); e.setDepthStencilState(depthWrite); e.setCullMode(.back)
            drawChunks(e)
            if !ghosts.isEmpty { e.setRenderPipelineState(ghost); e.setDepthStencilState(depthGreater); drawBatches(e, ghosts); e.setRenderPipelineState(main); e.setDepthStencilState(depthWrite) }
            // conturul: doar fețele din spate, umflate, sub model
            if !lines.isEmpty { e.setRenderPipelineState(line); e.setCullMode(.front); drawBatches(e, lines); e.setCullMode(.back); e.setRenderPipelineState(main) }
            drawBatches(e, batches.filter { !$0.melt })
            let melt = batches.filter(\.melt); if !melt.isEmpty { e.setRenderPipelineState(melting); drawBatches(e, melt) }
            e.setCullMode(.none); e.setDepthStencilState(depthRead)
            if nb > 0 { e.setRenderPipelineState(blend); e.setVertexBuffer(fb, offset: 0, index: 0); e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: nb) }
            if na > 0 { e.setRenderPipelineState(additive); e.setVertexBuffer(fb, offset: 0, index: 0); e.drawPrimitives(type: .triangle, vertexStart: nb, vertexCount: na) }
            e.endEncoding()
        }
        func full(_ state: MTLRenderPipelineState, from: [MTLTexture], to: MTLTexture, _ setup: (MTLRenderCommandEncoder) -> Void = { _ in }) {
            let p = MTLRenderPassDescriptor(); p.colorAttachments[0].texture = to; p.colorAttachments[0].loadAction = .dontCare; p.colorAttachments[0].storeAction = .store
            guard let e = cmd.makeRenderCommandEncoder(descriptor: p) else { return }
            e.setRenderPipelineState(state); for (i, t) in from.enumerated() { e.setFragmentTexture(t, index: i) }
            setup(e); e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3); e.endEncoding()
        }
        if q.bloom {
            full(bright, from: [resolved], to: half[0])
            for _ in 0..<2 { for (a, b, d) in [(0, 1, SIMD2<Float>(1.4, 0)), (1, 0, SIMD2<Float>(0, 1.4))] { var dir = d; full(blur, from: [half[a]], to: half[b]) { $0.setFragmentBytes(&dir, length: 8, index: 0) } } }
        }
        if let drawable = view.currentDrawable {
            full(compose, from: [resolved, half[0]], to: drawable.texture) { $0.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0) }
            cmd.present(drawable)
        }
        cmd.commit()
    }
}
