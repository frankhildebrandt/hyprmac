import HyprIPC

/// Shared checks for the parts of addon.json. Every error names the field to fix.
enum Manifest {
  static let namePattern = "^[a-z][A-Za-z0-9_]{0,47}$"

  static func expect(_ fields: Message, only known: Set<String>, in owner: String) throws {
    if let unknown = fields.keys.sorted().first(where: { !known.contains($0) }) {
      throw CommandError("Unknown field \(unknown) in \(owner)")
    }
  }

  /// Named objects. The names become JavaScript identifiers.
  static func objects(_ value: Any?, in owner: String) throws -> [String: Message] {
    guard let value else { return [:] }
    guard let entries = value as? [String: Message] else {
      throw CommandError("Expected named objects in " + owner)
    }
    if let name = entries.keys.sorted().first(where: { !ScenePatch.matches($0, namePattern) }) {
      throw CommandError("Invalid name \(name) in \(owner). Use up to 48 letters, digits or _.")
    }
    return entries
  }
}
