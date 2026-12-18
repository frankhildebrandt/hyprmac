import Foundation

package func run(fixture: URL) throws -> String {
  let probe = try Probe(fixture: fixture)
  let recovery = try probe.recover(attempts: 20)
  guard recovery.offline.contains("OFFLINE-Ω界-\(recovery.pid)!"),
    !recovery.offline.contains("BEFORE"),
    recovery.state == "1:12:6", try probe.resizeAndType().contains("80x24-count=1!"),
    try probe.normalScreen() == "READY-120x40"
  else { throw Failure("Screen or input mismatch") }
  try probe.resize(columns: 120, rows: 40)
  let memory = try probe.idleMemory()
  let echo = try probe.echo()
  let flood = try probe.flood()
  let status = try probe.finish()
  guard status == "17" else { throw Failure("Unexpected exit: \(status)") }
  return """
    PID=\(recovery.pid) alternate:cursor=\(recovery.state) 80x24-count=1 normal=restored
    attach \(recovery.attaches)
    RSS server=\(memory.serverKiB) KiB child=\(memory.childKiB) KiB
    echo \(echo)
    800000 bytes to last marker=\(flood.elapsed.milliseconds) ms \(flood)
    exit=\(status) cleanup=ok
    """
}

do {
  let directory = URL(filePath: CommandLine.arguments[0]).deletingLastPathComponent()
  print(try run(fixture: directory.appendingPathComponent("Fixture")))
} catch {
  FileHandle.standardError.write(Data("\(error)\n".utf8))
  exit(1)
}
