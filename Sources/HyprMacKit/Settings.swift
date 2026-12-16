import Foundation

struct Settings: Codable {
  var gap = 8.0
  var bindings: [String: [String]] = [
    "ctrl+alt+1": ["workspace.focus", "1"], "ctrl+alt+2": ["workspace.focus", "2"],
    "ctrl+alt+m": ["layout.set", "master"], "ctrl+alt+d": ["layout.set", "dwindle"],
    "ctrl+alt+n": ["window.focus", "next"],
  ]
  var rules: [Rule] = []

  mutating func reload(_ url: URL) throws {
    var next = Settings()
    if FileManager.default.fileExists(atPath: url.path) {
      next.bindings = [:]
      for fields in try Lua.read(url) { try next.apply(fields) }
    }
    self = next
  }

  private mutating func apply(_ fields: [String]) throws {
    switch (fields[0], fields.count) {
    case ("option", 3) where fields[1] == "gap":
      guard let value = Double(fields[2]), (0...128).contains(value) else {
        throw CommandError("Invalid gap")
      }
      gap = value
    case ("bind", 3...):
      let command = Array(fields.dropFirst(2))
      _ = try Command.parse(command)
      let key = fields[1].lowercased()
      guard bindings[key] == nil else { throw CommandError("Duplicate key binding") }
      bindings[key] = command
    case ("rule", 4...5):
      guard !fields[1].isEmpty, let floating = Bool(fields[3]) else {
        throw CommandError("Invalid rule")
      }
      rules.append(
        Rule(
          bundle: fields[1], title: fields.count == 5 ? fields[4] : nil,
          workspace: fields[2].isEmpty ? nil : fields[2], floating: floating))
    default: throw CommandError("Invalid declaration: " + fields.joined(separator: " "))
    }
  }
}
