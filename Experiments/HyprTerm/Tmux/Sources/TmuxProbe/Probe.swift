import Foundation

package final class Probe {
  private let server: Server
  private var client: Client

  package init(fixture: URL) throws {
    server = try Server()
    try server.start(fixture: fixture)
    client = try Client(server)
    try client.receive("READY-120x40")
  }

  private func disconnect() throws {
    guard client.disconnect() else { throw Failure("Expected client loss by SIGKILL") }
    try waitFor("detached") { try server.command("list-clients").isEmpty }
  }

  /// Cross one live handoff, then time fresh clients against a stable frame.
  package func recover(attempts: Int = 1) throws -> (
    pid: String, state: String, attaches: Samples, offline: String
  ) {
    let pid = try server.command("display", "-p", "#{pane_pid}")
    try client.send(UInt8(ascii: "t"))
    try client.receive("BEFORE")
    try disconnect()
    try Data().write(to: server.home.appendingPathComponent("offline"))
    try waitFor("background update") {
      try server.command("capture-pane", "-p").contains("LIVE-")
    }
    let offline = try server.command("capture-pane", "-p")
    client = try Client(server)
    try client.receive("OFFLINE-Ω界-\(pid)!")
    try Data().write(to: server.home.appendingPathComponent("stop"))
    let marker = "AFTER-Ω界-\(pid)!"
    try client.receive(marker)
    var durations: [Duration] = []
    for _ in 0..<attempts {
      try disconnect()
      let elapsed = try ContinuousClock().measure {
        client = try Client(server)
        try client.receive(marker)
      }
      durations.append(elapsed)
    }
    guard try server.command("display", "-p", "#{pane_pid}") == pid else {
      throw Failure("Pane process changed")
    }
    let state = try server.command("display", "-p", "#{alternate_on}:#{cursor_x}:#{cursor_y}")
    return (pid, state, Samples(durations), offline)
  }

  func resize(columns: UInt16, rows: UInt16) throws {
    try client.resize(columns: columns, rows: rows)
    try waitFor("resize") {
      try server.command("display", "-p", "#{pane_width}x#{pane_height}") == "\(columns)x\(rows)"
    }
  }

  package func resizeAndType() throws -> String {
    try resize(columns: 80, rows: 24)
    try client.send(UInt8(ascii: "k"))
    try client.send(UInt8(ascii: "?"))
    try client.receive("80x24-count=1!")
    return try server.command("capture-pane", "-p")
  }

  package func normalScreen() throws -> String {
    try client.send(UInt8(ascii: "n"))
    try client.receive("READY-120x40")
    return try server.command("capture-pane", "-p")
  }

  package func flood() throws -> Scrollback {
    let elapsed = try ContinuousClock().measure {
      try client.send(UInt8(ascii: "f"))
      try client.receive("line-10000!")
    }
    return try Scrollback(server: server, elapsed: elapsed)
  }

  package func finish() throws -> String {
    try server.command("set", "-w", "remain-on-exit", "on")
    try client.send(UInt8(ascii: "q"))
    try waitFor("child exit") {
      try server.command("display", "-p", "#{pane_dead}") == "1"
    }
    let status = try server.command("display", "-p", "#{pane_dead_status}")
    client.disconnect()
    try server.stop()
    guard !FileManager.default.fileExists(atPath: server.home.path) else {
      throw Failure("Private directory still exists")
    }
    return status
  }

  package func echo() throws -> Samples {
    var values: [Duration] = []
    for index in 1...110 {
      let marker = "ECHO-\(index)!"
      let duration = try ContinuousClock().measure {
        try client.send(UInt8(ascii: "e"))
        try client.receive(marker)
      }
      if index > 10 { values.append(duration) }
    }
    return Samples(values)
  }

  package func idleMemory() throws -> (serverKiB: UInt64, childKiB: UInt64) {
    try disconnect()
    let info = try server.command(
      "display", "-p", "#{pid} #{pane_pid} #{pane_width}x#{pane_height}"
    )
    .split(separator: " ")
    guard info.count == 3, info[2] == "120x40", let host = Int32(info[0]),
      let child = Int32(info[1])
    else { throw Failure("Expected idle 120x40 pane: \(info)") }
    let memory = try (rss(host), rss(child))
    client = try Client(server)
    try client.receive("READY-120x40")
    return memory
  }

  private func rss(_ pid: Int32) throws -> UInt64 {
    var info = proc_taskinfo()
    let bytes = Int32(MemoryLayout.size(ofValue: info))
    guard proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &info, bytes) == bytes else {
      throw Failure("Cannot read RSS for \(pid)")
    }
    return info.pti_resident_size / 1024
  }
}
