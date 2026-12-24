import Foundation
import HyprIPC

typealias Object = Message
typealias RPC = Wire

extension RPC {
  static func reply(
    _ text: String, mcp: Bool, commands: [Command] = Command.all,
    execute: ([String]) throws -> Object
  ) -> String? {
    Wire.reply(
      text, commands: mcp ? commands : Command.desktop, app: mcp ? nil : .desktop,
      validate: { command, args in
        if mcp {
          try command.validateInput(args)
        } else {
          _ = try Command.parse(args)
        }
      },
      mcp: mcp, discovery: { discovery($0, params: $1, commands: commands) }, execute: execute)
  }
}

extension Command {
  var schema: Object {
    let input: Object = [
      "type": "object", "properties": properties, "required": fields, "additionalProperties": false,
    ]
    return ["name": tool, "description": toolDescription, "inputSchema": input]
  }

  /// An agent calls other commands by the names of their tools.
  private var toolDescription: String {
    description.replacing(/[a-z0-9]+(\.[a-z0-9]+)+/) { match in
      let name = String(match.output.0)
      return Self.all.first { $0.name == name }?.tool ?? name
    }
  }
}
