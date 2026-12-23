import Foundation
import HyprIPC

enum Paths {
  static let home = FileManager.default.homeDirectoryForCurrentUser
  static let test = ProcessInfo.processInfo.environment["HYPRMAC_TEST_SESSION"].flatMap(
    UUID.init(uuidString:))
  static let directory = Endpoint.desktop.directory(session: test)
  static let config =
    test == nil
    ? home.appendingPathComponent(".config/hyprmac/config.lua")
    : directory.appendingPathComponent("config.lua")
}

public enum Client {
  static func request(_ arguments: [String]) throws -> String {
    try ClientRequest(arguments, commands: Command.all).line
  }

  static func call(_ args: [String]) throws -> Object {
    try call(args, session: Paths.test)
  }

  static func call(_ args: [String], session: UUID?, commands: [Command] = Command.all) throws
    -> Object
  {
    let request = try ClientRequest(args, commands: commands)
    let method = request.command.name
    guard let app = ToolApp(method: method) else { throw CommandError("Unknown application") }
    var pid: pid_t?
    if app == .terminal {
      pid = try session == nil ? TerminalLaunch.targetPID(for: method) : getpid()
    }
    guard let endpoint = app.endpoint(terminalPID: pid) else { throw CommandError("No endpoint") }
    let response = try endpoint.call(request.line, session: session)
    let message = try RPC.decode(response)
    if let result = message["result"] as? Object { return result }
    let error = message["error"] as? Object
    throw CommandError(error?["message"] as? String ?? "Invalid response")
  }

  public static func run(_ args: [String]) throws {
    let environment = ProcessInfo.processInfo.environment
    if args.first == "mcp" {
      let apps = try mcpApps(args.dropFirst())
      let discovery = try ToolDiscovery(environment: environment, apps: apps)
      var server = MCPServer(discovery: discovery)
      try server.run()
      return
    }

    let discovery = try ToolDiscovery(environment: environment)
    if args.isEmpty || args == ["--help"] {
      print("hyprmacctl mcp   (MCP over stdio)")
      for command in discovery.commands() {
        print(
          "hyprmacctl", command.name.replacingOccurrences(of: ".", with: " "),
          command.fields.map { "<\($0)>" }.joined(separator: " "), "-", command.description)
      }
    } else {
      let commands = discovery.commands()
      print(try RPC.encode(call(args, session: discovery.session, commands: commands)))
    }
  }

  private static func mcpApps(_ arguments: ArraySlice<String>) throws -> [ToolApp] {
    if arguments.isEmpty { return ToolApp.allCases }
    let toolsets: [String: ToolApp] = [
      "avatar": .avatar, "windows": .desktop, "browser": .browser,
      "terminal": .terminal, "voice": .voice,
    ]
    guard arguments.count == 2, arguments.first == "--toolsets", let list = arguments.last
    else { throw CommandError("Invalid MCP toolset") }
    var selected = Set<ToolApp>()
    for name in list.split(separator: ",", omittingEmptySubsequences: false) {
      guard let app = toolsets[String(name)] else { throw CommandError("Invalid MCP toolset") }
      selected.insert(app)
    }
    return ToolApp.allCases.filter(selected.contains)
  }
}
