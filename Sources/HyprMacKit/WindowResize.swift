import CoreGraphics

extension Desktop {
  mutating func resize(_ id: String, to frame: CGRect, frames: [String: CGRect]) throws {
    guard let name = owner(of: id), var space = spaces[name], let original = frames[id],
      let display = visible.first(where: { $0.value == name })?.key,
      let area = layoutArea(on: display),
      !hidden.contains(id), !frame.isEmpty, frame.maxX.isFinite, frame.maxY.isFinite
    else { throw CommandError("Expected a visible window and a valid frame") }
    let change = TileResize(original: original, proposed: frame)
    if space.floating[id] != nil {
      space.floating[id] = frame.fitting(area)
    } else if space.layout == .master {
      space.resizeMaster(change, frames: frames)
    } else {
      try space.resizeDwindle(excluding: Set(space.order).subtracting(frames.keys)) {
        $0.adjusting(change, frames: frames).tree
      }
    }
    space.maximized = false
    spaces[name] = space
  }
}

extension Workspace {
  mutating func resizeDwindle(excluding missing: Set<String>, edit: (Split) throws -> Split) throws
  {
    guard let full = tree else { throw CommandError("No split") }
    guard appRule != nil, !missing.isDisjoint(with: order) else {
      tree = try edit(full)
      return
    }
    guard let visible = excluding(missing).tree else { throw CommandError("No split") }
    tree = try AppRowResize(from: visible, to: edit(visible)).applying(to: full)
  }

  mutating func resizeMaster(_ change: TileResize, frames: [String: CGRect]) {
    let visible = order.compactMap { frames[$0] }
    guard let first = visible.first, visible.count > 1 else { return }
    let rest = visible.dropFirst().reduce(CGRect.null) { $0.union($1) }
    if let ratio = change.ratio(first, rest, horizontal: first.maxX <= rest.minX) {
      masterRatio = ratio
    }
    let rows = order.filter { frames[$0] != nil }.dropFirst()
    guard rows.count > 1 else { return }
    for (a, b) in zip(rows, rows.dropFirst()) {
      guard let first = frames[a], let second = frames[b],
        let ratio = change.ratio(first, second, horizontal: false)
      else { continue }
      let total = first.height + second.height
      let stackHeight = rows.reduce(CGFloat.zero) { $0 + (frames[$1]?.height ?? 0) }
      guard stackHeight > 0 else { return }
      var weights = stackWeights ?? [:]
      for key in rows { weights[key] = (max(1, frames[key]?.height ?? 1)) / stackHeight }
      weights[a] = total * ratio / stackHeight
      weights[b] = total * (1 - ratio) / stackHeight
      stackWeights = weights
      return
    }
  }
}

extension Desktop {
  /// Grow right/down and shrink left/up. Move the opposite edge at a screen boundary.
  mutating func resizeStep(
    _ id: String, _ direction: Direction, by step: Int, frames: [String: CGRect]
  ) throws {
    guard let name = owner(of: id), let space = spaces[name], let original = frames[id] else {
      throw CommandError("Expected a visible window")
    }
    let tiles = frames.filter { space.order.contains($0.key) }
    let amount = CGFloat(step) * (direction == .right || direction == .down ? 1 : -1)
    var proposed = original
    switch direction {
    case .left, .right:
      proposed.size.width = max(1, original.width + amount)
      if space.floating[id] == nil, Direction.right.neighbor(of: original, among: tiles) == nil {
        proposed.origin.x = original.maxX - proposed.width
      }
    case .up, .down:
      proposed.size.height = max(1, original.height + amount)
      if space.floating[id] == nil, Direction.down.neighbor(of: original, among: tiles) == nil {
        proposed.origin.y = original.maxY - proposed.height
      }
    }
    try resize(id, to: proposed, frames: frames)
  }
}
