import CoreGraphics

private struct DropEdge {
  let horizontal: Bool
  let before: Bool

  init?(_ point: CGPoint, in frame: CGRect) {
    let x = (point.x - frame.midX) / frame.width
    let y = (point.y - frame.midY) / frame.height
    guard max(abs(x), abs(y)) >= 0.25 else { return nil }
    horizontal = abs(x) > abs(y)
    before = (horizontal ? x : y) < 0
  }
}

extension Desktop {
  func display(containing frame: CGRect) -> String? {
    areas.compactMap { id, area in
      let overlap = area.intersection(frame)
      return overlap.isEmpty ? nil : (id: id, size: overlap.width * overlap.height)
    }.max { $0.size < $1.size }?.id
  }

  mutating func drop(
    _ id: String, at point: CGPoint, frames: [String: CGRect], observedFrame: CGRect? = nil
  ) throws {
    guard let source = owner(of: id), frames[id] != nil else {
      throw CommandError("Expected a visible window")
    }
    let hit = areas.first { $0.value.contains(point) }?.key
    guard let display = hit ?? observedFrame.flatMap(display(containing:)),
      let area = areas[display],
      let destination = visible[display], var space = spaces[destination]
    else {
      throw CommandError("Expected a point on a display")
    }
    let floating = spaces[source]?.floating[id]
    let crossing = source != destination
    if crossing {
      if spaces[source]?.appRule != nil || space.appRule != nil {
        expectRelocation(id, from: spaces[source]?.location?.screen, to: space.location?.screen)
      }
      space.bundles[id] = spaces[source]?.bundles[id]
      spaces[source]?.remove(id)
    }
    if let floating {
      let centered = floating.offsetBy(dx: point.x - floating.midX, dy: point.y - floating.midY)
      space.setFloating(id, frame: (observedFrame ?? centered).fitting(area))
    } else if !space.dropTile(id, at: point, frames: frames, area: area, arriving: crossing) {
      return
    }
    space.maximized = false
    space.focus = id
    active = display
    spaces[destination] = space
  }
}

extension Workspace {
  /// A protected target still accepts arrivals from other workspaces in their normal position.
  fileprivate mutating func dropTile(
    _ id: String, at point: CGPoint, frames: [String: CGRect], area: CGRect, arriving: Bool
  ) -> Bool {
    let target = order.compactMap { key in
      frames[key].map { (id: key, distance: $0.distance(to: point)) }
    }.min { $0.distance < $1.distance }?.id
    if arriving {
      if let target { focus = target }
      insert(id, in: area)
    }
    guard let target, let frame = frames[target] else { return true }
    guard canReorder(id, with: target) else { return arriving }
    guard target != id else { return true }
    if let edge = DropEdge(point, in: frame) {
      insert(id, beside: target, edge: edge)
    } else if !arriving {
      swap(id, with: target)
    }
    return true
  }

  private mutating func insert(_ id: String, beside target: String, edge: DropEdge) {
    if layout == .master {
      order.removeAll { $0 == id }
      if let index = order.firstIndex(of: target) {
        order.insert(id, at: edge.before ? index : index + 1)
      }
      return
    }
    tree = tree?.removing(id)?.mapLeaves { key in
      guard key == target else { return .leaf(key) }
      let first = edge.before ? id : key
      let second = edge.before ? key : id
      return .branch(horizontal: edge.horizontal, ratio: 0.5, .leaf(first), .leaf(second))
    }
  }

  mutating func swap(_ id: String, with target: String) {
    switch layout {
    case .dwindle:
      tree = tree?.mapLeaves { key in
        if key == id { return .leaf(target) }
        if key == target { return .leaf(id) }
        return .leaf(key)
      }
    case .master:
      if let i = order.firstIndex(of: id), let j = order.firstIndex(of: target) {
        order.swapAt(i, j)
      }
    }
  }
}

extension CGRect {
  func distance(to point: CGPoint) -> CGFloat {
    hypot(max(minX - point.x, 0, point.x - maxX), max(minY - point.y, 0, point.y - maxY))
  }
}

extension Split {
  fileprivate func mapLeaves(_ transform: (String) -> Split) -> Split {
    switch self {
    case .leaf(let key): transform(key)
    case .branch(let horizontal, let ratio, let a, let b, let share):
      .branch(
        horizontal: horizontal, ratio: ratio, a.mapLeaves(transform), b.mapLeaves(transform),
        share: share)
    }
  }
}
