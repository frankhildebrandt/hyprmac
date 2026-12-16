import Foundation

enum Paths {
  static let home = FileManager.default.homeDirectoryForCurrentUser
  static let test = ProcessInfo.processInfo.environment["HYPRMAC_TEST_SESSION"].flatMap(
    UUID.init(uuidString:))
  static let directory =
    test.map { URL(fileURLWithPath: "/private/tmp/hyprmac-" + $0.uuidString) }
    ?? home.appendingPathComponent(".hyprmac")
  static let config =
    test == nil
    ? home.appendingPathComponent(".config/hyprmac/config.lua")
    : directory.appendingPathComponent("config.lua")
}

public enum Client {
  static func request(_ arguments: [String]) throws -> String {
    var args = arguments
    if args.count >= 2, !args[0].contains(".") {
      args = [args[0] + "." + args[1]] + args.dropFirst(2)
    }
    let command = try Command.parse(args)
    let params = Dictionary(uniqueKeysWithValues: zip(command.fields, args.dropFirst()))
    return try RPC.encode(["jsonrpc": "2.0", "id": 1, "method": command.name, "params": params])
  }

  static func call(_ args: [String]) throws -> Object {
    let line = try request(args)
    let response = try LocalSocket.call(
      Paths.directory.appendingPathComponent("control.sock").path, line: line)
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
