import CoreGraphics

struct TileResize {
  let original: CGRect
  let proposed: CGRect

  /// Translate a dragged shared edge into a fraction of the available space, excluding the gap.
  func ratio(_ a: CGRect, _ b: CGRect, horizontal: Bool) -> CGFloat? {
    guard !a.isEmpty, !b.isEmpty else { return nil }
    let end: KeyPath<CGRect, CGFloat> = horizontal ? \.maxX : \.maxY
    let start: KeyPath<CGRect, CGFloat> = horizontal ? \.minX : \.minY
    let side: KeyPath<CGRect, CGFloat> = horizontal ? \.width : \.height
    let edge: KeyPath<CGRect, CGFloat>
    if a.intersects(original), abs(a[keyPath: end] - original[keyPath: end]) <= 1 {
      edge = end
    } else if b.intersects(original), abs(b[keyPath: start] - original[keyPath: start]) <= 1 {
      edge = start
    } else {
      return nil
    }
    let delta = proposed[keyPath: edge] - original[keyPath: edge]
    guard abs(delta) > 1 else { return nil }
    let total = a[keyPath: side] + b[keyPath: side]
    return min(0.9, max(0.1, (a[keyPath: side] + delta) / total))
  }
}

extension Split {
  /// Visible bounds skip hidden leaves without changing their place in the saved tree.
  func adjusting(_ resize: TileResize, frames: [String: CGRect]) -> (tree: Split, bounds: CGRect) {
    switch self {
    case .leaf(let key): return (self, frames[key] ?? .null)
    case .branch(let horizontal, let old, let a, let b, let share):
      let first = a.adjusting(resize, frames: frames)
      let second = b.adjusting(resize, frames: frames)
      let ratio = resize.ratio(first.bounds, second.bounds, horizontal: horizontal) ?? old
      let tree = Split.branch(
        horizontal: horizontal, ratio: ratio, first.tree, second.tree, share: share)
      return (tree, first.bounds.union(second.bounds))
    }
  }
}
