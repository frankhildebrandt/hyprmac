import Foundation

/// A destination is supplied by the caller, never by the clicked page or its contents.
public enum BrowserLinkTarget: RawRepresentable, Equatable, Sendable {
  case newWindow
  case newTab
  case named(String)

  public init?(rawValue: String) {
    switch rawValue {
    case "new_window": self = .newWindow
    case "new_tab": self = .newTab
    default:
      let prefix = "window:"
      guard rawValue.hasPrefix(prefix) else { return nil }
      let name = String(rawValue.dropFirst(prefix.count))
      guard Self.validName(name) else { return nil }
      self = .named(name)
    }
  }

  package static func validName(_ name: String) -> Bool {
    !name.isEmpty && name != "current" && name.utf8.count <= 256 && UUID(uuidString: name) == nil
      && name == name.trimmingCharacters(in: .whitespacesAndNewlines)
      && name.rangeOfCharacter(from: .controlCharacters) == nil
  }

  public var rawValue: String {
    switch self {
    case .newWindow: "new_window"
    case .newTab: "new_tab"
    case .named(let name): "window:" + name
    }
  }
}
