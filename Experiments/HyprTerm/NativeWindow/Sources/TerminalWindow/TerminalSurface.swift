import GhosttySurface
import Metal
import VTSession

public final class TerminalSurface {
  private let renderer: GhosttyRenderer
  private let queue: MTLCommandQueue
  private let padding: MTLClearColor
  private let appearance: TerminalAppearance
  public let scale: Double

  public init(
    scale: Double, transparentBackground: Bool = false,
    appearance: TerminalAppearance = TerminalAppearance()
  ) throws {
    guard let queue = MTLCreateSystemDefaultDevice()?.makeCommandQueue() else {
      throw SurfaceError.device
    }
    self.queue = queue
    self.scale = scale
    self.appearance = appearance
    let color = appearance.backgroundColor
    padding =
      transparentBackground
      ? MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
      : MTLClearColor(
        red: Double(color >> 16) / 255, green: Double((color >> 8) & 255) / 255,
        blue: Double(color & 255) / 255, alpha: 1)
    renderer = try GhosttyRenderer(
      scale: scale, transparentBackground: transparentBackground,
      fontSize: appearance.fontSize, fontFamily: appearance.fontFamily)
  }

  func matches(_ next: TerminalAppearance) -> Bool {
    appearance.fontFamily == next.fontFamily && appearance.fontSize == next.fontSize
      && (padding.alpha == 0 || appearance.backgroundColor == next.backgroundColor)
  }

  public func grid(width: Int, height: Int) -> Grid? {
    Grid(
      width: width, height: height, scale: scale, cellWidth: renderer.cellWidth,
      cellHeight: renderer.cellHeight)
  }

  /// Keep the borrowed source alive until the GPU has finished the one-to-one copy.
  public func draw<T>(
    _ terminal: Terminal, grid: Grid, into target: MTLTexture,
    afterCopy: (MTLCommandBuffer) throws -> T = { _ in }
  ) throws -> T {
    guard target.width == grid.width, target.height == grid.height
    else { throw SurfaceError.staleSize }
    return try renderer.draw(terminal) { source in
      guard source.width == Int(grid.columns) * grid.cellWidth,
        source.height == Int(grid.rows) * grid.cellHeight
      else { throw SurfaceError.staleSize }
      guard source.device.registryID == queue.device.registryID,
        target.device.registryID == queue.device.registryID,
        target.pixelFormat == source.pixelFormat,
        let command = queue.makeCommandBuffer()
      else { throw SurfaceError.device }
      try clear(target, on: command)
      guard let blit = command.makeBlitCommandEncoder() else { throw SurfaceError.command }
      blit.copy(
        from: source, sourceSlice: 0, sourceLevel: 0, sourceOrigin: .init(),
        sourceSize: .init(width: source.width, height: source.height, depth: 1),
        to: target, destinationSlice: 0, destinationLevel: 0,
        destinationOrigin: .init(x: grid.left, y: grid.top, z: 0))
      blit.endEncoding()
      let result = try afterCopy(command)
      command.commit()
      command.waitUntilCompleted()
      guard command.status == .completed else { throw SurfaceError.command }
      return result
    }
  }

  private func clear(_ texture: MTLTexture, on command: MTLCommandBuffer) throws {
    let descriptor = MTLRenderPassDescriptor()
    let color = descriptor.colorAttachments[0]!
    color.texture = texture
    color.loadAction = .clear
    color.storeAction = .store
    color.clearColor = padding
    guard let pass = command.makeRenderCommandEncoder(descriptor: descriptor) else {
      throw SurfaceError.command
    }
    pass.endEncoding()
  }

  public enum SurfaceError: Error {
    case device, command, staleSize
  }
}
