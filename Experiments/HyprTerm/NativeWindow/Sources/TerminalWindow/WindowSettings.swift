import Foundation
import HyprConfig

public struct WindowSettings: Sendable {
  public let closeKey: String
  private let translations: AppText

  /// Only local menu bindings and the language option are available to the prototype.
  public init(config: URL, bundle: Bundle = .main) {
    let settings = Self.read(config)
    translations = AppText(settings?.language, bundle: bundle)
    closeKey = settings?.key ?? ""
  }

  public func text(_ english: String) -> String { translations(english) }

  private static func read(_ file: URL) -> (language: AppLanguage?, key: String)? {
    guard (try? file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
    else { return nil }
    let declarations = #"setfenv(config, {option=record("option"), bind=record("bind")})"#
    guard let options = try? LuaReader.read(file, declarations: declarations) else { return nil }
    var language: AppLanguage?
    var key = ""
    for fields in options {
      guard fields.count == 3 else { return nil }
      switch fields[0] {
      case "option" where language == nil && fields[1] == "language":
        guard let value = AppLanguage(rawValue: fields[2]) else { return nil }
        language = value
      case "bind" where key.isEmpty && fields[2] == "app.close_terminal":
        guard let shortcut = fields[1].lowercased().wholeMatch(of: /cmd\+([a-z])/) else {
          return nil
        }
        key = String(shortcut.1)
      default: return nil
      }
    }
    return (language, key)
  }
}
