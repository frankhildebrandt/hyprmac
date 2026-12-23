import CoreGraphics

struct TileResize {
  let original: CGRect
  let proposed: CGRect

  /// Measure movement against the same usable extent as the split, excluding all row gaps.
  func ratio(
    _ a: CGRect, _ b: CGRect, horizontal: Bool, trailingGaps: Int = 0, fixedRatio: Double? = nil
  ) -> CGFloat? {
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
    let gap = max(0, b[keyPath: start] - a[keyPath: end])
    let available = a[keyPath: side] + b[keyPath: side]
    let remaining = available - CGFloat(trailingGaps) * gap
    let total = remaining > 0 ? remaining : available
    let lower = (fixedRatio ?? 0.5) < 0.1 ? min(0.1, 1 / total) : 0.1
    let upper = (fixedRatio ?? 0.5) > 0.9 ? max(0.9, 1 - 1 / total) : 0.9
    return min(upper, max(lower, (a[keyPath: side] + delta) / total))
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
      let ratio =
        resize.ratio(
          first.bounds, second.bounds, horizontal: horizontal,
          trailingGaps: share?.trailingGaps ?? 0, fixedRatio: share == nil ? nil : old)
        ?? old
      let tree = Split.branch(
        horizontal: horizontal, ratio: ratio, first.tree, second.tree, share: share)
      return (tree, first.bounds.union(second.bounds))
    }
  }
}
