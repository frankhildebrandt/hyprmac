import Foundation
import HyprIPC

extension BrowserCommand {
  func validate(field: String, value: String) throws {
    switch field {
    case "address": _ = try BrowserAddress.resolve(value)
    case "window" where value == "current" || UUID(uuidString: value) != nil: break
    case "workspace" where self == .switchWorkspace && UUID(uuidString: value) != nil: break
    case "window", "workspace", "name": try Self.checkName(value)
    case "offset":
      guard let offset = Int(value), offset >= 0 else { throw CommandError("Invalid tab offset") }
    case "tab":
      guard value == "current" || UUID(uuidString: value) != nil else {
        throw CommandError("Expected a tab UUID or current")
      }
    default: throw CommandError("Unknown browser field")
    }
  }

  package static func checkName(_ name: String) throws {
    guard !name.isEmpty, name != "current", name.utf8.count <= 256, UUID(uuidString: name) == nil,
      name == name.trimmingCharacters(in: .whitespacesAndNewlines),
      name.rangeOfCharacter(from: .controlCharacters) == nil
    else { throw CommandError("Invalid browser name") }
  }
}
