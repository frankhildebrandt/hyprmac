import GhosttySurface
import VTSession

public final class Renderer {
  let terminal: Terminal
  private let renderer: GhosttyRenderer

  public init(_ terminal: Terminal, scale: Double = 1) throws {
    renderer = try GhosttyRenderer(scale: scale, initial: terminal)
    self.terminal = terminal
  }

  package func drawHistory() throws -> Frame {
    _ = try terminal.scrollToTop()
    let frame = try draw()
    try terminal.followOutput()
    return frame
  }

  /// Copy the shared texture while Ghostty still owns the completed swap-chain target.
  public func draw() throws -> Frame {
    let grid = try terminal.state()
    return try renderer.draw(terminal) { texture in
      Frame(texture: texture, columns: Int(grid.columns), rows: Int(grid.rows))
    }
  }
}
