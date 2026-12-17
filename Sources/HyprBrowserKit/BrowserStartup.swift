import Foundation

extension BrowserController {
  package func reload(
    from url: URL, register: ([String: [String]]) throws -> Void = { _ in }
  ) throws {
    let candidate = try BrowserSettings.read(url)
    try register(candidate.globalBindings)
    do {
      try store.update { try $0.addProfiles(candidate) }
      settings = candidate
    } catch {
      try register(settings.globalBindings)
      throw error
    }
  }

  package func start(settings: BrowserSettings, waitingForActivation: Bool = false) throws {
    try store.update { session in
      try session.addProfiles(settings)
      for window in settings.windows {
        if let index = session.matchingWindow(window.name) { session.windows[index].isOpen = false }
        if !waitingForActivation && window.autostart {
          _ = try session.activate(window.name, settings: settings)
        }
      }
      if !waitingForActivation && !session.windows.contains(where: \.isOpen) { session.newWindow() }
    }
    self.settings = settings
  }
}

extension BrowserSession {
  mutating func addProfiles(_ settings: BrowserSettings) throws {
    for name in settings.workspaces where !workspaces.contains(where: { $0.name == name }) {
      try createWorkspace(name)
    }
  }

  mutating func activate(_ target: String, settings: BrowserSettings) throws -> UUID {
    let existing = matchingWindow(target).map { windows[$0] }
    let id = try activate(target)
    let index = try index(of: id)
    if existing?.isOpen != true,
      let options = settings.windows.first(where: { $0.name == windows[index].name }),
      existing == nil || !options.restore
    {
      windows[index].groups = [:]
      try switchWorkspace(options.workspace, in: id)
    }
    return id
  }
}
