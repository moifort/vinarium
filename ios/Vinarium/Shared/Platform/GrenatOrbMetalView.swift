import MetalKit
import SwiftUI

/// A transparent `MTKView` that draws `GrenatOrbShader` over its whole square, the
/// loop phase driven by the display link. `phase` fixes the frame instead (Reduce
/// Motion): the view then stops its display link and draws that one frame.
struct GrenatOrbMetalView: UIViewRepresentable {
    /// Seconds for one loop.
    var period: TimeInterval
    /// Phase, in radians, the loop starts from.
    var firstPhase: Double
    /// When set, the one still frame to show.
    var stillPhase: Double?

    func makeCoordinator() -> Renderer { Renderer() }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: Renderer.device)
        view.isOpaque = false
        view.backgroundColor = .clear
        view.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        view.colorPixelFormat = .bgra8Unorm
        view.framebufferOnly = true
        view.preferredFramesPerSecond = 60
        view.delegate = context.coordinator
        view.isAccessibilityElement = false
        return view
    }

    func updateUIView(_ view: MTKView, context: Context) {
        let renderer = context.coordinator
        renderer.period = period
        renderer.firstPhase = firstPhase
        renderer.stillPhase = stillPhase
        view.isPaused = stillPhase != nil
        view.enableSetNeedsDisplay = stillPhase != nil
        if stillPhase != nil { view.setNeedsDisplay() }
    }

    @MainActor
    final class Renderer: NSObject, MTKViewDelegate {
        static let device = MTLCreateSystemDefaultDevice()
        /// Compiled once per launch: the device compiler takes a few tens of
        /// milliseconds, the first time the analysis sheet opens.
        private static let pipeline: (any MTLRenderPipelineState)? = {
            guard let device else { return nil }
            do {
                let library = try device.makeLibrary(source: GrenatOrbShader.source, options: nil)
                let descriptor = MTLRenderPipelineDescriptor()
                descriptor.vertexFunction = library.makeFunction(name: "grenatOrbVertex")
                descriptor.fragmentFunction = library.makeFunction(name: "grenatOrbFragment")
                descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
                return try device.makeRenderPipelineState(descriptor: descriptor)
            } catch {
                _ = reportError(error)
                return nil
            }
        }()
        private lazy var queue = Self.device?.makeCommandQueue()
        private let start = CACurrentMediaTime()

        var period: TimeInterval = 14
        var firstPhase: Double = 0
        var stillPhase: Double?

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

        func draw(in view: MTKView) {
            guard let pipeline = Self.pipeline, let queue,
                  let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable,
                  let buffer = queue.makeCommandBuffer(),
                  let encoder = buffer.makeRenderCommandEncoder(descriptor: pass)
            else { return }
            var time = Float(stillPhase ?? phase(at: CACurrentMediaTime()))
            encoder.setRenderPipelineState(pipeline)
            encoder.setFragmentBytes(&time, length: MemoryLayout<Float>.stride, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
            buffer.present(drawable)
            buffer.commit()
        }

        /// Loop position in radians: every time term of the shader is a whole
        /// multiple of it, so wrapping at 2π leaves no seam.
        private func phase(at now: CFTimeInterval) -> Double {
            let turn = ((now - start) / period).truncatingRemainder(dividingBy: 1)
            return (firstPhase + turn * 2 * .pi).truncatingRemainder(dividingBy: 2 * .pi)
        }
    }
}
