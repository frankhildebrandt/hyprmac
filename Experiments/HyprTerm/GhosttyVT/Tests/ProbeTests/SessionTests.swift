import Foundation
import Probe
import Testing
import VTSession

private final class Token {}

private let binary = Bundle(for: Token.self).bundleURL.deletingLastPathComponent().appending(
  path: "Probe")

private func start() throws -> Session {
  return try Session(binary: binary)
}

@Test func nativeSessionExitsWithChildStatus() throws {
  let session = try start()
  let client = try session.attach()
  try client.awaitText("120x40 READY")
  try client.send(UInt8(ascii: "q"))
  #expect(session.wait() == 17)
  #expect(!FileManager.default.fileExists(atPath: session.path))
}

@Test func recoversRunningTUIAfterClientKill() throws {
  let session = try start()
  let watcher = Process()
  watcher.executableURL = binary
  watcher.arguments = ["watch", session.path]
  let output = Pipe()
  watcher.standardOutput = output
  try watcher.run()
  defer {
    if watcher.isRunning {
      watcher.terminate()
      watcher.waitUntilExit()
    }
  }
  let report = try #require(try output.fileHandleForReading.read(upToCount: 128))
  let pid = try #require(Int32(String(decoding: report, as: UTF8.self)))
  try #require(kill(watcher.processIdentifier, SIGKILL) == 0)
  watcher.waitUntilExit()
  #expect(watcher.terminationStatus == SIGKILL)
  let detached = DispatchTime.now().uptimeNanoseconds
  usleep(150_000)
  let client = try session.attach()
  #expect(kill(pid, 0) == 0)
  #expect(try client.terminal.text().contains("AFTER 界 pid=\(pid)"))
  #expect(try !client.terminal.text().contains("BEFORE"))
  let stamp = try client.terminal.text().split(separator: " ").last
  #expect(UInt64(try #require(stamp)) ?? 0 > detached)
  let state = try client.terminal.state()
  #expect(state.alternate && state.paste && !state.visible)
  #expect(state.x == 16 && state.y == 8)
}

@Test func resizeUpdatesPTYAndBothTerminals() throws {
  let session = try start()
  let client = try session.attach()
  try client.awaitText("READY")
  try client.resize()
  try client.send(UInt8(ascii: "d"))
  try client.awaitText("80x24")
  let live = try client.terminal.state()
  let restored = try session.attach().terminal.state()
  #expect(live.columns == 80 && live.rows == 24)
  #expect(restored.columns == 80 && restored.rows == 24)
}

@Test func handoffKeepsEachRowOnceInOrder() throws {
  let session = try start()
  do {
    let client = try session.attach()
    try client.awaitText("READY")
    try client.send(UInt8(ascii: "a"))
    try client.awaitText("BEFORE")
    try client.send(UInt8(ascii: "s"))
    try client.awaitText("row-2\n")
  }
  usleep(40_000)
  let client = try session.attach()
  let snapshot = try client.terminal.text()
  #expect(snapshot.contains("120x40 READY"))
  #expect(snapshot.contains("row-5\n"))
  #expect(!snapshot.contains("END"))
  try client.awaitText("END")
  let rows = try client.terminal.text().split(separator: "\n").dropFirst().dropLast()
  #expect(rows.map(String.init) == (0..<100).map { "row-\($0)" })
}

@Test func deliversOneKeyAfterReconnect() throws {
  let session = try start()
  try session.attach().awaitText("READY")
  let client = try session.attach()
  try client.send(UInt8(ascii: "e"))
  try client.send(UInt8(ascii: "d"))
  try client.awaitText("\n120x40")
  #expect(try client.terminal.text().hasSuffix("READY\n[E1]\n120x40"))
}

@Test func confirmsDetachDuringOutputAndKeepsTheSessionUsable() throws {
  let session = try start()
  do {
    let client = try session.attach()
    try client.awaitText("READY")
    try client.send(UInt8(ascii: "f"))
    try client.awaitText("[0000]")
  }
  try session.waitForDetach()
  let next = try session.attach()
  try next.awaitText("[9999]")
  try next.send(UInt8(ascii: "e"))
  try next.awaitText("[E1]")
  #expect(try next.terminal.text().hasSuffix("[9999]\n\n[E1]"))
}

@Test func floodEndsOnVisibleLastMarkerWithBoundedHistory() throws {
  let session = try start()
  let client = try session.attach()
  try client.awaitText("READY")
  try client.send(UInt8(ascii: "f"))
  try client.awaitText("[9999]")
  let restored = try session.attach().terminal.text()
  #expect(try restored == client.terminal.text())
  #expect(restored.hasSuffix("[9999]"))
  #expect(restored.contains("[9950]"))
  #expect(!restored.contains("[9000]"))
}

@Test func normalScreenMarkerEndsTheSetupOutput() throws {
  let session = try start()
  let client = try session.attach()
  try client.awaitText("READY")
  try client.send(UInt8(ascii: "a"))
  try client.awaitText("BEFORE")
  try client.send(UInt8(ascii: "n"))
  try client.awaitText("NORMAL")
  try client.send(UInt8(ascii: "e"))
  try client.awaitText("[E1]")
  #expect(try client.terminal.text().hasSuffix("NORMAL\n[E1]"))
}

@Test func releaseWorkloadReportsSamples() throws {
  let report = try benchmark(binary: binary)
  #expect(report.echo.count == 100)
  #expect(report.attach.count == 20)
  #expect(report.cold.count == 20)
  #expect(report.serverKiB > 0)
  #expect(report.flood > 0)
}

@Test func onlyServerAnswersCursorQuery() throws {
  let session = try start()
  let client = try session.attach()
  try client.awaitText("READY")
  try client.send(UInt8(ascii: "r"))
  try client.awaitText("CPR OK")
  try client.send(UInt8(ascii: "d"))
  try client.awaitText("\n120x40")
}

@Test func detachedOutputIsAlreadyInTheNextSnapshot() throws {
  let session = try start()
  try session.attach().awaitText("READY")
  try session.waitForDetach()
  try session.stepWhileDetached(UInt8(ascii: "e"), expecting: Data("\r\n[E1]".utf8))
  let next = try session.attach()
  #expect(try next.terminal.text().hasSuffix("READY\n[E1]"))
  try next.send(UInt8(ascii: "e"))
  var live = Data()
  while live.count < 6 { live.append(try next.receive()) }
  #expect(live == Data("\r\n[E2]".utf8))
}

@Test func detachedOutputAfterTheBarrierCannotOverwriteTheNextEvent() throws {
  let session = try start()
  try session.attach().awaitText("READY")
  try session.waitForDetach()
  try session.stepWhileDetached(UInt8(ascii: "e"), expecting: Data("\r\n[".utf8))
  try session.attach().awaitText("[E1]")
  try session.waitForDetach()
}
