import AppKit

extension Host {
  func screen(for number: CGWindowID, near display: String) -> NativeDesktop? {
    guard let ids = SkyLightSpaces.shared?.memberships(of: number) else { return nil }
    return missionControl?.screen(for: ids, near: display)
  }

  /// Use the live Space membership before interpreting the observed geometry.
  func accept(_ window: NativeWindow, stable: CGRect?) {
    let id = window.id
    let near = desktop.display(containing: window.frame) ?? desktop.active
    guard let screen = screen(for: window.number, near: near),
      let area = desktop.areas[screen.display]
    else {
      if desktop.owner(of: id) != nil { suspended.insert(id) }
      interruptMotion(id)
      targets[id] = nil
      return
    }
    suspended.remove(id)
    if desktop.relocationSources[id] != nil, let owner = desktop.owner(of: id),
      desktop.spaces[owner]?.location?.screen == screen
    {
      desktop.relocationSources[id] = nil
    }
    let display = screen.display
    if native[id] == nil { history.record("window.added", arguments: [id]) }
    if jobs[id] == nil, stable == targets[id], let owner = desktop.owner(of: id),
      !owned.contains(id) || desktop.spaces[owner]?.location == nil
    {
      let current = missionControl?.current[display] == screen.uuid && desktop.isAvailable(owner)
      let dropped = current && stable.map { observeMovement(window, target: $0) } == true
      if !dropped { desktop.assign(id, to: screen, in: area) }
    }
    native[id] = window
    desktop.discover(
      id, on: display, bundle: window.bundle, title: window.title, frame: window.frame,
      rules: settings.rules, native: screen)
  }
}

extension Desktop {
  /// Application hiding is independent of window minimization.
  mutating func setHiddenApplications(_ pids: Set<pid_t>) {
    hidden.removeAll()
    guard !pids.isEmpty else { return }
    for space in spaces.values {
      for id in space.order + space.floating.keys {
        if let pid = pid_t(id.prefix(while: { $0 != "-" })), pids.contains(pid) {
          hidden.insert(id)
        }
      }
    }
  }

  /// Reassign windows omitted by AX on other desktops and return IDs to remove.
  mutating func resolveMissingWindows(
    seen: Set<String>, running: [pid_t: Int], unreadable: Set<pid_t>,
    locate: (UInt32, String) -> NativeDesktop? = { _, _ in nil }
  ) -> Set<String> {
    var missing = Set<String>()
    for (name, space) in spaces {
      for id in space.order + space.floating.keys where !seen.contains(id) {
        let parts = id.split(separator: "-")
        guard parts.count == 3, let pid = pid_t(parts[0]),
          let launch = Int(parts[1]), running[pid] == launch
        else {
          missing.insert(id)
          continue
        }
        guard isAvailable(name) else { continue }
        if let number = UInt32(parts[2]),
          let screen = locate(number, space.location?.screen.display ?? active),
          let area = areas[screen.display], let front = visible[screen.display],
          spaces[front]?.location?.screen != screen
        {
          assign(id, to: screen, in: area)
        } else if !unreadable.contains(pid) {
          missing.insert(id)
        }
      }
    }
    return missing
  }
}
