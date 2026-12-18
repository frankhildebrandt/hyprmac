import Foundation
import MetalProbe
import Pattern
import Testing
import VTSession

extension MetalTests {
  private func resumedClient(in session: Session) throws -> Client {
    let pid = try interruptClient(in: session, binary: bin.appending(path: "MetalProbe"))
    let pattern = Pattern(pid: pid)
    try session.stepWhileDetached(
      Boundary.utf8.key, expecting: pattern.after + Boundary.utf8.prefix)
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
    try client.finishTrial()
    #expect(session.wait() == 17)
    #expect(!FileManager.default.fileExists(atPath: session.path))
  }

  @Test(arguments: [UInt8(ascii: "k"), 0x1B])
  func fixtureRejectsADuplicateKeyOrSecondCursorReplyPrefix(_ byte: UInt8) throws {
    let session = try Session(binary: bin.appending(path: "PTYProbe"))
    let client = try resumedClient(in: session)
    try client.send(UInt8(ascii: "k"))
    try client.awaitText("CPR OK")
    try client.send(byte)
    #expect(session.wait() == 1)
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

  @Test func aTrailingResizeFrameInvalidatesTheTrial() throws {
    let session = try Session(binary: bin.appending(path: "PTYProbe"))
    let client = try resumedClient(in: session)
    try client.send(UInt8(ascii: "k"))
    try client.awaitText("CPR OK")
    try client.resize()
    try #require(try client.receive().isEmpty)
    try client.resize()
    #expect(throws: Mismatch.bytes) { try client.finishTrial() }
    #expect(session.wait() == 17)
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
    try client.finishTrial()
    #expect(session.wait() == 17)
  }
}
