import Foundation
import MetalProbe
import Testing
import VTSession

private final class Token {}

private let bin = Bundle(for: Token.self).bundleURL.deletingLastPathComponent()

@Test func initialClientSeesTheChildOnAnAlternateScreen() throws {
  let session = try Session(binary: bin.appending(path: "PTYProbe"))
  let client = try session.attach()
  try client.awaitText("120x40 READY")
  let pid = try #require(
    Int32(try client.terminal.text().dropFirst(4).prefix(while: { $0.isNumber })))
  try client.send(UInt8(ascii: "a"))
  try client.awaitText("BEFORE pid=\(pid)")
  #expect(try client.terminal.state().alternate)
  #expect(kill(pid, 0) == 0)
}

@Test func killingTheMetalClientKeepsTheSameChildRunning() throws {
  let session = try Session(binary: bin.appending(path: "PTYProbe"))
  let pid = try interruptClient(in: session, binary: bin.appending(path: "MetalProbe"))
  #expect(kill(pid, 0) == 0)
  let next = try session.attach()
  #expect(try next.terminal.text() == "BEFORE pid=\(pid)")
}
