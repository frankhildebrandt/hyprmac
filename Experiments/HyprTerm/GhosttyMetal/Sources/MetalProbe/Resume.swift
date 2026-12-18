import Foundation
import Pattern
import VTSession

/// Stop the clock at CPU readback. Validate this same image before requesting any more output.
func resume(path: String, pattern: Pattern, boundary: Boundary) throws -> Sample {
  let connect = DispatchTime.now().uptimeNanoseconds
  let client = try Client(path: path)
  let attached = DispatchTime.now().uptimeNanoseconds
  let renderer = try Renderer(client.terminal)
  let first = try renderer.draw()
  let readback = DispatchTime.now().uptimeNanoseconds

  let state = try client.terminal.state()
  guard state.alternate, state.paste, state.visible, state.x == 16, state.y == 8,
    state.columns == 120, state.rows == 40,
    try client.terminal.text().contains("AFTER Ω界  pid=\(pattern.pid)")
  else { throw Mismatch.snapshot }

  let reference = try Renderer(Terminal())
  let blank = try reference.draw()
  reference.terminal.write(Data(pattern.ready.utf8) + pattern.before)
  let stale = try reference.draw()
  reference.terminal.write(pattern.after + boundary.prefix)
  guard first != blank, first != stale, first == (try reference.draw()) else {
    throw Mismatch.reference
  }
  try first.checkControls(pattern)

  let live = Live(client: client, renderer: renderer, reference: reference)
  let warm = try live.complete(boundary)
  try live.verifyStream()
  try live.verifyPrimary(pid: pattern.pid)
  try live.verifyResize(pid: pattern.pid, original: first)
  try client.finishTrial()
  return Sample(
    device: first.device, frame: first.description, child: pattern.pid, client: getpid(),
    connect: connect, attached: attached, readback: readback, warm: warm)
}

extension Client {
  /// The server must close the stream without sending another frame.
  package func finishTrial() throws {
    try send(UInt8(ascii: "q"))
    do { _ = try receive() } catch Failure.closed { return }
    throw Mismatch.bytes
  }
}
