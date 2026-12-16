import AppKit

extension Host {
  func displays() {
    guard let primary = NSScreen.screens.first else { return }
    var areas: [String: CGRect] = [:]
    for screen in NSScreen.screens {
      guard
        let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")]
          as? CGDirectDisplayID
      else { continue }
      let uuid = CGDisplayCreateUUIDFromDisplayID(id).takeRetainedValue()
      areas[CFUUIDCreateString(nil, uuid) as String] = screen.visibleFrame.topLeftCoordinates(
        top: primary.frame.maxY)
    }
    desktop.connect(areas)
  }

  func refresh() {
    guard enabled, AXIsProcessTrusted() else { return streams.stop() }
    if scanning {
      rescan = true
      return
    }
    scanning = true
    displays()
    var apps: [pid_t: (String, Int)] = [:]
    for app in NSWorkspace.shared.runningApplications {
      let pid = app.processIdentifier
      guard pid != getpid(), testPID.map({ $0 == pid }) ?? (app.activationPolicy == .regular) else {
        continue
      }
      apps[pid] = (app.bundleIdentifier ?? "", Int(app.launchDate?.timeIntervalSince1970 ?? 0))
    }
    events.watch(Set(apps.keys))
    let transitioning = pending
    let existing = native
    Task {
      var windows: [NativeWindow] = []
      var unknown = Set<pid_t>()
      await withTaskGroup(of: (pid_t, [NativeWindow]?).self) { group in
        for (pid, (bundle, launch)) in apps {
          group.addTask {
            guard var list = NativeWindow.list(pid, bundle: bundle, launch: launch) else {
              return (pid, nil)
            }
            for window in existing.values
            where window.pid == pid && !list.contains(where: { $0.id == window.id }) {
              if let current = window.stillPresent() { list.append(current) }
            }
            return (pid, list)
          }
        }
        for await (pid, list) in group {
          if let list { windows += list } else { unknown.insert(pid) }
        }
      }
      scanning = false
      guard enabled else { return }
      if startupAttempts > 0 {
        let expected = Set(desktop.spaces.values.flatMap { $0.order + $0.floating.keys })
        if !expected.isSubset(of: windows.map(\.id)) || !unknown.isEmpty && windows.isEmpty {
          startupAttempts -= 1
          try? await Task.sleep(for: .milliseconds(300))
          refresh()
          return
        }
        startupAttempts = 0
      }
      if transitioning.isEmpty && pending.isEmpty {
        accept(windows, unknown: unknown)
      } else {
        events.changed()
      }
      if rescan {
        rescan = false
        refresh()
      }
    }
  }

  func accept(_ windows: [NativeWindow], unknown: Set<pid_t>) {
    let ids = Set(windows.map(\.id))
    for (name, space) in desktop.spaces {
      for id in space.order + space.floating.keys where !ids.contains(id) {
        if let pid = pid_t(id.split(separator: "-").first ?? ""), unknown.contains(pid) { continue }
        desktop.spaces[name]?.remove(id)
        history.record("window.removed", arguments: [id])
        native[id] = nil
        owned.remove(id)
        jobs[id]?.cancel()
        jobs[id] = nil
        targets[id] = nil
        minimums[id] = nil
      }
    }
    for window in windows.sorted(by: { $0.id < $1.id }) {
      let display =
        desktop.areas.max { a, b in
          let first = a.value.intersection(window.frame)
          let second = b.value.intersection(window.frame)
          return first.width * first.height < second.width * second.height
        }?.key ?? desktop.active
      if pending.contains(window.id) { continue }
      if jobs[window.id] == nil, !window.minimized, !owned.contains(window.id),
        let name = desktop.owner(of: window.id), desktop.spaces[name]?.floating[window.id] != nil,
        let previous = native[window.id], !previous.frame.matches(window.frame)
      {
        desktop.spaces[name]?.floating[window.id] = window.frame
      }
      if native[window.id] == nil { history.record("window.added", arguments: [window.id]) }
      native[window.id] = window
      desktop.discover(
        window.id, on: display, bundle: window.bundle, title: window.title, frame: window.frame,
        rules: settings.rules)
    }
    rememberFocus()
    if NSEvent.pressedMouseButtons & 1 == 0 { apply() }
  }
}
