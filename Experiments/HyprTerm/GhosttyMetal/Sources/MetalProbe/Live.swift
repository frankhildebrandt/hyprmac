import Foundation
import Pattern
import VTSession

struct Live {
  let client: Client
  let renderer: Renderer
  let reference: Renderer

  /// Accept arbitrary PTY chunking but exactly the expected bytes and no extra resize frames.
  private func exchange(_ key: Unicode.Scalar, expecting bytes: Data) throws {
    try client.send(UInt8(ascii: key))
    var received = Data()
    while received.count < bytes.count {
      let chunk = try client.receive()
      guard !chunk.isEmpty else { throw Mismatch.bytes }
      received.append(chunk)
    }
    guard received == bytes else { throw Mismatch.bytes }
    reference.terminal.write(bytes)
  }

  func complete(_ boundary: Boundary) throws -> UInt64 {
    try exchange("c", expecting: boundary.suffix)
    let start = DispatchTime.now().uptimeNanoseconds
    let frame = try renderer.draw()
    let duration = DispatchTime.now().uptimeNanoseconds - start
    guard frame == (try reference.draw()) else { throw Mismatch.continuation }
    switch boundary {
    case .sgr:
      guard frame.cell(16, 8).contains(0xFF00_FF00),
        try client.terminal.text().hasSuffix("R")
      else { throw Mismatch.continuation }
    case .utf8:
      guard try client.terminal.state().x == 18, try client.terminal.text().hasSuffix("界")
      else { throw Mismatch.continuation }
    }
    return duration
  }

  func verifyStream() throws {
    let markers = (0..<30).map { String(format: "[%02d]", $0) }
    let stream =
      "\u{1B}[3;9H" + markers.dropFirst(2).joined() + "\u{1B}[9;17H\u{1B}[6n\u{1B}[11;1HCPR OK"
    try exchange("k", expecting: Data(stream.utf8))
    let rows = try client.terminal.text().split(separator: "\n")
    guard rows.filter({ $0.contains("[") }) == [Substring(markers.joined())],
      try renderer.draw() == reference.draw()
    else { throw Mismatch.live }
  }

  func verifyPrimary(pid: pid_t) throws {
    try exchange("n", expecting: Pattern.normal)
    let text = try client.terminal.text()
    let bottom = try renderer.draw()
    guard try !client.terminal.state().alternate,
      text.hasPrefix("pid=\(pid) 120x40 READY\nhistory-0\n"),
      text.hasSuffix("history-44\nNORMAL pid=\(pid)\nRESTORED"),
      bottom == (try reference.draw())
    else { throw Mismatch.primary }
    let top = try renderer.drawHistory()
    guard top != bottom, top == (try reference.drawHistory()), try renderer.draw() == bottom else {
      throw Mismatch.history
    }
  }

  func verifyResize(pid: pid_t, original: Frame) throws {
    try client.resize()
    guard try client.receive().isEmpty else { throw Mismatch.resize }
    try reference.terminal.resize()
    try exchange("d", expecting: Data("\r\n80x24 pid=\(pid)".utf8))
    let state = try client.terminal.state()
    let frame = try renderer.draw()
    guard state.columns == 80, state.rows == 24,
      frame.width == 80 * original.cellWidth, frame.height == 24 * original.cellHeight,
      frame == (try reference.draw())
    else {
      throw Mismatch.resize
    }
  }
}
