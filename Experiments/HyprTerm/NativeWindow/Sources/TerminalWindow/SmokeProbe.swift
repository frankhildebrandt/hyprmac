import Foundation
import GhosttySurface
import Metal
import VTSession

/// Exercise the presentation path with a private PTY and an independent VT reference.
public final class SmokeProbe {
  private let session: PTYSession
  private let surface: TerminalSurface
  private let reference: Terminal
  private var view: Terminal
  public private(set) var grid: Grid

  public init(fixture: URL, width: Int, height: Int, scale: Double) throws {
    surface = try TerminalSurface(scale: scale)
    guard let grid = surface.grid(width: width, height: height) else { throw Failure.invalid }
    self.grid = grid
    session = try PTYSession(program: .fixture(fixture), grid: grid)
    let line = Data("pid=\(session.pid) \(grid.columns)x\(grid.rows)".utf8)
    try session.expect(line)
    view = try session.attach()
    reference = try grid.newTerminal()
    reference.write(line)
  }

  public func draw(
    into target: MTLTexture, present: (MTLCommandBuffer) -> Void = { _ in }
  ) throws -> SmokeFrame {
    try surface.draw(view, grid: grid, into: target) { command in
      let frame = try SmokeFrame(grid: grid, target: target, command: command)
      present(command)
      return frame
    }
  }

  public func verify(_ frame: SmokeFrame) throws {
    guard try reference.text() == view.text() else { throw Failure.invalid }
    let renderer = try GhosttyRenderer(scale: surface.scale, initial: reference)
    try renderer.draw(reference) { try frame.check(against: $0) }
  }

  public func echo() throws {
    let text = "Ω界 \(UUID().uuidString.prefix(8))"
    try session.send(TerminalInput(text + "\r"))
    let line = Data("\r\n\u{1B}[38;2;117;209;180m\(text)\u{1B}[0m".utf8)
    try session.expect(line)
    reference.write(line)
  }

  public func reattach(width: Int, height: Int) throws {
    guard let next = surface.grid(width: width, height: height),
      next.rows != grid.rows, next.columns != grid.columns
    else { throw Failure.invalid }
    session.detach()
    try session.resize(next)
    let report = Data("\r\npid=\(session.pid) \(next.columns)x\(next.rows)".utf8)
    try session.expect(report)
    try next.apply(to: reference)
    reference.write(report)
    view = try session.attach()
    grid = next
  }

  public func finish() throws {
    try session.send(TerminalInput("d", control: true))
    guard try session.waitForExit() == 0 else { throw Failure.invalid }
  }
}

extension PTYSession {
  /// Collect a bounded fixture response, including partial UTF-8 and VT sequences.
  public func expect(_ expected: Data, timeout: Duration = .seconds(5)) throws {
    let deadline = ContinuousClock.now + timeout
    var received = Data()
    while received.count < expected.count {
      let remaining = deadline - ContinuousClock.now
      guard remaining > .zero else { throw POSIXError(.ETIMEDOUT) }
      let ms = (remaining / .milliseconds(1)).rounded(.up)
      received.append(try receive(timeout: Int32(exactly: ms) ?? .max))
      guard expected.starts(with: received) else { throw Failure.invalid }
    }
  }
}
