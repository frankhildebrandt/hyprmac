import Foundation
import MetalProbe
import Pattern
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

@Test func firstFrameAfterClientLossMatchesTheUninterruptedTerminal() throws {
  let session = try Session(binary: bin.appending(path: "PTYProbe"))
  let pid = try interruptClient(in: session, binary: bin.appending(path: "MetalProbe"))
  let pattern = Pattern(pid: pid)
  let screen = "\u{1B}[2J\u{1B}[H\u{1B}[38;2;255;96;32;48;2;24;80;128mAFTER Ω界 \u{1B}[0m pid=\(pid)"
  let offline = Data((screen + "\u{1B}[3;1H[00][01]\u{1B}[9;17H\u{1B}[38;2;0;").utf8)
  try session.stepWhileDetached(UInt8(ascii: "s"), expecting: offline)
  let client = try session.attach()
  let restored = try Renderer(client.terminal).draw()
  let reference = try Terminal()
  let renderer = try Renderer(reference)
  let blank = try renderer.draw()
  reference.write(Data(pattern.ready.utf8) + pattern.before)
  let stale = try renderer.draw()
  reference.write(offline)
  let uninterrupted = try renderer.draw()
  #expect(restored == uninterrupted)
  #expect(restored != blank)
  #expect(restored != stale)
  #expect(restored.cell(0, 0) != stale.cell(0, 0))
  #expect(restored.cell(7, 0) != blank.cell(7, 0))
  #expect(restored.cell(16, 8).allSatisfy { $0 == 0xFFFF_FFFF })
  #expect(restored.cell(5, 0).allSatisfy { $0 == 0xFF18_5080 })
}

@Test func splitSGRProducesAGreenGlyphInTheLiveMetalFrame() throws {
  let session = try Session(binary: bin.appending(path: "PTYProbe"))
  let pid = try interruptClient(in: session, binary: bin.appending(path: "MetalProbe"))
  try session.stepWhileDetached(
    UInt8(ascii: "s"), expecting: Pattern(pid: pid).after + Boundary.sgr.prefix)
  let client = try session.attach()
  let renderer = try Renderer(client.terminal)
  _ = try renderer.draw()
  try client.send(UInt8(ascii: "c"))
  let suffix = Data("255;0mR\u{1B}[0m".utf8)
  var received = Data()
  while received.count < suffix.count { received.append(try client.receive()) }
  #expect(received == suffix)
  let continued = try renderer.draw()
  #expect(try client.terminal.text().hasSuffix("R"))
  #expect(continued.cell(16, 8).contains(0xFF00_FF00))
}

@Test func splitUTF8CompletesAWideGlyphInTheLiveMetalFrame() throws {
  let session = try Session(binary: bin.appending(path: "PTYProbe"))
  let pid = try interruptClient(in: session, binary: bin.appending(path: "MetalProbe"))
  let pattern = Pattern(pid: pid)
  let prefix = pattern.after + Data("界".utf8.prefix(2))
  try session.stepWhileDetached(UInt8(ascii: "u"), expecting: prefix)
  let client = try session.attach()
  let renderer = try Renderer(client.terminal)
  let first = try renderer.draw()
  try client.send(UInt8(ascii: "c"))
  let suffix = try client.receive()
  #expect(suffix == Data([0x8C]))
  #expect(try client.terminal.text().hasSuffix("界"))
  #expect(try client.terminal.state().x == 18)
  let finished = try renderer.draw()
  #expect(finished.cell(17, 8) != first.cell(17, 8))
}

private func resumedClient(in session: Session) throws -> Client {
  let pid = try interruptClient(in: session, binary: bin.appending(path: "MetalProbe"))
  let pattern = Pattern(pid: pid)
  try session.stepWhileDetached(Boundary.utf8.key, expecting: pattern.after + Boundary.utf8.prefix)
  let client = try session.attach()
  try client.send(UInt8(ascii: "c"))
  try #require(try client.receive() == Data([0x8C]))
  return client
}

@Test func liveNumbersContinueTheTwoOfflineMarkersExactlyOnce() throws {
  let session = try Session(binary: bin.appending(path: "PTYProbe"))
  let client = try resumedClient(in: session)
  try client.send(UInt8(ascii: "k"))
  try client.awaitText("[29]")
  let expected = (0..<30).map { String(format: "[%02d]", $0) }.joined()
  let rows = try client.terminal.text().split(separator: "\n")
  #expect(rows.filter { $0.contains("[") } == [Substring(expected)])
}

@Test func serverRepliesOnceWhileTheMetalClientIsAttached() throws {
  let session = try Session(binary: bin.appending(path: "PTYProbe"))
  let client = try resumedClient(in: session)
  try client.send(UInt8(ascii: "k"))
  try client.awaitText("CPR OK")
  try client.send(UInt8(ascii: "q"))
  #expect(session.wait() == 17)
  #expect(!FileManager.default.fileExists(atPath: session.path))
}

@Test func switchingBackRestoresPrimaryRowsAndHistory() throws {
  let session = try Session(binary: bin.appending(path: "PTYProbe"))
  let client = try resumedClient(in: session)
  try client.send(UInt8(ascii: "k"))
  try client.awaitText("CPR OK")
  try client.send(UInt8(ascii: "n"))
  try client.awaitText("RESTORED")
  let text = try client.terminal.text()
  #expect(text.contains("120x40 READY\nhistory-0\n"))
  #expect(text.contains("history-44\nNORMAL pid="))
  #expect(!text.contains("AFTER"))
  #expect(try !client.terminal.state().alternate)
  let renderer = try Renderer(client.terminal)
  let bottom = try renderer.draw()
  let top = try renderer.drawHistory()
  let expected = try Terminal()
  expected.write(Data("pid=".utf8))
  #expect(top.cell(0, 0) == (try Renderer(expected).draw()).cell(0, 0))
  #expect(top != bottom)
  #expect(try renderer.draw() == bottom)
}

@Test func oneResizeUpdatesThePTYAndTheNextMetalTexture() throws {
  let session = try Session(binary: bin.appending(path: "PTYProbe"))
  let client = try resumedClient(in: session)
  try client.send(UInt8(ascii: "k"))
  try client.awaitText("CPR OK")
  try client.send(UInt8(ascii: "n"))
  try client.awaitText("RESTORED")
  let pid = try #require(
    Int32(try client.terminal.text().dropFirst(4).prefix(while: { $0.isNumber })))
  let renderer = try Renderer(client.terminal)
  let original = try renderer.draw()
  try client.resize()
  try client.send(UInt8(ascii: "d"))
  try #require(try client.receive().isEmpty)
  var bytes = Data()
  let expected = Data("\r\n80x24 pid=\(pid)".utf8)
  while bytes.count < expected.count {
    let output = try client.receive()
    try #require(!output.isEmpty)
    bytes.append(output)
  }
  #expect(bytes == expected)
  let resized = try renderer.draw()
  #expect(resized.width == original.width / 120 * 80)
  #expect(resized.height == original.height / 40 * 24)
  try client.send(UInt8(ascii: "q"))
  #expect(session.wait() == 17)
}

@Test func attachingDuringOutputPreservesEveryByteAndBothMetalFrames() throws {
  let session = try Session(binary: bin.appending(path: "PTYProbe"))
  let pid = try interruptClient(in: session, binary: bin.appending(path: "MetalProbe"))
  let pattern = Pattern(pid: pid)
  let split = Boundary.sgr
  try session.stepWhileDetached(split.key, expecting: pattern.after + split.prefix)
  try session.stepWhileDetached(UInt8(ascii: "c"), expecting: split.suffix)

  let move = "\u{1B}[3;9H"
  let markers = (0..<30).map { String(format: "[%02d]", $0) }.joined()
  try session.stepWhileDetached(UInt8(ascii: "l"), expecting: Data((move + "[02]").utf8))
  let direct = try Terminal()
  direct.write(Data(pattern.ready.utf8) + pattern.before + pattern.after)
  direct.write(split.prefix + split.suffix)
  let reference = try Renderer(direct)
  let prior = try reference.draw()
  let client = try session.attach()
  let rows = try client.terminal.text().split(separator: "\n")
  let prefix = try #require(rows.first { $0.hasPrefix("[00][01][02]") })
  try #require(markers.hasPrefix(prefix) && prefix.count < markers.count)
  let renderer = try Renderer(client.terminal)
  let first = try renderer.draw()

  direct.write(Data((move + prefix.dropFirst(8)).utf8))
  #expect(first != prior)
  #expect(first == (try reference.draw()))

  let tail = markers.dropFirst(prefix.count) + "\u{1B}[9;17H\u{1B}[6n\u{1B}[11;1HCPR OK"
  var received = Data()
  while received.count < tail.utf8.count { received.append(try client.receive()) }
  #expect(received == Data(tail.utf8))
  direct.write(Data(tail.utf8))
  #expect(try renderer.draw() == reference.draw())
  try client.send(UInt8(ascii: "q"))
  #expect(session.wait() == 17)
}
