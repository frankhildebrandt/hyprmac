import Foundation

struct WorkspaceRule: Codable, Equatable {
  let monitor: String
  let layout: Layout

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

  func display(in screens: [String: CGRect], primary: String) -> String {
    switch monitor {
    case "main": return primary
    case "portrait":
      let matches = screens.filter { $0.value.height > $0.value.width }
      return matches.count == 1 ? matches.keys.first! : primary
    default: return screens[monitor] == nil ? primary : monitor
    }
  }
}
