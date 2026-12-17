import CoreGraphics

struct DragProjection {
  enum Kind: String { case resize }
  let kind: Kind
  let changes: [String: CGRect]
}

extension Desktop {
  /// Compute geometry against a copy so a drag never persists an intermediate layout.
  func projection(
    of drag: WindowDrag, frame: CGRect, targets: [String: CGRect], gap: CGFloat,
    excluding: Set<String> = [], minimums: [String: CGSize] = [:]
  ) -> DragProjection? {
    guard let target = targets[drag.id], drag.isResize(frame, target: target) else { return nil }
    var next = self
    do { try next.resize(drag.id, to: frame, frames: targets) } catch { return nil }
    let frames = next.frames(gap: gap, excluding: excluding, minimums: minimums)
    let changes = frames.filter { targets[$0.key]?.matches($0.value) == false }
    return changes.isEmpty ? nil : DragProjection(kind: .resize, changes: changes)
  }
}
