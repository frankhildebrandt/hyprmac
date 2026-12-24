import Foundation
import HyprIPC
import Testing

/// One unchanged CLI process with an open stdin, including while the test waits for a notification.
final class ToolConnection {
  private let process: Process
  private let input = Pipe()
  private let output = Pipe()
  private var received = Data()

  var processIdentifier: pid_t { process.processIdentifier }

  init(_ fixture: ToolFixture, toolsets: String? = nil) throws {
    let options = toolsets.map { ["--toolsets", $0] } ?? []
    process = fixture.client(["mcp"] + options)
    process.standardInput = input
    process.standardOutput = output
    try process.run()
  }

  func send(_ method: String, id: Int? = 1, params: Message = [:]) throws {
    var request: Message = ["jsonrpc": "2.0", "method": method, "params": params]
    request["id"] = id
    try write(Wire.encode(request) + "\n")
  }

  func write(_ text: String) throws {
    try input.fileHandleForWriting.write(contentsOf: Data(text.utf8))
  }

  func next(timeout: Int32 = 3000) throws -> Message? {
    let pipe = output.fileHandleForReading
    while received.firstIndex(of: 10) == nil {
      var source = pollfd(fd: pipe.fileDescriptor, events: Int16(POLLIN), revents: 0)
      guard poll(&source, 1, timeout) > 0 else { return nil }
      let data = pipe.availableData
      guard !data.isEmpty else { throw CommandError("Unexpected EOF from MCP") }
      received.append(data)
    }
    let end = try #require(received.firstIndex(of: 10))
    let line = String(decoding: received[..<end], as: UTF8.self)
    received.removeSubrange(...end)
    return try Wire.decode(line)
  }

  func initialize() throws {
    try send("initialize")
    try #require(try next()?["result"] != nil)
    try send("notifications/initialized", id: nil)
  }

  func expectChange() throws {
    let response = try #require(try next())
    #expect(response["method"] as? String == "notifications/tools/list_changed")
    #expect(response["id"] == nil)
  }

  func list() throws -> [Message] {
    try send("tools/list")
    let result = try #require(try next()?["result"] as? Message)
    return try #require(result["tools"] as? [Message])
  }

  func call(_ tool: String, _ arguments: Message = [:]) throws -> Message {
    try send("tools/call", params: ["name": tool, "arguments": arguments])
    return try #require(try next())
  }

  deinit {
    try? input.fileHandleForWriting.close()
    try? output.fileHandleForReading.close()
    if process.isRunning { process.waitUntilExit() }
  }
}
