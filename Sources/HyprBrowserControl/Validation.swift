import Foundation
import HyprIPC

extension BrowserCommand {
  package static let placements = ["tab", "window"]
  package static let pages = ["first", "next"]
  package static let editing = ["undo", "redo", "cut", "copy", "paste", "select_all"]
  package static let closeDecisions = ["cancel", "discard"]

  func validate(field: String, value: String) throws {
    switch field {
    case "target":
      guard BrowserLinkTarget(rawValue: value) != nil else {
        throw CommandError("Invalid browser link target")
      }
    case "url":
      guard !BrowserAddress.containsThreadLink(value) else {
        throw CommandError("Use a native T3 tab")
      }
      _ = try BrowserWebAddress.link(value)
    case "requestID":
      guard UUID(uuidString: value) != nil else { throw CommandError("Expected a T3 request UUID") }
    case "key":
      guard UUID(uuidString: value) != nil else { throw CommandError("Expected a catalog key") }
    case "page":
      guard Self.pages.contains(value) else { throw CommandError("Expected first or next") }
    case "message":
      guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
        value.utf8.count <= 16384, !value.utf8.contains(0)
      else { throw CommandError("Expected a T3 message of at most 16384 bytes") }
    case "tab" where self == .sendT3:
      guard UUID(uuidString: value) != nil else { throw CommandError("Expected a T3 tab UUID") }
    case "endpoint":
      guard value.utf8.count <= 2048, URL(string: value, encodingInvalidCharacters: false) != nil
      else { throw CommandError("Invalid MCP endpoint") }
    case "link": _ = try ThreadLink.parse(value)
    case "placement":
      guard Self.placements.contains(value) else { throw CommandError("Expected tab or window") }
    case "start":
      guard try BrowserAddress.resolve(value) != "about:blank" else {
        throw CommandError("A pin needs an HTTP(S) URL")
      }
    case "name" where self == .configurePin: try Self.checkPinName(value)
    case "icon": try Self.checkPinIcon(value)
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
    guard BrowserLinkTarget.validName(name) else { throw CommandError("Invalid browser name") }
  }

  package static func checkPinName(_ name: String) throws {
    guard name.utf8.count <= 256, name == name.trimmingCharacters(in: .whitespacesAndNewlines),
      name.rangeOfCharacter(from: .controlCharacters) == nil
    else { throw CommandError("Invalid pin name") }
  }

  package static func checkPinIcon(_ icon: String) throws {
    if icon.isEmpty { return }
    guard icon.utf8.count <= 64, icon.count == 1, icon.first?.isWhitespace == false,
      icon.unicodeScalars.first?.properties.isDefaultIgnorableCodePoint == false,
      !icon.unicodeScalars.contains(where: { $0.properties.generalCategory == .control })
    else { throw CommandError("Expected one character or emoji as pin icon") }
  }
}
