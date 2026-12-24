/// Transfer edits between the visible and complete trees. Columns start at equal widths,
/// but the automatic height of the overflow depends on which rows are visible.
struct AppRowResize {
  private struct Size {
    var height = 1.0
    var widthFactor = 1.0
  }

  private var sizes: [String: Size] = [:]
  private var changesHeight = false
  private var overflowRatios: [String: Double] = [:]

  init(from before: Split, to after: Split) {
    measure(before, after, size: Size())
  }

  /// In a binary tree the first leaf after a divider identifies that divider uniquely.
  private mutating func measure(_ before: Split, _ after: Split, size: Size) {
    switch (before, after) {
    case (.leaf(let id), _):
      sizes[id] = size
    case (
      .branch(let axis, let old, let a, let b, let share),
      .branch(_, let new, let x, let y, let edited)
    ):
      if share == nil {
        if old != new, let id = b.ids.first { overflowRatios[id] = new }
        measure(a, x, size: size)
        measure(b, y, size: size)
      } else if axis {
        measure(a, x, size: Size(height: size.height, widthFactor: size.widthFactor * new / old))
        measure(
          b, y,
          size: Size(height: size.height, widthFactor: size.widthFactor * (1 - new) / (1 - old)))
      } else {
        if old != new || share?.manuallySized != edited?.manuallySized { changesHeight = true }
        measure(a, x, size: Size(height: size.height * new))
        measure(b, y, size: Size(height: size.height * (1 - new)))
      }
    default: break
    }
  }

  /// Reserve the original height of absent rows. Distribute only the remaining height
  /// according to the edited proportions, including the overflow as a single row.
  func applying(to tree: Split) -> Split {
    let available = changesHeight ? visibleHeight(in: tree) : 1
    return scaled(tree, height: 1, available: available).tree
  }

  private func visibleHeight(in tree: Split) -> Double {
    guard case .branch(false, let ratio, let a, let b, .some) = tree else {
      return tree.ids.contains { sizes[$0] != nil } ? 1 : 0
    }
    return ratio * visibleHeight(in: a) + (1 - ratio) * visibleHeight(in: b)
  }

  private func scaled(_ tree: Split, height: Double, available: Double)
    -> (tree: Split, id: String?, size: Size)
  {
    switch tree {
    case .leaf(let key):
      guard var size = sizes[key] else { return (tree, nil, Size(height: height)) }
      size.height = changesHeight ? size.height * available : height
      return (tree, key, size)
    case .branch(let axis, let ratio, let a, let b, var share):
      let row = !axis && share != nil
      let first = scaled(a, height: row ? height * ratio : height, available: available)
      let second = scaled(b, height: row ? height * (1 - ratio) : height, available: available)
      let id = first.id ?? second.id
      var size = first.id == nil ? second.size : first.size
      let next: Double
      if share == nil {
        let edit = first.id == nil ? nil : second.id.flatMap { overflowRatios[$0] }
        next = edit ?? ratio
      } else if axis {
        let width = ratio * first.size.widthFactor
        size.widthFactor = width + (1 - ratio) * second.size.widthFactor
        next = width / size.widthFactor
      } else {
        if changesHeight { share?.manuallySized = true }
        size.height = first.size.height + second.size.height
        next = changesHeight ? first.size.height / size.height : ratio
      }
      let branch = Split.branch(
        horizontal: axis, ratio: min(1.0.nextDown, max(Double.leastNormalMagnitude, next)),
        first.tree, second.tree, share: share)
      return (branch, id, size)
    }
  }
}
