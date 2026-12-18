import Foundation
import VTSession

/// Signal readiness only after Ghostty has drawn the last pre-disconnect frame.
func watch(path: String) throws {
  let client = try Client(path: path)
  try client.awaitText("120x40 READY")
  let ready = try client.terminal.text()
  guard ready.hasPrefix("pid="), let pid = pid_t(ready.dropFirst(4).prefix(while: { $0.isNumber })),
    pid > 0
  else { throw Failure.invalid }
  try client.send(UInt8(ascii: "a"))
  try client.awaitText("BEFORE pid=\(pid)")
  let renderer = try Renderer(client.terminal)
  let frame = try renderer.draw()
  guard try client.terminal.state().alternate,
    frame.cell(0, 0).contains(where: { $0 != 0xFF00_0000 })
  else { throw Failure.invalid }
  try writeAll(Data("\(pid)".utf8), to: STDOUT_FILENO)
  close(STDOUT_FILENO)
  try withExtendedLifetime(renderer) { _ = try client.receive() }
  throw Failure.invalid
}

/// Kill only the newly launched observer and keep the server's lifetime pipe open.
public func interruptClient(in session: Session, binary: URL) throws -> pid_t {
  let process = Process()
  let output = Pipe()
  process.executableURL = binary
  process.arguments = ["watch", session.path]
  process.standardOutput = output
  try process.run()
  defer {
    if process.isRunning {
      process.terminate()
      process.waitUntilExit()
    }
  }
  guard let report = try output.fileHandleForReading.readToEnd(),
    let pid = pid_t(String(decoding: report, as: UTF8.self)), pid > 0
  else { throw Failure.closed }
  try checked(kill(process.processIdentifier, SIGKILL))
  process.waitUntilExit()
  guard process.terminationReason == .uncaughtSignal, process.terminationStatus == SIGKILL else {
    throw Failure.invalid
  }
  try session.waitForDetach()
  try checked(kill(pid, 0))
  return pid
}
