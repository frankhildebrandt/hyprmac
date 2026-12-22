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
  private static func normalized(_ arguments: [String]) -> [String] {
    var args = arguments
    if args.count >= 2, !args[0].contains(".") {
      let count = Command.all.contains { $0.name == args.prefix(2).joined(separator: ".") } ? 2 : 3
      args = [args.prefix(count).joined(separator: ".")] + args.dropFirst(count)
    }
    return args
  }

  static func request(_ arguments: [String]) throws -> String {
    let args = normalized(arguments)
    let command = try Command.parse(args)
    let params = Dictionary(uniqueKeysWithValues: zip(command.fields, args.dropFirst()))
    return try RPC.encode(["jsonrpc": "2.0", "id": 1, "method": command.name, "params": params])
  }

  static func call(_ args: [String]) throws -> Object {
    try call(args, session: Paths.test)
  }

  static func call(_ args: [String], session: UUID?) throws -> Object {
    let line = try request(args)
    let endpoint: Endpoint
    switch args.first?.split(separator: ".").first {
    case "browser": endpoint = .browser
    case "voice": endpoint = .voice
    case "avatar": endpoint = .avatar
    case "terminal":
      let pid = try session == nil ? TerminalLaunch.targetPID(for: normalized(args)[0]) : getpid()
      endpoint = .terminal(pid)
    default: endpoint = .desktop
    }
    let response = try endpoint.call(line, session: session)
    let message = try RPC.decode(response)
    if let result = message["result"] as? Object { return result }
    let error = message["error"] as? Object
    throw CommandError(error?["message"] as? String ?? "Invalid response")
  }

  public static func run(_ args: [String]) throws {
    if args == ["mcp"] {
      while let line = readLine() {
        if let result = RPC.reply(line, mcp: true, execute: call) {
          try FileHandle.standardOutput.write(contentsOf: Data((result + "\n").utf8))
        }
      }
    } else if args.isEmpty || args == ["--help"] {
      print("hyprmacctl mcp   (MCP over stdio)")
      for command in Command.all {
        print(
          "hyprmacctl", command.name.replacingOccurrences(of: ".", with: " "),
          command.fields.map { "<\($0)>" }.joined(separator: " "), "-", command.description)
      }
    } else {
      print(try RPC.encode(call(args)))
    }
  }
}
