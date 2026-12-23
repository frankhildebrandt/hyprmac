/// Transfer edits between the visible and complete trees. A hidden row or column keeps
/// its weight, while visible ones scale by the change in their own share.
struct AppRowResize {
  private struct Scale {
    var width = 1.0
    var height = 1.0

    func multiplying(_ factor: Double, horizontal: Bool) -> Scale {
      horizontal
        ? Scale(width: width * factor, height: height)
        : Scale(width: width, height: height * factor)
    }
  }

  private var scales: [String: Scale] = [:]
  private var overflowRatios: [String: Double] = [:]

  init(from before: Split, to after: Split) {
    measure(before, after, scale: Scale())
  }

  /// In a binary tree the first leaf after a divider identifies that divider uniquely.
  private mutating func measure(_ before: Split, _ after: Split, scale: Scale) {
    switch (before, after) {
    case (.leaf(let id), _):
      scales[id] = scale
    case (.branch(let axis, let old, let a, let b, let share), .branch(_, let new, let x, let y, _)):
      if share == nil {
        if old != new, let id = b.ids.first { overflowRatios[id] = new }
        measure(a, x, scale: scale)
        measure(b, y, scale: scale)
      } else {
        measure(a, x, scale: scale.multiplying(new / old, horizontal: axis))
        measure(b, y, scale: scale.multiplying((1 - new) / (1 - old), horizontal: axis))
      }
    default: break
    }
  }

  func applying(to tree: Split) -> Split {
    scaled(tree, horizontal: false).tree
  }

  private func scaled(_ tree: Split, horizontal: Bool) -> (tree: Split, id: String?, factor: Double)
  {
    switch tree {
    case .leaf(let key):
      let scale = scales[key]
      return (tree, scale == nil ? nil : key, (horizontal ? scale?.width : scale?.height) ?? 1)
    case .branch(let axis, let ratio, let a, let b, let share):
      let first = scaled(a, horizontal: axis)
      let second = scaled(b, horizontal: axis)
      let id = first.id ?? second.id
      guard let share else {
        let edit = first.id == nil ? nil : second.id.flatMap { overflowRatios[$0] }
        let next = Split.branch(horizontal: axis, ratio: edit ?? ratio, first.tree, second.tree)
        return (next, id, id.flatMap { scales[$0]?.height } ?? 1)
      }
      let weight = ratio * first.factor
      let total = weight + (1 - ratio) * second.factor
      let next = Split.branch(
        horizontal: axis,
        ratio: min(1.0.nextDown, max(Double.leastNormalMagnitude, weight / total)), first.tree,
        second.tree, share: share)
      return (next, id, horizontal == axis ? total : id.flatMap { scales[$0]?.height } ?? 1)
    }
  }
}
