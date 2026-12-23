import Foundation
import HyprIPC

struct ClientRequest {
  let command: Command
  let line: String

  init(_ arguments: [String], commands: [Command]) throws {
    let matches = commands.filter { action in
      let count = arguments.count - action.fields.count
      if count == 1 { return arguments.first == action.name }
      let parts = action.name.components(separatedBy: ".")
      return count == parts.count && arguments.starts(with: parts)
    }
    guard matches.count == 1, let action = matches.first else {
      throw CommandError("Unknown command or invalid arguments")
    }
    let values = arguments.suffix(action.fields.count)
    try action.validateInput([action.name] + values)
    command = action
    let params = Dictionary(uniqueKeysWithValues: zip(action.fields, values))
    line = try Wire.encode(["jsonrpc": "2.0", "id": 1, "method": action.name, "params": params])
    guard line.utf8.count <= 1_048_576 else { throw CommandError("Message too large") }
  }
}

extension Command {
  /// Keep domain checks for unchanged contracts. Only the serving app knows new semantics.
  func validateInput(_ args: [String]) throws {
    let properties = self.properties
    if let builtIn = Self.all.first(where: { $0.name == name }),
      builtIn.fields == fields, try Wire.encode(builtIn.properties) == Wire.encode(properties)
    {
      _ = try Self.parse(args)
      return
    }
    for (field, value) in zip(fields, args.dropFirst()) {
      guard let schema = properties[field] as? Message, ToolSchema.accepts(value, as: schema) else {
        throw CommandError("Invalid value for " + field)
      }
    }
  }
}
