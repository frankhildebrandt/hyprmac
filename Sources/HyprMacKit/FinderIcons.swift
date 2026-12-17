import AppKit

enum FinderIcons {
  /// Only read geometry from the desktop group. Finder windows, names and contents are not queried.
  @concurrent static func frames(pid: pid_t) async -> [CGRect] {
    let finder = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(finder, 0.12)
    let roots = finder.attribute(kAXChildrenAttribute) as? [AXUIElement] ?? []
    guard
      let desktop = roots.first(where: {
        $0.attribute(kAXRoleAttribute) as? String == kAXScrollAreaRole
      }),
      let groups = desktop.attribute(kAXChildrenAttribute) as? [AXUIElement],
      let group = groups.first(where: { $0.attribute(kAXRoleAttribute) as? String == kAXGroupRole }
      ),
      let icons = group.attribute(kAXChildrenAttribute) as? [AXUIElement]
    else { return [] }
    var result: [CGRect] = []
    for icon in icons {
      guard !Task.isCancelled else { break }
      if let frame = icon.axFrame, !frame.isEmpty { result.append(frame) }
    }
    return result
  }
}

extension Host {
  /// Cancel an outstanding Finder read on a second toggle or a desktop change.
  func clearDesktopEdge() {
    edgeScan?.cancel()
    edgeScan = nil
    desktop.revealDesktop(on: nil, icons: [])
  }

  func revealDesktop(_ mode: String) throws {
    let showing = edgeScan != nil || desktop.desktopEdge != nil
    let show = mode == "on" || (mode == "toggle" && !showing)
    if !show {
      clearDesktopEdge()
      apply()
      return
    }
    guard let primary = recovery.confirmed?.primary, desktop.areas[primary] != nil else {
      throw CommandError("No active desktop on the primary display")
    }
    edgeScan?.cancel()
    let finder =
      testPID == nil
      ? NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first
      : nil
    edgeScan = Task {
      var icons: [CGRect] = []
      if let finder { icons = await FinderIcons.frames(pid: finder.processIdentifier) }
      guard !Task.isCancelled, enabled else { return }
      edgeScan = nil
      desktop.revealDesktop(on: primary, icons: icons)
      apply()
    }
  }
}
