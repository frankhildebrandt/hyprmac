import CoreGraphics

struct DragProjection: Equatable {
  enum Kind: String { case resize, drop }
  let kind: Kind
  let changes: [String: CGRect]
}

extension Desktop {
  /// Compute geometry against a copy so a drag never persists an intermediate layout.
  func projection(
    of drag: WindowDrag, frame: CGRect, at point: CGPoint? = nil, targets: [String: CGRect],
    gap: CGFloat,
    excluding: Set<String> = [], minimums: [String: CGSize] = [:]
  ) -> DragProjection? {
    var next = self
    var intent = drag
    intent.release = point
    guard let kind = try? next.interact(intent, frame: frame, targets: targets) else { return nil }
    let frames = next.frames(gap: gap, excluding: excluding, minimums: minimums)
    var changes = frames.filter { targets[$0.key]?.matches($0.value) == false }
    if kind == .drop { changes[drag.id] = frames[drag.id] }
    return changes.isEmpty ? nil : DragProjection(kind: kind, changes: changes)
  }

  mutating func interact(_ drag: WindowDrag, frame: CGRect, targets: [String: CGRect]) throws
    -> DragProjection.Kind?
  {
    guard let target = targets[drag.id] else { return nil }
    if drag.isResize(frame, target: target) {
      try resize(drag.id, to: frame, frames: targets)
      return .resize
    }
    guard let point = drag.dropPoint(after: frame, target: target) else { return nil }
    try drop(drag.id, at: point, frames: targets, observedFrame: frame)
    return .drop
  }
}
