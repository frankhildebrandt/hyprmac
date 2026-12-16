import AppKit

extension Host {
  /// Use the live Space membership before interpreting the observed geometry.
  func accept(_ window: NativeWindow, stable: CGRect?) {
    let id = window.id
    let near = desktop.display(containing: window.frame) ?? desktop.active
    let ids = SkyLightSpaces.shared?.memberships(of: window.number) ?? []
    guard let screen = missionControl?.screen(for: ids, near: near),
      let area = desktop.areas[screen.display]
    else {
      if desktop.owner(of: id) != nil { suspended.insert(id) }
      interruptMotion(id)
      targets[id] = nil
      return
    }
    suspended.remove(id)
    let display = screen.display
    if native[id] == nil { history.record("window.added", arguments: [id]) }
    if jobs[id] == nil, stable == targets[id], let owner = desktop.owner(of: id) {
      let unbound = desktop.spaces[owner]?.location == nil
      if !owned.contains(id) || unbound {
        let current = missionControl?.current[display] == screen.uuid && desktop.isAvailable(owner)
        let dropped = current && stable.map { observeMovement(window, target: $0) } == true
        if !dropped { desktop.assign(id, to: screen, in: area) }
      }
    }
    native[id] = window
    desktop.discover(
      id, on: display, bundle: window.bundle, title: window.title, frame: window.frame,
      rules: settings.rules, native: screen)
  }
}

extension Desktop {
  /// AX can omit an entire background Space while its apps are still running.
  func missingWindows(seen: Set<String>, running: Set<pid_t>, unreadable: Set<pid_t>) -> Set<String>
  {
    var missing = Set<String>()
    for (name, space) in spaces {
      for id in space.order + space.floating.keys where !seen.contains(id) {
        if let pid = pid_t(id.split(separator: "-").first ?? "") {
          if unreadable.contains(pid) || (!isAvailable(name) && running.contains(pid)) { continue }
        }
        missing.insert(id)
      }
    }
    return missing
  }
}
