import Metal

public final class BackgroundPipeline {
  private let queue: MTLCommandQueue
  private let pipeline: MTLRenderPipelineState

  public init(device: MTLDevice) throws {
    guard let queue = device.makeCommandQueue() else { throw TerminalSurface.SurfaceError.device }
    self.queue = queue
    let shader = try device.makeLibrary(source: Self.source, options: nil)
    let descriptor = MTLRenderPipelineDescriptor()
    descriptor.vertexFunction = shader.makeFunction(name: "triangle")
    descriptor.fragmentFunction = shader.makeFunction(name: "clouds")
    descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
    pipeline = try device.makeRenderPipelineState(descriptor: descriptor)
  }

  /// The caller can present the drawable on this command buffer without a CPU round-trip.
  public func encode(into target: MTLTexture, at time: Float, style: ShaderStyle) throws
    -> MTLCommandBuffer
  {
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
    encoder.setRenderPipelineState(pipeline)
    encoder.setFragmentBytes(&frame, length: MemoryLayout.size(ofValue: frame), index: 0)
    encoder.setFragmentBytes(&palette, length: MemoryLayout.size(ofValue: palette), index: 1)
    encoder.setFragmentBytes(&controls, length: MemoryLayout.size(ofValue: controls), index: 2)
    encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    encoder.endEncoding()
    return command
  }
}
