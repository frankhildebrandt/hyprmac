import CoreGraphics

extension Desktop {
  mutating func focusWindow(_ targetID: String, frames: [String: CGRect]) throws {
    let available = frames.filter { !hidden.contains($0.key) }
    let all = (current.order + current.floating.keys.sorted()).filter {
      !hidden.contains($0) && (frames.isEmpty || available[$0] != nil)
    }
    var id = targetID
    if let direction = Direction(rawValue: id) {
      guard let focus = current.focus, let frame = available[focus],
        let neighbor = direction.neighbor(of: frame, among: available)
      else { return }
      id = neighbor
    }
    if id == "next", !all.isEmpty {
      let index = current.focus.flatMap { all.firstIndex(of: $0) } ?? -1
      id = all[(index + 1) % all.count]
    }
    guard !hidden.contains(id), let target = owner(of: id) else {
      throw CommandError("Unknown or hidden window")
    }
    try focusWorkspace(target)
    current.focus = id
  }

  mutating func moveToMonitor(
    _ id: String, from source: String, towards direction: Direction, frames: [String: CGRect]
  ) throws {
    guard frames[id] != nil, let display = visible.first(where: { $0.value == source })?.key,
      let screen = areas[display]
    else { throw CommandError("Expected a visible window") }
    guard let next = direction.neighbor(of: screen, among: areas),
      let destination = layoutArea(on: next)
    else { return }
    try drop(id, at: CGPoint(x: destination.midX, y: destination.midY), frames: frames)
  }

  mutating func swapTile(
    _ id: String, in source: String, towards direction: Direction, frames: [String: CGRect]
  ) throws {
    guard var space = spaces[source] else { throw CommandError("Unknown workspace") }
    guard space.order.contains(id), let frame = frames[id] else {
      throw CommandError("Expected a visible tile")
    }
    let tiles = frames.filter { space.order.contains($0.key) }
    guard let neighbor = direction.neighbor(of: frame, among: tiles),
      space.canReorder(id, with: neighbor)
    else { return }
    space.maximized = false
    space.swap(id, with: neighbor)
    space.focus = id
    spaces[source] = space
  }
}
