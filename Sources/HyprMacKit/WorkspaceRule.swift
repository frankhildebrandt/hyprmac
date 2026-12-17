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
}
