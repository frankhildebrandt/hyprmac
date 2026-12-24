import Foundation
import HyprIPC

enum Paths {
  static let home = FileManager.default.homeDirectoryForCurrentUser
  static let test = try? session(in: ProcessInfo.processInfo.environment)
  static let directory = Endpoint.desktop.directory(session: test)
  static let config =
    test == nil
    ? home.appendingPathComponent(".config/hyprmac/config.lua")
    : directory.appendingPathComponent("config.lua")

  /// Nil stands for the personal instance. A mistyped test session must never fall back to it.
  static func session(in environment: [String: String]) throws -> UUID? {
    guard let token = environment["HYPRMAC_TEST_SESSION"] else { return nil }
    guard let session = UUID(uuidString: token) else { throw CommandError("Invalid test session") }
    return session
  }
}

public enum Client {
  /// Blocks its thread until the app answers. Only the command line may wait like this.
  static func call(_ args: [String], session: UUID?, commands: [Command] = Command.all) throws
    -> Object
  {
    let (endpoint, line) = try request(args, session: session, commands: commands)
    return try result(of: endpoint.call(line, session: session))
  }

  /// An app that hangs holds no thread of the Swift pool, which also moves the windows.
  @concurrent static func exchange(_ args: [String], session: UUID?) async throws -> Object {
    let (endpoint, line) = try request(args, session: session, commands: Command.all)
    return try await result(of: endpoint.exchange(line, session: session))
  }

  private static func request(_ args: [String], session: UUID?, commands: [Command]) throws
    -> (Endpoint, String)
  {
    let request = try ClientRequest(args, commands: commands)
    let method = request.command.name
    guard let app = ToolApp(method: method) else { throw CommandError("Unknown application") }
    var pid: pid_t?
    if app == .terminal {
      pid = try session == nil ? TerminalLaunch.targetPID(for: method) : getpid()
    }
    guard let endpoint = app.endpoint(terminalPID: pid) else { throw CommandError("No endpoint") }
    return (endpoint, request.line)
  }

  private static func result(of response: String) throws -> Object {
    let message = try RPC.decode(response)
    if let result = message["result"] as? Object { return result }
    let error = message["error"] as? Object
    throw CommandError(error?["message"] as? String ?? "Invalid response")
  }

  public static func run(_ args: [String]) throws {
    if args == ["mcp", "--help"] {
      print(MCPToolsets.help)
      return
    }
    let environment = ProcessInfo.processInfo.environment
    if args.first == "mcp" {
      let apps = try MCPToolsets.parse(args.dropFirst())
      let discovery = try ToolDiscovery(environment: environment, apps: apps)
      var server = MCPServer(discovery: discovery)
      try server.run()
      return
    }

    let discovery = try ToolDiscovery(environment: environment)
    if args.isEmpty || args == ["--help"] {
      print(MCPToolsets.usage)
      for command in discovery.commands() {
        print(
          "hyprmacctl", command.name.replacingOccurrences(of: ".", with: " "),
          command.fields.map { "<\($0)>" }.joined(separator: " "), "-", command.description)
      }
    } else {
      let commands = try discovery.commands(for: args[0].prefix { $0 != "." })
      print(try RPC.encode(call(args, session: discovery.session, commands: commands)))
    }
  }
}
