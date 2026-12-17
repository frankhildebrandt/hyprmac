import CoreGraphics

extension Desktop {
  mutating func maximize(_ id: String, in name: String, mode: String, frames: [String: CGRect])
    throws
  {
    guard frames[id] != nil, !hidden.contains(id),
      let display = visible.first(where: { $0.value == name })?.key, areas[display] != nil
    else { throw CommandError("Expected a visible window") }
    let enlarged = spaces[name]?.maximizedWindow == id
    if mode == "off" || (mode == "toggle" && enlarged) {
      if enlarged { spaces[name]?.maximized = false }
      return
    }
    guard mode == "on" || mode == "toggle" else { throw CommandError("Expected on, off or toggle") }
    active = display
    current.focus = id
    current.maximized = true
  }

  mutating func dismissMaximizedWindows(excluding: Set<String> = [], paused: Bool = false) {
    for (name, space) in spaces where space.maximized {
      let visibleHere = visible.contains { areas[$0.key] != nil && $0.value == name }
      if !paused, visibleHere, let id = space.focus, !hidden.contains(id), !excluding.contains(id) {
        continue
      }
      spaces[name]?.maximized = false
    }
  }

  /// Use the tile behind the enlarged window when looking for its neighbors.
  func layoutFrames(under targets: [String: CGRect], gap: Double, minimums: [String: CGSize])
    -> [String: CGRect]
  {
    var frames = targets
    for (display, name) in visible {
      guard var space = spaces[name], space.maximized, let focus = space.focus,
        targets[focus] != nil,
        let area = layoutArea(on: display)
      else { continue }
      space.maximized = false
      for id in space.order where targets[id] == nil { space.remove(id) }
      frames[focus] = space.frames(in: area, gap: gap, minimums: minimums)[focus]
    }
    return frames
  }
}
