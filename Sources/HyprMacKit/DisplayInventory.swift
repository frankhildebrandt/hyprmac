import AppKit

extension Host {
  @objc func displaysChanged() {
    guard enabled else { return }
    displayRevision &+= 1
    updatingDisplays = true
    displayRetries = 3
    events.drag = nil
    events.press(nil)
    displays()
    events.changed()
  }

  @discardableResult
  func displays() -> Bool {
    let previous = desktop
    defer {
      for id in desktop.departingWindows(from: previous) {
        interruptMotion(id)
        targets[id] = nil
      }
    }
    let screens = NSScreen.screens
    let top = screens.first?.frame.maxY ?? 0
    var areas: [String: CGRect] = [:]
    for screen in screens {
      guard
        let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")]
          as? CGDirectDisplayID
      else { continue }
      let uuid = CGDisplayCreateUUIDFromDisplayID(id).takeRetainedValue()
      areas[CFUUIDCreateString(nil, uuid) as String] = screen.visibleFrame.topLeftCoordinates(
        top: top)
    }
    missionControl = SkyLightSpaces.shared?.read(displays: Set(areas.keys))
    guard let map = missionControl, !areas.isEmpty else {
      desktop.connect(areas, native: [:])
      updatingDisplays = true
      if displayRetries > 0 {
        displayRetries -= 1
        events.changed()
      }
      return false
    }
    displayRetries = 3
    desktop.connect(areas, native: map.current)
    desktop.retireMissingDesktops(map.displays.mapValues { Set($0.map(\.uuid)) })
    for display in map.displays.keys.sorted() {
      for space in map.displays[display] ?? [] {
        _ = desktop.workspace(on: NativeDesktop(display: display, uuid: space.uuid))
      }
    }
    return true
  }

  var spaceError: String? {
    guard enabled, missionControl == nil, updatingDisplays else { return nil }
    return "Could not verify macOS desktops. Waiting for a new display scan."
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
