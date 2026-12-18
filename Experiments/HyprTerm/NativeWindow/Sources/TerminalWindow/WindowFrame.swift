import Metal
import VTSession

/// Valid during the synchronous display callback on the window session's executor.
public struct WindowFrame {
  public let grid: Grid
  let surface: TerminalSurface
  let terminal: Terminal

  public func draw(
    into texture: MTLTexture, present: (MTLCommandBuffer) -> Void = { _ in }
  ) throws {
    try surface.draw(terminal, grid: grid, into: texture, afterCopy: present)
  }
}
