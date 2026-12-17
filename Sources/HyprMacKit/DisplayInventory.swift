import AppKit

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
    let map = snapshot.spaces
    let previous = desktop
    let available = map.displays.mapValues { Set($0.map(\.uuid)) }
    desktop.followDesktops(available)
    desktop.connect(snapshot.areas, native: map.current)
    for id in desktop.departingWindows(from: previous) { targets[id] = nil }
    desktop.retireMissingDesktops(available)
    for display in map.displays.keys.sorted() {
      for space in map.displays[display] ?? [] {
        _ = desktop.workspace(on: NativeDesktop(display: display, uuid: space.uuid))
      }
    }
    return true
  }

  var missionControl: MissionControl? { recovery.confirmed?.spaces }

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
