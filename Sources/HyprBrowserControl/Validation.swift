import Foundation
import HyprIPC

extension BrowserCommand {
  package static let editing = ["undo", "redo", "cut", "copy", "paste", "select_all"]
  package static let closeDecisions = ["cancel", "discard"]

  func validate(field: String, value: String) throws {
    switch field {
    case "scope":
      guard PinScope(rawValue: value) != nil else {
        throw CommandError("Expected workspace or window")
      }
    case "request":
      guard UUID(uuidString: value) != nil else { throw CommandError("Expected close request ID") }
    case "decision":
      guard Self.closeDecisions.contains(value) else {
        throw CommandError("Expected cancel or discard")
      }
    case "input":
      guard !value.isEmpty, value.utf8.count <= 16_384 else {
        throw CommandError("Expected an address or search query")
      }
    case "destination":
      guard LocationTarget(rawValue: value) != nil else {
        throw CommandError("Expected current or new")
      }
    case "operation":
      guard Self.editing.contains(value) else { throw CommandError("Unknown editing operation") }
    case "view":
      guard value == "configured" || BrowserMode(rawValue: value) != nil else {
        throw CommandError("Unknown browser view")
      }
    case "address": _ = try BrowserAddress.resolve(value)
    case "window" where value == "current" || UUID(uuidString: value) != nil: break
    case "workspace" where self == .switchWorkspace && UUID(uuidString: value) != nil: break
    case "window", "workspace", "name": try Self.checkName(value)
    case "query":
      guard !value.isEmpty, value.utf8.count <= 1024 else {
        throw CommandError("Invalid tab search")
      }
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
