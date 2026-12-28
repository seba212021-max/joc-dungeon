import SwiftUI
import MetalKit
import VatraCore

@main struct VatraApp: App {
    var body: some Scene { WindowGroup { SmokeView().ignoresSafeArea().overlay(Text(VatraCoreInfo.name).font(.largeTitle)) } }
}

/// Schelet: dovedește că Metal cu shader compilat la rulare merge în simulator.
struct SmokeView: UIViewRepresentable {
    final class C: NSObject, MTKViewDelegate {
        let q: MTLCommandQueue, p: MTLRenderPipelineState
        init(_ v: MTKView) {
            let d = v.device!; q = d.makeCommandQueue()!
            let src = """
            #include <metal_stdlib>
            using namespace metal;
            struct V { float4 p [[position]]; float3 c; };
            vertex V vs(uint i [[vertex_id]]) { float2 q[3] = {{0,0.6},{-0.6,-0.6},{0.6,-0.6}}; V o; o.p = float4(q[i],0,1); o.c = float3(1,0.4*i,0.1); return o; }
            fragment float4 fs(V v [[stage_in]]) { return float4(v.c,1); }
            """
            let l = try! d.makeLibrary(source: src, options: nil)
            let r = MTLRenderPipelineDescriptor()
            r.vertexFunction = l.makeFunction(name: "vs"); r.fragmentFunction = l.makeFunction(name: "fs")
            r.colorAttachments[0].pixelFormat = v.colorPixelFormat
            p = try! d.makeRenderPipelineState(descriptor: r)
        }
        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
        func draw(in v: MTKView) {
            guard let b = q.makeCommandBuffer(), let rp = v.currentRenderPassDescriptor, let dr = v.currentDrawable,
                  let e = b.makeRenderCommandEncoder(descriptor: rp) else { return }
            e.setRenderPipelineState(p); e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            e.endEncoding(); b.present(dr); b.commit()
        }
    }
    func makeCoordinator() -> Box { Box() }
    final class Box { var c: C? }
    func makeUIView(context: Context) -> MTKView {
        let v = MTKView(frame: .zero, device: MTLCreateSystemDefaultDevice())
        let c = C(v); context.coordinator.c = c; v.delegate = c; return v
    }
    func updateUIView(_ uiView: MTKView, context: Context) {}
}
