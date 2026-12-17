import Foundation

struct WorkspaceRule: Codable, Equatable {
  let monitor: String
  let layout: Layout

  static func validateName(_ name: String) throws {
    guard name.utf8.count <= 256, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      name.rangeOfCharacter(from: .controlCharacters) == nil
    else { throw CommandError("Invalid workspace name") }
  }

  init(monitor: String, layout: Layout = .dwindle) throws {
    if monitor == "main" || monitor == "portrait" {
      self.monitor = monitor
    } else if let id = UUID(uuidString: monitor) {
      self.monitor = id.uuidString
    } else {
      throw CommandError("Expected main, portrait or a display UUID")
    }
    self.layout = layout
  }

  func resolve(in screens: [String: CGRect], primary: String) -> (display: String, fallback: Bool) {
    switch monitor {
    case "main": return (primary, false)
    case "portrait":
      let matches = screens.filter { $0.value.height > $0.value.width }
      if matches.count == 1, let display = matches.keys.first { return (display, false) }
    default:
      if let display = screens.keys.first(where: { $0.uppercased() == monitor }) {
        return (display, false)
      }
    }
    return (primary, true)
  }
}
