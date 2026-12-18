import Foundation
import Native
import VTSession

public struct Report: CustomStringConvertible {
  public let echo: [Double]
  public let attach: [Double]
  public let cold: [Double]
  public let serverKiB: Int64
  let childKiB: Int64
  let driverKiB: Int64
  public let flood: Double
  let retainedRows: Int

  public var description: String {
    """
    Echo \(summary(echo))
    Attach \(summary(attach))
    Cold \(summary(cold))
    RSS KiB server=\(serverKiB) child=\(childKiB) driver=\(driverKiB)
    Flood \(flood) ms, \(800 / flood) MB/s, retained=\(retainedRows)
    """
  }

  private func summary(_ samples: [Double]) -> String {
    let sorted = samples.sorted()
    func rank(_ p: Int) -> Double { sorted[(samples.count * p + 99) / 100 - 1] }
    return "n=\(samples.count) p50=\(rank(50)) ms p95=\(rank(95)) ms"
  }
}

private func elapsed(_ start: DispatchTime) -> Double {
  Double(DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds) / 1e6
}

private func echoAndOpenScreen(_ client: Client) throws -> ([Double], pid_t) {
  try client.awaitText("120x40 READY")
  let report = try client.terminal.text()
  guard let pid = pid_t(report.dropFirst(4).prefix(while: { $0.isNumber })) else {
    throw Failure.invalid
  }
  var samples = [Double]()
  for i in 1...110 {
    let expected = Data("\r\n[E\(i)]".utf8)
    var reply = Data()
    let start = DispatchTime.now()
    try client.send(UInt8(ascii: "e"))
    while reply.count < expected.count { reply.append(try client.receive()) }
    let duration = elapsed(start)
    guard reply == expected else { throw Failure.invalid }
    if i > 10 { samples.append(duration) }
  }
  try client.send(UInt8(ascii: "a"))
  try client.awaitText("BEFORE")
  try client.send(UInt8(ascii: "m"))
  try client.awaitText("FULL 界 pid=\(pid)")
  return (samples, pid)
}

private func reconnect(_ session: Session, marker: String) throws -> Double {
  let start = DispatchTime.now()
  let client = try session.attach()
  guard try client.terminal.text() == marker else { throw Failure.invalid }
  return elapsed(start)
}

private func coldAttach(binary: URL, path: String, marker: String) throws -> Double {
  let process = Process()
  let output = Pipe()
  process.executableURL = binary
  process.arguments = ["read", path]
  process.standardOutput = output
  let expected = Data(marker.utf8)
  let start = DispatchTime.now()
  try process.run()
  defer { process.waitUntilExit() }
  let report = try output.fileHandleForReading.read(upToCount: expected.count)
  let duration = elapsed(start)
  guard report == expected else { throw Failure.invalid }
  return duration
}

private func throughput(_ client: Client) throws -> (Double, Int) {
  try client.send(UInt8(ascii: "n"))
  try client.awaitText("NORMAL")
  var bytes = 0
  let start = DispatchTime.now()
  try client.send(UInt8(ascii: "f"))
  while bytes < 800000 { bytes += try client.receive().count }
  let text = try client.terminal.text()
  guard bytes == 800000, text.hasSuffix("[9999]") else { throw Failure.invalid }
  let duration = elapsed(start)
  let rows = text.split(separator: "\n")
  guard (40..<1000).contains(rows.count) else { throw Failure.invalid }
  for (i, row) in zip((10000 - rows.count)..<10000, rows) {
    guard row.count == 78, row.hasSuffix("[\(i)]") else { throw Failure.invalid }
  }
  return (duration, rows.count)
}

public func benchmark(binary: URL) throws -> Report {
  let session = try Session(binary: binary)
  let (echo, pid) = try echoAndOpenScreen(session.attach())
  try session.waitForDetach()
  let marker = "FULL 界 pid=\(pid)"
  var attach = [Double]()
  for _ in 0..<20 {
    attach.append(try reconnect(session, marker: marker))
    try session.waitForDetach()
  }
  var cold = [Double]()
  for _ in 0..<20 {
    cold.append(try coldAttach(binary: binary, path: session.path, marker: marker))
    try session.waitForDetach()
  }
  let server = try checked(resident_kib(session.pid))
  let fixture = try checked(resident_kib(pid))
  let driver = try checked(resident_kib(getpid()))
  let client = try session.attach()
  let (duration, count) = try throughput(client)
  try client.send(UInt8(ascii: "q"))
  guard session.wait() == 17 else { throw Failure.invalid }
  return Report(
    echo: echo, attach: attach, cold: cold, serverKiB: server, childKiB: fixture, driverKiB: driver,
    flood: duration, retainedRows: count)
}
