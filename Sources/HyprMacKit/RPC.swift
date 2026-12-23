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
    return ["name": tool, "description": description, "inputSchema": input]
  }
}
