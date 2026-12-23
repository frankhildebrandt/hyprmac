import Foundation
import HyprIPC

typealias Object = Message
typealias RPC = Wire

extension RPC {
  static func reply(_ text: String, mcp: Bool, execute: ([String]) throws -> Object) -> String? {
    Wire.reply(
      text, commands: mcp ? Command.all : Command.desktop, app: mcp ? nil : .desktop,
      validate: { _ = try Command.parse($0) },
      mcp: mcp, discovery: { discovery($0, params: $1) }, execute: execute)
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
