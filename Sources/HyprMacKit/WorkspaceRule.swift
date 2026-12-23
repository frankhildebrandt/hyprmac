import Foundation

struct AppRow: Codable, Equatable {
  let apps: [String]
  let weight: Double

  static func parse(_ value: String, excluding assigned: Set<String> = []) throws -> [AppRow] {
    var seen = assigned
    return try value.components(separatedBy: ",").map { row in
      let parts = row.components(separatedBy: ":")
      guard parts.count <= 2, let weight = parts.count == 1 ? 1 : Double(parts[0]),
        weight.isFinite, weight > 0
      else { throw CommandError("Expected a positive app row weight") }
      let apps = parts[parts.count - 1].components(separatedBy: "+")
      for app in apps {
        try Command.validateBundle(app)
        guard seen.insert(app).inserted else {
          throw CommandError("Duplicate workspace app: " + app)
        }
      }
      return AppRow(apps: apps, weight: weight)
    }
  }
}

struct WorkspaceApps: Codable, Equatable {
  let rows: [AppRow]
  /// Only explicit window rules above the declaration can override a free place.
  let ruleIndex: Int
}

struct WorkspaceRule: Codable, Equatable {
  let monitor: String
  let layout: Layout
  var ruleIndex = 0
  var rows: [AppRow]?
  var apps: WorkspaceApps? { rows.map { WorkspaceApps(rows: $0, ruleIndex: ruleIndex) } }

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
