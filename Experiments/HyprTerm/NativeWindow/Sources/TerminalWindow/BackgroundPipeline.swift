import Metal

public final class BackgroundPipeline {
  private let queue: MTLCommandQueue
  private var pipelines: [ShaderModule: MTLRenderPipelineState] = [:]

  public init(device: MTLDevice) throws {
    guard let queue = device.makeCommandQueue() else { throw TerminalSurface.SurfaceError.device }
    self.queue = queue
  }

  private func pipeline(for module: ShaderModule) throws -> MTLRenderPipelineState {
    if let compiled = pipelines[module] { return compiled }
    let device = queue.device
    let shader = try device.makeLibrary(source: module.source, options: nil)
    let descriptor = MTLRenderPipelineDescriptor()
    descriptor.vertexFunction = shader.makeFunction(name: "triangle")
    descriptor.fragmentFunction = shader.makeFunction(name: "backdrop")
    descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
    let pipeline = try device.makeRenderPipelineState(descriptor: descriptor)
    pipelines[module] = pipeline
    return pipeline
  }

  /// The caller can present the drawable on this command buffer without a CPU round-trip.
  public func encode(into target: MTLTexture, at time: Float, style: ShaderStyle) throws
    -> MTLCommandBuffer
  {
    let program = style.shader.program
    let pipeline = try pipeline(for: program.module)
    let pass = MTLRenderPassDescriptor()
    pass.colorAttachments[0].texture = target
    pass.colorAttachments[0].loadAction = .dontCare
    pass.colorAttachments[0].storeAction = .store
    guard let command = queue.makeCommandBuffer(),
      let encoder = command.makeRenderCommandEncoder(descriptor: pass)
    else { throw TerminalSurface.SurfaceError.command }
    var controls = style.uniforms
    let strength = style.drawsShader ? Float(style.opacity) : 0
    var frame = SIMD4<Float>(Float(target.width), Float(target.height), time * controls.x, strength)
    var palette = style.shader.palette
    var mode = program.variant
    var base = style.base
    encoder.setRenderPipelineState(pipeline)
    encoder.setFragmentBytes(&frame, length: MemoryLayout.size(ofValue: frame), index: 0)
    encoder.setFragmentBytes(&palette, length: MemoryLayout.size(ofValue: palette), index: 1)
    encoder.setFragmentBytes(&controls, length: MemoryLayout.size(ofValue: controls), index: 2)
    encoder.setFragmentBytes(&mode, length: MemoryLayout.size(ofValue: mode), index: 3)
    encoder.setFragmentBytes(&base, length: MemoryLayout.size(ofValue: base), index: 4)
    encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    encoder.endEncoding()
    return command
  }
}
