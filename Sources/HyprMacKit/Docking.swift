import CoreGraphics

extension Desktop {
  /// A native Space can move between displays when docking. Shared UUIDs stay display-local.
  mutating func followDesktops(_ available: [String: Set<String>]) {
    let previous = Set(spaces.values.compactMap { $0.location?.screen })
    for screen in previous where available[screen.display]?.contains(screen.uuid) != true {
      let destinations = available.keys.filter { available[$0]?.contains(screen.uuid) == true }
      guard destinations.count == 1, let display = destinations.first,
        !previous.contains(where: { $0.uuid == screen.uuid && $0 != screen })
      else { continue }
      let destination = NativeDesktop(display: display, uuid: screen.uuid)
      for (name, space) in spaces where space.location?.screen == screen {
        spaces[name]?.location?.screen = destination
        if visible[screen.display] == name { visible[screen.display] = nil }
      }
    }
  }
}
