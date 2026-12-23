import Foundation
import HyprIPC

extension ToolApp {
  static let catalogLimit = 512 * 1024
  private static let methods = Dictionary(grouping: Command.all, by: \.tool)

  /// Only a valid method-not-found reply identifies an older server without a catalog.
  func readReply(_ line: String) throws -> [Command]? {
    let response = try Wire.decode(line)
    guard response.count == 3, response["jsonrpc"] as? String == "2.0",
      let id = response["id"] as? NSNumber, CFGetTypeID(id) != CFBooleanGetTypeID(), id == 1
    else { throw CommandError("Invalid catalog reply") }
    if let error = response["error"] as? Message, error["code"] as? Int == -32601,
      error["message"] is String
    {
      return nil
    }
    guard let catalog = response["result"] as? Message else {
      throw CommandError("Missing catalog")
    }
    return try readCatalog(catalog)
  }

  func readCatalog(_ data: Data) throws -> [Command] {
    guard data.count <= Self.catalogLimit,
      let catalog = try JSONSerialization.jsonObject(with: data) as? Message
    else { throw CommandError("Invalid tool catalog") }
    return try readCatalog(catalog)
  }

  func readCatalog(_ catalog: Message) throws -> [Command] {
    guard Set(catalog.keys) == ["version", "bundleIdentifier", "commands"],
      let version = catalog["version"] as? NSNumber, CFGetTypeID(version) != CFBooleanGetTypeID(),
      version == 1, catalog["bundleIdentifier"] as? String == bundleIdentifier,
      let commands = catalog["commands"] as? [Message], commands.count <= 256
    else { throw CommandError("Invalid tool catalog") }
    let actions = try commands.map(readCommand)
    guard Set(actions.map(\.tool)).count == actions.count else {
      throw CommandError("Duplicate tool name")
    }
    return actions
  }

  private func readCommand(_ entry: Message) throws -> Command {
    guard Set(entry.keys) == ["name", "description", "fields", "properties"],
      let name = entry["name"] as? String, name.utf8.count <= 128,
      name.wholeMatch(of: /[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+/) != nil,
      Self(method: name) == self,
      let description = entry["description"] as? String, Self.safeText(description),
      let fields = entry["fields"] as? [String], fields.count <= 32,
      fields.allSatisfy(Self.fieldName), Set(fields).count == fields.count,
      let properties = entry["properties"] as? [String: Message],
      Set(fields) == Set(properties.keys), properties.values.allSatisfy({ ToolSchema.valid($0) })
    else { throw CommandError("Invalid tool definition") }
    let strings = properties.filter { $0.value["type"] as? String == "string" }.keys
    let command = Command(
      name, fields, description, stringFields: Set(strings),
      schemas: try properties.mapValues(Wire.encode), fromCatalog: true)
    guard Self.methods[command.tool]?.contains(where: { $0.name != name }) != true else {
      throw CommandError("Conflicting tool name")
    }
    return command
  }

  static func fieldName(_ name: String) -> Bool {
    name.utf8.count <= 64 && name.wholeMatch(of: /[a-zA-Z][a-zA-Z0-9_]*/) != nil
  }

  static func safeText(_ text: String) -> Bool {
    !text.isEmpty && text.utf8.count <= 1024
      && text.rangeOfCharacter(from: .controlCharacters.union(.newlines)) == nil
  }
}
