import ServiceManagement

enum LoginItem {
  static var status: String {
    guard Paths.test == nil else { return "isolated" }
    switch SMAppService.mainApp.status {
    case .enabled: return "enabled"
    case .requiresApproval: return "requiresApproval"
    case .notRegistered: return "disabled"
    case .notFound: return "unavailable"
    @unknown default: return "unknown"
    }
  }

  static var registered: Bool { status == "enabled" || status == "requiresApproval" }

  static func set(_ enabled: Bool) throws {
    guard Paths.test == nil else { throw CommandError("Login items are disabled in test sessions") }
    guard enabled != registered else { return }
    if enabled {
      try SMAppService.mainApp.register()
    } else {
      try SMAppService.mainApp.unregister()
    }
  }
}
