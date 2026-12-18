import Metal
import MetalBridge
import VTSession

public final class Renderer {
  private let terminal: Terminal
  private let renderer: HyprMetal

  public init(_ terminal: Terminal) throws {
    guard let handle = terminal.withHandle({ hypr_metal_new($0) }) else {
      throw RenderError.initialization
    }
    renderer = handle
    self.terminal = terminal
  }

  deinit { hypr_metal_free(renderer) }

  package func drawHistory() throws -> Frame {
    try scroll(GHOSTTY_TERMINAL_SCROLL_VIEWPORT_TOP)
    let frame = try draw()
    try scroll(GHOSTTY_TERMINAL_SCROLL_VIEWPORT_BOTTOM)
    return frame
  }

  private func scroll(_ tag: GhosttyTerminalScrollViewportTag) throws {
    let behavior = GhosttyTerminalScrollViewport(tag: tag, value: .init())
    let result = terminal.withHandle { ghostty_terminal_scroll_viewport($0, behavior) }
    guard result == GHOSTTY_SUCCESS else { throw RenderError.scroll }
  }

  /// Copy the shared texture while Ghostty still owns the completed swap-chain target.
  public func draw() throws -> Frame {
    let grid = try terminal.state()
    guard let pointer = terminal.withHandle({ hypr_metal_draw(renderer, $0) }),
      let texture = Unmanaged<AnyObject>.fromOpaque(pointer).takeUnretainedValue() as? MTLTexture,
      texture.storageMode == .shared, texture.pixelFormat == .bgra8Unorm,
      texture.iosurface != nil
    else { throw RenderError.readback }
    return Frame(texture: texture, columns: Int(grid.columns), rows: Int(grid.rows))
  }
}

enum RenderError: Error {
  case initialization
  case readback
  case scroll
}
