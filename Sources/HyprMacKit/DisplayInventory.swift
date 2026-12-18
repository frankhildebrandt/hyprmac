import AppKit

extension Desktop {
  /// Apply a confirmed display reading and return obsolete window targets.
  mutating func updateDisplays(_ snapshot: DisplaySnapshot, rules: [String: WorkspaceRule])
    -> Set<String>
  {
    let map = snapshot.spaces
    let previous = self
    let available = map.displays.mapValues { Set($0.map(\.uuid)) }
    followDesktops(available)
    connect(snapshot.areas, primary: snapshot.primary, native: map.current, rules: rules)
    retireMissingDesktops(available)
    for display in map.displays.keys.sorted() {
      for space in map.displays[display] ?? [] {
        _ = workspace(on: NativeDesktop(display: display, uuid: space.uuid))
      }
    }
    return departingWindows(from: previous)
  }
}

extension Host {
  @objc func displaysChanged() {
    recovery.invalidate()
    pauseDisplayWork()
    if enabled { events.changed() }
  }

  @objc func spacesChanged() {
    recovery.invalidate()
    pauseDisplayWork(keepStableTargets: true)
    if enabled { events.changed() }
  }

  @objc func willSleep() {
    recovery.sleep()
    pauseDisplayWork()
  }

  @objc func didWake() {
    recovery.wake()
    displaysChanged()
  }

  func pauseDisplayWork(keepStableTargets: Bool = false) {
    activeTiles.removeAll()
    clearDesktopEdge()
    feedback.finish(in: self)
    displayRevision &+= 1
    displayRetry?.cancel()
    displayRetry = nil
    updatingDisplays = enabled
    events.drag = nil
    events.press(nil)
    streams.stop()
    for task in jobs.values { task.cancel() }
    if keepStableTargets {
      for id in jobs.keys { targets[id] = nil }
    } else {
      targets.removeAll()
    }
    jobs.removeAll()
  }

  /// Keep the last confirmed layout while AppKit and SkyLight converge.
  func displays() -> Bool {
    guard !recovery.sleeping else { return false }
    let snapshot = DisplaySnapshot.capture()
    guard recovery.accept(snapshot), let snapshot else {
      if !updatingDisplays { pauseDisplayWork() }
      if displayRetry == nil {
        displayRetry = Task {
          do { try await Task.sleep(for: snapshot == nil ? .seconds(1) : .milliseconds(300)) } catch
          { return }
          displayRetry = nil
          refresh()
        }
      }
      return false
    }
    displayRetry?.cancel()
    displayRetry = nil
    for id in desktop.updateDisplays(snapshot, rules: settings.workspaceRules) {
      targets[id] = nil
    }
    return true
  }

  var missionControl: MissionControl? { recovery.confirmed?.spaces }

  /// Apply a rule change immediately unless a gesture or display transition needs to finish.
  func applyWorkspaceRules() {
    guard enabled else { return }
    guard !updatingDisplays, !mouseDown, !feedback.busy else { return events.changed() }
    guard displays() else { return }
    apply()
  }

  var spaceError: String? {
    enabled && updatingDisplays ? "Waiting for a stable display configuration" : nil
  }

  func spaceStatus() -> [String: [Object]] {
    var result: [String: [Object]] = [:]
    for (display, spaces) in missionControl?.displays ?? [:] {
      result[display] = spaces.map { space in
        let screen = NativeDesktop(display: display, uuid: space.uuid)
        let workspace = desktop.selectedWorkspace(on: screen)
        var row: Object = ["id": space.id, "uuid": space.uuid, "active": space.current]
        row["workspace"] = workspace
        row["layout"] = workspace.flatMap { desktop.spaces[$0]?.layout.rawValue }
        return row
      }
    }
    return result
  }
}
