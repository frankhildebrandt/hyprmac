import Foundation
import MetalProbe
import Pattern
import Testing
import VTSession

private final class Token {}

/// The native probe uses Ghostty's single-threaded I/O context.
@Suite(.serialized) struct MetalTests {
  let bin = Bundle(for: Token.self).bundleURL.deletingLastPathComponent()

  @Test(arguments: Boundary.allCases)
  func newProcessReportsTransportAndVerifiedMetalReadback(_ boundary: Boundary) throws {
    let binary = bin.appending(path: "MetalProbe")
    let trial = try runTrial(binary: binary, boundary: boundary)
    #expect(trial.sample.client != getpid())
    #expect(trial.sample.client != trial.sample.child)
    #expect(trial.start < trial.sample.connect)
    #expect(trial.sample.connect < trial.sample.attached)
    #expect(trial.sample.attached < trial.sample.readback)
    #expect(trial.sample.warm > 0)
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
}
