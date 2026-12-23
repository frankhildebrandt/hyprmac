import Foundation
import HyprIPC

/// One loop owns stdout. A partial input line must not delay a catalog change.
struct MCPServer {
  let discovery: ToolDiscovery
  private var previous: [Command]?
  private var nextCheck: ContinuousClock.Instant?

  init(discovery: ToolDiscovery) {
    self.discovery = discovery
  }

  mutating func run() throws {
    let input = FileHandle.standardInput
    var pending = Data()
    while true {
      let timeout = nextCheck.map {
        Int32(max(0, ContinuousClock.now.duration(to: $0) / .milliseconds(1)))
      }
      if timeout == 0 {
        try notifyIfChanged(discovery.commands())
        continue
      }
      var source = pollfd(fd: input.fileDescriptor, events: Int16(POLLIN), revents: 0)
      let events = poll(&source, 1, timeout ?? -1)
      if events < 0 && errno == EINTR { continue }
      guard events >= 0 else { throw CommandError("Cannot read standard input") }
      if events == 0 { continue }
      let data = input.availableData
      if data.isEmpty {
        if !pending.isEmpty { try receive(pending) }
        return
      }
      pending.append(data)
      while let end = pending.firstIndex(of: 10) {
        try receive(pending[..<end])
        pending.removeSubrange(...end)
      }
      guard pending.count <= 1_048_576 else { throw CommandError("Message too large") }
    }
  }

  private mutating func receive(_ data: Data) throws {
    guard data.count <= 1_048_576 else { throw CommandError("Message too large") }
    let line = String(decoding: data, as: UTF8.self)
    let request = try? Wire.decode(line)
    let method = request?["method"] as? String
    let valid =
      request?["jsonrpc"] as? String == "2.0"
      && (request?["params"] == nil || request?["params"] is Message)
    if valid, method == "notifications/initialized", request?["id"] == nil, previous != nil {
      try notifyIfChanged(discovery.commands())
      return
    }

    let needsCatalog =
      valid && request?["id"] != nil
      && (method == "initialize" || method == "tools/list" || method == "tools/call")
    let commands = needsCatalog ? discovery.commands() : []
    let response = RPC.reply(line, mcp: true, commands: commands) { args in
      try Client.call(args, session: discovery.session, commands: commands)
    }
    if let response {
      if valid, method == "initialize" {
        nextCheck = nil
        previous = commands
      }
      try write(response)
    }
    if needsCatalog, nextCheck != nil { try notifyIfChanged(commands) }
  }

  private func signature(_ commands: [Command]) throws -> String {
    try Wire.encode(["tools": commands.sorted { $0.name < $1.name }.map(\.schema)])
  }

  private mutating func notifyIfChanged(_ commands: [Command]) throws {
    nextCheck = .now + .seconds(1)
    guard let previous, previous != commands else { return }
    self.previous = commands
    guard try signature(previous) != signature(commands) else { return }
    try write(#"{"jsonrpc":"2.0","method":"notifications/tools/list_changed"}"#)
  }

  private func write(_ line: String) throws {
    try FileHandle.standardOutput.write(contentsOf: Data((line + "\n").utf8))
  }
}
