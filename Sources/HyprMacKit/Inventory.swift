import AppKit

extension Host {
  func refresh() {
    guard enabled, AXIsProcessTrusted() else { return streams.stop() }
    if mouseDown { return events.changed() }
    if scanning {
      rescan = true
      return
    }
    guard displays() else { return streams.stop() }
    scanning = true
    var apps: [pid_t: (String, Int)] = [:]
    for app in NSWorkspace.shared.runningApplications {
      let pid = app.processIdentifier
      guard pid != getpid(), testPID.map({ $0 == pid }) ?? (app.activationPolicy == .regular) else {
        continue
      }
      apps[pid] = (app.bundleIdentifier ?? "", Int(app.launchDate?.timeIntervalSince1970 ?? 0))
    }
    events.watch(Set(apps.keys))
    let version = displayRevision
    let drag = events.drag
    let stable = targets.filter { jobs[$0.key] == nil }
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
      if version != displayRevision || mouseDown || drag != events.drag { return events.changed() }
      if startupAttempts > 0 {
        let activeSpaces = desktop.spaces.filter { desktop.isAvailable($0.key) }
        let expected = Set(activeSpaces.values.flatMap { $0.order + $0.floating.keys })
        if !expected.isSubset(of: windows.map(\.id)) || !unknown.isEmpty && windows.isEmpty {
          startupAttempts -= 1
          try? await Task.sleep(for: .milliseconds(300))
          refresh()
          return
        }
        startupAttempts = 0
      }
      if transitioning.isEmpty && pending.isEmpty {
        accept(windows, running: apps.mapValues(\.1), unknown: unknown, stable: stable)
      } else {
        events.changed()
      }
      if rescan {
        rescan = false
        refresh()
      }
    }
  }

  func accept(
    _ windows: [NativeWindow], running: [pid_t: Int], unknown: Set<pid_t>, stable: [String: CGRect]
  ) {
    let ids = Set(windows.map(\.id))
    let missing = desktop.resolveMissingWindows(
      seen: ids, running: running, unreadable: unknown, locate: screen(for:near:))
    for id in missing {
      guard let name = desktop.owner(of: id) else { continue }
      desktop.spaces[name]?.remove(id)
      history.record("window.removed", arguments: [id])
      native[id] = nil
      owned.remove(id)
      jobs[id]?.cancel()
      jobs[id] = nil
      targets[id] = nil
      minimums[id] = nil
      suspended.remove(id)
    }
    for window in windows.sorted(by: { $0.id < $1.id }) {
      accept(window, stable: stable[window.id])
    }
    rememberFocus()
    events.drag = nil
    updatingDisplays = false
    apply()
  }
}
