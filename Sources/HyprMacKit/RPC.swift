import Foundation
import HyprBrowserControl
import HyprIPC

typealias Object = Message
typealias RPC = Wire

extension RPC {
  static func reply(_ text: String, mcp: Bool, execute: ([String]) throws -> Object) -> String? {
    Wire.reply(
      text, commands: mcp ? Command.all : Command.desktop, validate: { _ = try Command.parse($0) },
      mcp: mcp, discovery: { discovery($0, params: $1) }, execute: execute)
  }
}

extension Command {
  var schema: Object {
    var properties: Object = [:]
    for field in fields {
      let type =
        ["enabled", "floating"].contains(field)
        ? "boolean" : ["ratio", "x", "y", "width", "height"].contains(field) ? "number" : "string"
      if let schema = schemas[field] {
        properties[field] = try? Wire.decode(schema)
      } else if name == "voice.word.set" && field == "sharing" {
        properties[field] =
          ["type": "string", "enum": VoiceWordCommand.Sharing.allCases.map(\.rawValue)] as Object
      } else if name == "voice.word.favorite" && field == "favorite" {
        properties[field] = ["type": "string", "enum": ["on", "off"]] as Object
      } else if name == "terminal.view.open" && field == "section" {
        properties[field] =
          ["type": "string", "enum": TerminalViewCommand.Section.allCases.map(\.rawValue)] as Object
      } else if name == "terminal.view.set" && field == "key" {
        properties[field] =
          ["type": "string", "enum": TerminalViewCommand.Key.allCases.map(\.rawValue)] as Object
      } else if field == "decision" {
        properties[field] = ["type": "string", "enum": BrowserCommand.closeDecisions] as Object
      } else if field == "placement" {
        properties[field] = ["type": "string", "enum": BrowserCommand.placements] as Object
      } else if field == "page" {
        properties[field] = ["type": "string", "enum": BrowserCommand.pages] as Object
      } else if field == "scope" {
        properties[field] = ["type": "string", "enum": PinScope.allCases.map(\.rawValue)] as Object
      } else if field == "destination" {
        properties[field] =
          ["type": "string", "enum": LocationTarget.allCases.map(\.rawValue)] as Object
      } else if field == "operation" {
        properties[field] = ["type": "string", "enum": BrowserCommand.editing] as Object
      } else if field == "view" {
        properties[field] =
          ["type": "string", "enum": BrowserMode.allCases.map(\.rawValue) + ["configured"]]
          as Object
      } else if field == "offset" {
        properties[field] = ["type": "integer", "minimum": 0] as Object
      } else if field == "points" {
        properties[field] = ["type": "integer", "minimum": 2] as Object
      } else if field == "mode" {
        properties[field] = ["type": type, "enum": modes] as Object
      } else if field == "layout" {
        properties[field] = ["type": type, "enum": Layout.allCases.map(\.rawValue)] as Object
      } else if field == "monitor" {
        properties[field] = [
          "type": type, "description": "main, portrait or a display UUID from desktop_status",
        ]
      } else if field == "direction" {
        properties[field] = ["type": type, "enum": Direction.allCases.map(\.rawValue)] as Object
      } else {
        properties[field] = ["type": type]
      }
    }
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
