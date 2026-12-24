import AppKit
import HyprConfig
import Synchronization

/// What a search for windows needs to know from the host. The search itself waits for every app, so
/// it runs away from the main thread.
struct LauncherQuery: Sendable {
  let running: [pid_t: (bundle: String, launch: Int)]
  let known: [NativeWindow]
  let managed: Set<String>

  func windows() -> [NativeWindow] {
    NativeWindow.scan(running, known: known, managed: managed)
  }
}

extension NativeWindow {
  /// Every window a person can switch to, including full screen and those that cannot be tiled.
  private static func open(pid: pid_t, bundle: String, launch: Int) -> [NativeWindow] {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.2)
    let elements = app.attribute(kAXWindowsAttribute) as? [AXUIElement] ?? []
    return elements.compactMap { element in
      AXUIElementSetMessagingTimeout(element, 0.2)
      guard let role = element.attribute(kAXSubroleAttribute) as? String,
        [kAXStandardWindowSubrole, kAXDialogSubrole].contains(role)
      else { return nil }
      return NativeWindow(reading: element, pid: pid, bundle: bundle, launch: launch)
    }
  }

  /// Ask all apps at the same time and wait for them. AX omits windows on other macOS desktops, so
  /// read the known ones again.
  static func scan(
    _ apps: [pid_t: (bundle: String, launch: Int)], known: [NativeWindow], managed: Set<String>
  ) -> [NativeWindow] {
    let found = Mutex<[String: NativeWindow]>([:])
    let list = Array(apps)
    DispatchQueue.concurrentPerform(iterations: list.count) { index in
      let (pid, app) = list[index]
      var windows = open(pid: pid, bundle: app.bundle, launch: app.launch)
      let ids = Set(windows.map(\.id))
      windows += known.filter { $0.pid == pid && !ids.contains($0.id) }.compactMap { window in
        NativeWindow(
          reading: window.element, pid: pid, bundle: app.bundle, launch: app.launch)
          ?? (managed.contains(window.id) ? window : nil)
      }
      found.withLock { found in for window in windows { found[window.id] = window } }
    }
    return found.withLock { $0.values.sorted { $0.id < $1.id } }
  }
}

extension Host {
  func windowEntries(_ windows: some Sequence<NativeWindow>, text: AppText) -> [LauncherEntry] {
    let screen = CGWindowListCopyWindowInfo(
      [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
    let front = (screen as? [[String: Any]] ?? [])
      .compactMap { $0[kCGWindowNumber as String] as? CGWindowID }
    return windows.sorted { $0.id < $1.id }.byRecency(front: front, number: \.number).map {
      window in
      let app = NSRunningApplication(processIdentifier: window.pid)
      let name = app?.localizedName ?? window.bundle
      return LauncherEntry(
        kind: .window, title: window.title.isEmpty ? name : window.title, subtitle: name,
        detail: place(of: window, hidden: app?.isHidden == true, text: text),
        bundle: window.bundle, steps: [["window.activate", window.id]])
    }
  }

  private func place(of window: NativeWindow, hidden: Bool, text: AppText) -> String {
    if hidden { return text("Hidden") }
    if window.minimized && !owned.contains(window.id) { return text("Minimized") }
    guard enabled, let workspace = desktop.owner(of: window.id) else { return "" }
    return desktop.isAvailable(workspace) && !suspended.contains(window.id)
      ? text("Workspace %@", workspace) : text("Other Desktop")
  }
}
