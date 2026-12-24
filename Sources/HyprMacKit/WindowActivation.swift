import AppKit

extension Desktop {
  /// Select a managed window together with its workspace. macOS itself switches to a window on
  /// another macOS desktop as soon as it is raised.
  mutating func reveal(_ id: String) throws -> Bool {
    guard let workspace = owner(of: id), isAvailable(workspace) else { return false }
    try focusWorkspace(workspace)
    current.focus = id
    return true
  }
}

extension Host {
  /// Bring a window forward, no matter whether tiling manages, hides or ignores it.
  func activate(_ id: String) throws {
    guard let window = native[id] ?? launcher.windows[id] else {
      throw CommandError("Unknown window")
    }
    let app = NSRunningApplication(processIdentifier: window.pid)
    if app?.isHidden == true {
      app?.unhide()
      desktop.hidden = desktop.hidden.filter { native[$0]?.pid != window.pid }
    }
    if enabled, !updatingDisplays, try desktop.reveal(id) { apply() }
    guard !pending.contains(id) else { return }
    owned.remove(id)
    _ = window.setMinimized(false)
    window.raise()
  }

  func openApp(_ bundle: String) throws {
    guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) else {
      throw CommandError("App is not installed: " + bundle)
    }
    Task {
      do {
        _ = try await NSWorkspace.shared.openApplication(at: url, configuration: .init())
      } catch { diagnostics.failure = error.localizedDescription }
    }
  }
}
