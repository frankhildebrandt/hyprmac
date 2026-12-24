import Foundation

package typealias Message = [String: Any]

package enum Wire {
  /// JSON has no infinite numbers, and JSONSerialization would end the process.
  package static func encode(_ object: Message) throws -> String {
    guard JSONSerialization.isValidJSONObject(object) else {
      throw CommandError("Expected values that JSON can hold")
    }
    let data = try JSONSerialization.data(
      withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes])
    return String(decoding: data, as: UTF8.self)
  }

  package static func decode(_ text: String) throws -> Message {
    guard let object = try JSONSerialization.jsonObject(with: Data(text.utf8)) as? Message else {
      throw CommandError("Expected object")
    }
    return object
  }

  package static func reply(
    _ text: String, commands: [Action], app: ToolApp? = nil,
    validate: (Action, [String]) throws -> Void = { _, _ in },
    mcp: Bool = false, discovery: (String, Message) -> Message? = { _, _ in nil },
    execute: ([String]) throws -> Message
  ) -> String? {
    var response: Message = ["jsonrpc": "2.0", "id": NSNull()]
    var code = -32700
    do {
      let request = try decode(text)
      code = -32600
      guard request["jsonrpc"] as? String == "2.0", let method = request["method"] as? String else {
        throw CommandError("Invalid request")
      }
      guard let id = request["id"] else { return nil }
      response["id"] = id
      code = -32602
      guard request["params"] == nil || request["params"] is Message else {
        throw CommandError("Expected named parameters")
      }
      let params = request["params"] as? Message ?? [:]
      if let app, method == "tools/catalog" {
        guard params.isEmpty else { throw CommandError("Expected no parameters") }
        response["result"] = app.catalog(commands)
        return try encode(response)
      }
      if mcp, let result = discovery(method, params) {
        response["result"] = result
        return try encode(response)
      }
      code = -32601
      let name = mcp ? params["name"] as? String : method
      guard !mcp || method == "tools/call",
        let command = commands.first(where: {
          (mcp ? $0.tool : $0.name) == name
        })
      else { throw CommandError("Unknown method") }
      code = -32602
      if mcp, params["arguments"] != nil, !(params["arguments"] is Message) {
        throw CommandError("Expected named arguments")
      }
      let values = mcp ? params["arguments"] as? Message ?? [:] : params
      let args = try arguments(for: command, from: values, mcp: mcp)
      try validate(command, args)
      code = -32000
      let result = try execute(args)
      if mcp {
        response["result"] = ["content": [["type": "text", "text": try encode(result)]]]
      } else {
        response["result"] = result
      }
      return try encode(response)
    } catch {
      response["result"] = nil
      response["error"] = ["code": code, "message": error.localizedDescription] as Message
    }
    return try? encode(response)
  }

  /// Bring named values into the order of the command line. MCP passes JSON values that match the
  /// schema. The local protocol also accepts the CLI's textual form.
  private static func arguments(for command: Action, from values: Message, mcp: Bool) throws
    -> [String]
  {
    guard Set(values.keys) == Set(command.fields) else { throw CommandError("Invalid parameters") }
    let properties = command.properties
    return try [command.name]
      + command.fields.map { field in
        let type = (properties[field] as? Message)?["type"] as? String
        if mcp, !matches(values[field], type: type) {
          throw CommandError("Invalid value for " + field)
        }
        switch values[field] {
        case let value as String: return value
        case let value as NSNumber where type != "string":
          return CFGetTypeID(value) == CFBooleanGetTypeID()
            ? String(value.boolValue) : value.stringValue
        case let value as Message where command.schemas[field] != nil: return try encode(value)
        default: throw CommandError("Invalid value")
        }
      }
  }

  private static func matches(_ value: Any?, type: String?) -> Bool {
    if value is String { return type == "string" }
    if value is Message { return type == "object" }
    guard let number = value as? NSNumber else { return false }
    if CFGetTypeID(number) == CFBooleanGetTypeID() { return type == "boolean" }
    return type == "number" || (type == "integer" && number is Int)
  }
}
