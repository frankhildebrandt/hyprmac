import Foundation

typealias Object = [String: Any]

enum RPC {
  static func encode(_ object: Object) throws -> String {
    let data = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
    return String(decoding: data, as: UTF8.self)
  }

  static func decode(_ text: String) throws -> Object {
    guard let object = try JSONSerialization.jsonObject(with: Data(text.utf8)) as? Object else {
      throw CommandError("Expected object")
    }
    return object
  }

  static func reply(_ text: String, mcp: Bool, execute: ([String]) throws -> Object) -> String? {
    var response: Object = ["jsonrpc": "2.0", "id": NSNull()]
    var code = -32700
    do {
      let request = try decode(text)
      code = -32600
      guard request["jsonrpc"] as? String == "2.0", let method = request["method"] as? String else {
        throw CommandError("Invalid request")
      }
      guard let id = request["id"] else { return nil }
      response["id"] = id
      let params = request["params"] as? Object ?? [:]
      if mcp, let result = discovery(method, params: params) {
        response["result"] = result
        return try encode(response)
      }
      code = -32601
      let name = mcp ? params["name"] as? String : method
      guard !mcp || method == "tools/call",
        let command = Command.all.first(where: {
          (mcp ? $0.tool : $0.name) == name
        })
      else { throw CommandError("Unknown method") }
      code = -32602
      let values = mcp ? params["arguments"] as? Object ?? [:] : params
      guard Set(values.keys) == Set(command.fields) else {
        throw CommandError("Invalid parameters")
      }
      var args = [command.name]
      for field in command.fields {
        if let value = values[field] as? String {
          args.append(value)
        } else if let value = values[field] as? NSNumber {
          args.append(
            CFGetTypeID(value) == CFBooleanGetTypeID() ? String(value.boolValue) : value.stringValue
          )
        } else {
          throw CommandError("Invalid value")
        }
      }
      _ = try Command.parse(args)
      code = -32000
      let result = try execute(args)
      if mcp {
        response["result"] = ["content": [["type": "text", "text": try encode(result)]]]
      } else {
        response["result"] = result
      }
    } catch {
      response["error"] = ["code": code, "message": error.localizedDescription] as Object
    }
    return try? encode(response)
  }
}

extension Command {
  var schema: Object {
    var properties: Object = [:]
    for field in fields {
      let type =
        ["enabled", "floating"].contains(field)
        ? "boolean" : ["ratio", "x", "y", "width", "height"].contains(field) ? "number" : "string"
      if field == "points" {
        properties[field] = ["type": "integer", "minimum": 2] as Object
      } else if field == "mode" {
        properties[field] = ["type": type, "enum": Self.modes] as Object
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
    return ["name": tool, "description": description, "inputSchema": input]
  }

  var tool: String { name.replacingOccurrences(of: ".", with: "_") }
}
