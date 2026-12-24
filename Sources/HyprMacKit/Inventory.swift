import AppKit

extension Host {
  /// Bundle ID and launch time of every app that may own managed windows.
  func runningApps() -> [pid_t: (bundle: String, launch: Int)] {
    var apps: [pid_t: (bundle: String, launch: Int)] = [:]
    for app in NSWorkspace.shared.runningApplications {
      let pid = app.processIdentifier
      guard pid != getpid(), testPID.map({ $0 == pid }) ?? (app.activationPolicy == .regular) else {
        continue
      }
      apps[pid] = (app.bundleIdentifier ?? "", Int(app.launchDate?.timeIntervalSince1970 ?? 0))
    }
    return apps
  }

  func refresh() {
    guard enabled, AXIsProcessTrusted() else {
      activeTiles.removeAll()
      return streams.stop()
    }
    if mouseDown || feedback.busy { return events.changed() }
    if scanning {
      rescan = true
      return
    }
    guard displays() else { return streams.stop() }
    scanning = true
    let apps = runningApps()
    events.watch(Set(apps.keys))
    let version = displayRevision
    let drag = events.drag
    let stable = targets.filter { jobs[$0.key] == nil }
    let transitioning = pending
    let existing = native
    Task {
      var windows: [NativeWindow] = []
      var unknown = Set<pid_t>()
      var hidden = Set<pid_t>()
      await withTaskGroup(of: (pid_t, Bool, [NativeWindow]?).self) { group in
        for (pid, (bundle, launch)) in apps {
          group.addTask {
            let app = AXUIElementCreateApplication(pid)
            AXUIElementSetMessagingTimeout(app, 0.2)
            let isHidden = app.attribute(kAXHiddenAttribute) as? Bool ?? false
            guard var list = NativeWindow.list(app, pid: pid, bundle: bundle, launch: launch) else {
              return (pid, isHidden, nil)
            }
            for window in existing.values
            where window.pid == pid && !list.contains(where: { $0.id == window.id }) {
              if let current = window.stillPresent() { list.append(current) }
            }
            return (pid, isHidden, list)
          }
        }
        for await (pid, isHidden, list) in group {
          if isHidden || NSRunningApplication(processIdentifier: pid)?.isHidden == true {
            hidden.insert(pid)
          }
          if let list { windows += list } else { unknown.insert(pid) }
        }
      }
      scanning = false
      guard enabled else { return }
      if version != displayRevision || mouseDown || drag != events.drag { return events.changed() }
      if updatingDisplays || startupAttempts > 0 {
        guard DisplaySnapshot.capture() == recovery.confirmed else { return displaysChanged() }
      }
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
        accept(
          windows, running: apps.mapValues(\.1), unknown: unknown, hidden: hidden, stable: stable)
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
    _ windows: [NativeWindow], running: [pid_t: Int], unknown: Set<pid_t>, hidden: Set<pid_t>,
    stable: [String: CGRect]
  ) {
    let ids = Set(windows.map(\.id))
    let missing = desktop.resolveMissingWindows(
      seen: ids, running: running, unreadable: unknown.union(hidden), locate: screen(for:near:))
    for id in missing {
      guard let name = desktop.owner(of: id) else { continue }
      desktop.spaces[name]?.remove(id)
      desktop.relocationSources[id] = nil
      history.record("window.removed", arguments: [id])
      native[id] = nil
      owned.remove(id)
      jobs[id]?.cancel()
      jobs[id] = nil
      targets[id] = nil
      minimums[id] = nil
      suspended.remove(id)
    }
    for window in desktop.orderedForDiscovery(windows, by: \.id) {
      accept(window, stable: hidden.contains(window.pid) ? nil : stable[window.id])
    }
    if let missionControl {
      suspended.formUnion(missionControl.inactiveRelocations(desktop.relocationSources))
    }
    desktop.setHiddenApplications(hidden)
    feedback.finish(in: self)
    rememberFocus()
    events.drag = nil
    updatingDisplays = false
    apply()
  }
}
