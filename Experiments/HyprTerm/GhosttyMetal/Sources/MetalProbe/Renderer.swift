import GhosttySurface
import MetalBridge
import VTSession

public final class Renderer {
  let terminal: Terminal
  private let renderer: GhosttyRenderer

  public init(_ terminal: Terminal, scale: Double = 1) throws {
    renderer = try GhosttyRenderer(scale: scale, initial: terminal)
    self.terminal = terminal
  }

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
    return try renderer.draw(terminal) { texture in
      Frame(texture: texture, columns: Int(grid.columns), rows: Int(grid.rows))
    }
  }
}

enum RenderError: Error {
  case scroll
}
