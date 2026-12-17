import AppKit

struct DisplaySnapshot: Equatable {
  let primary: String
  let areas: [String: CGRect]
  let spaces: MissionControl

  init?(_ screens: [(String?, CGRect)], read: (Set<String>) -> MissionControl?) {
    var areas: [String: CGRect] = [:]
    for (uuid, frame) in screens {
      guard let uuid, !uuid.isEmpty, areas[uuid] == nil, !frame.isEmpty,
        frame.minX.isFinite, frame.minY.isFinite, frame.maxX.isFinite, frame.maxY.isFinite
      else { return nil }
      areas[uuid] = frame
    }
    guard let primary = screens.first?.0, let spaces = read(Set(areas.keys)) else { return nil }
    self.primary = primary
    self.areas = areas
    self.spaces = spaces
  }

  @MainActor static func capture() -> DisplaySnapshot? {
    let screens = NSScreen.screens
    guard let top = screens.first?.frame.maxY else { return nil }
    let readings = screens.map { (id(of: $0), $0.visibleFrame.topLeftCoordinates(top: top)) }
    return DisplaySnapshot(readings) { SkyLightSpaces.shared?.read(displays: $0) }
  }

  /// WindowServer can withdraw an ID between enumerating the screens and resolving its UUID.
  @MainActor private static func id(of screen: NSScreen) -> String? {
    guard
      let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")]
        as? CGDirectDisplayID,
      let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue(),
      let name = CFUUIDCreateString(nil, uuid)
    else { return nil }
    return name as String
  }
}
