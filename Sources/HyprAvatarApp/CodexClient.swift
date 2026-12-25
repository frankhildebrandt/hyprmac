import Foundation
import HyprIPC
import Synchronization

/// Calls the tools of ChatGPT through Codex on this Mac. The user has signed in there, so HyprAvatar never sees a key.
/// No model takes part. One program serves all calls and starts again after it has quit.
final class CodexClient: Sendable {
  private let folders: [String]
  private let patience: Double
  private let session = Mutex<CodexSession?>(nil)

  init(folders: [String] = ["/opt/homebrew/bin", "/usr/local/bin"], patience: Double = 60) {
    (self.folders, self.patience) = (folders, patience)
  }

  /// Wait for the answer of a tool. This belongs on a background queue.
  func call(_ tool: String, _ arguments: Message) throws -> Message {
    let session = try open()
    return try session.server.ask(
      "mcpServer/tool/call",
      [
        "threadId": session.thread, "server": "codex_apps", "tool": tool, "arguments": arguments,
      ])
  }

  /// Several calls may come at once, but only the first one starts the program.
  private func open() throws -> CodexSession {
    try session.withLock { session in
      if let session, session.server.isRunning { return session }
      session = nil
      let programs = folders.map { "\($0)/codex" }
      guard let program = programs.first(where: FileManager.default.isExecutableFile) else {
        throw CommandError(
          "This voice needs the command line tool codex. Install it and sign in with codex login.")
      }
      let next = try CodexSession(program: program, patience: patience)
      session = next
      return next
    }
  }
}

/// A thread of Codex that nobody talks to. It only lends its connection to the tools.
private struct CodexSession: Sendable {
  let server: CodexServer
  let thread: String

  /// The plugins and MCP servers of the user stay off, because every one of them would start a program.
  init(program: String, patience: Double) throws {
    server = try CodexServer(
      program: program, arguments: ["--disable", "plugins", "app-server"], patience: patience)
    _ = try server.ask(
      "initialize",
      [
        "clientInfo": ["name": "hypravatar", "title": "HyprAvatar", "version": "1"],
        "capabilities": ["experimentalApi": true],
      ])
    try server.tell(["method": "initialized"])
    let config = try server.ask("config/read", [:])["config"] as? Message
    let servers = config?["mcp_servers"] as? Message ?? [:]
    let answer = try server.ask(
      "thread/start",
      [
        "ephemeral": true, "sandbox": "read-only", "approvalPolicy": "never",
        "cwd": FileManager.default.temporaryDirectory.path,
        "config": ["mcp_servers": servers.mapValues { _ in ["enabled": false] }],
      ])
    guard let id = (answer["thread"] as? Message)?["id"] as? String else {
      throw CommandError("Codex: The answer holds no thread")
    }
    thread = id
  }
}
