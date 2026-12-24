import HyprIPC
import Testing

@testable import HyprMacKit

extension Client {
  static func request(_ arguments: [String]) throws -> String {
    try ClientRequest(arguments, commands: Command.all).line
  }
}

/// The commands that a request would execute, or the code of its error.
struct Dispatched {
  var args: [[String]] = []
  var error: Int?

  init(_ line: String, mcp: Bool) throws {
    let reply = RPC.reply(line, mcp: mcp) {
      args.append($0)
      return ["accepted": true]
    }
    error = (try Wire.decode(#require(reply))["error"] as? Message)?["code"] as? Int
  }
}

func mcpCall(_ tool: String, _ arguments: Message = [:]) throws -> Dispatched {
  try Dispatched(
    Wire.encode([
      "jsonrpc": "2.0", "id": 9, "method": "tools/call",
      "params": ["name": tool, "arguments": arguments] as Message,
    ]), mcp: true)
}

extension Command {
  /// Follow the published schema of a tool to one of its fields, as an agent does.
  func field(_ path: String...) throws -> Message {
    var schema = try #require(self.schema["inputSchema"] as? Message)
    for key in path {
      schema = try #require((schema["properties"] as? Message)?[key] as? Message)
    }
    return schema
  }
}
