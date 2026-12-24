/// Only public commands from these applications may be exported to clients.
package enum ToolApp: String, CaseIterable, Sendable {
  case desktop = "HyprMac"
  case browser = "HyprBrowser"
  case terminal = "HyprTerm"
  case voice = "HyprVoice"
  case avatar = "HyprAvatar"

  package var bundleIdentifier: String {
    "de.frankhildebrandt." + rawValue + (self == .terminal ? ".experiment" : "")
  }

  /// Terminal window requests also travel on the terminal socket, but belong to HyprMac.
  package init?(method: String) {
    guard method != "voice.hold", let separator = method.firstIndex(of: ".") else { return nil }
    self.init(domain: method[..<separator])
  }

  package init?(domain: Substring) {
    switch domain {
    case "action", "animation", "app", "config", "desktop", "events", "launcher", "layout",
      "window", "workspace":
      self = .desktop
    case "browser": self = .browser
    case "terminal": self = .terminal
    case "voice": self = .voice
    case "avatar": self = .avatar
    default: return nil
    }
  }

  package func catalog(_ actions: [Action]) -> Message {
    let commands = actions.filter { Self(method: $0.name) == self }.map { action -> Message in
      [
        "name": action.name, "description": action.description, "fields": action.fields,
        "properties": action.properties,
      ]
    }
    return ["version": 1, "bundleIdentifier": bundleIdentifier, "commands": commands]
  }
}
