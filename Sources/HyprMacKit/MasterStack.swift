import CoreGraphics

struct MasterStack {
  private let rows: [(id: String, height: CGFloat, weight: CGFloat)]
  private let width: CGFloat
  private let height: CGFloat

  init(ids: ArraySlice<String>, minimums: [String: CGSize], weights: [String: CGFloat] = [:]) {
    let stored = ids.compactMap { weights[$0] }
    let base = stored.isEmpty ? 1 : stored.reduce(0, +) / CGFloat(stored.count)
    rows = ids.map {
      (id: $0, height: max(1, minimums[$0]?.height ?? 0), weight: weights[$0] ?? base)
    }
    width = max(1, ids.compactMap { minimums[$0]?.width }.max() ?? 0)
    height = rows.reduce(0) { $0 + $1.height }
  }

  /// Keep the preferred ratio on whichever axis can fit both columns.
  func split(_ area: CGRect, gap: Double, ratio: Double, master: CGSize) -> (CGRect, CGRect) {
    let primary = max(1, master.width)
    if primary + gap + width <= area.width {
      return area.split(true, ratio, gap, first: primary, second: width)
    }
    let stackHeight = height + gap * Double(rows.count - 1)
    return area.split(false, ratio, gap, first: max(1, master.height), second: stackHeight)
  }

  /// Reserve constrained rows first, then distribute the remaining points by weight.
  func frames(in stack: CGRect, gap: Double) -> [String: CGRect] {
    let count = CGFloat(rows.count)
    var weight = rows.reduce(CGFloat.zero) { $0 + $1.weight }
    let spacing = min(gap, stack.height / (count * 2))
    var remaining = stack.height - spacing * (count - 1)
    var fixed: [String: CGFloat] = [:]
    if height <= remaining {
      for row in rows.sorted(by: { $0.height / $0.weight > $1.height / $1.weight }) {
        guard row.height > remaining * row.weight / weight else { break }
        fixed[row.id] = row.height
        remaining -= row.height
        weight -= row.weight
      }
    }
    var frames: [String: CGRect] = [:]
    var y = stack.minY
    for (id, _, share) in rows {
      let height = fixed[id] ?? (remaining * share / weight).rounded()
      frames[id] = CGRect(x: stack.minX, y: y, width: stack.width, height: height)
      y += height + spacing
      if fixed[id] == nil {
        remaining -= height
        weight -= share
      }
    }
    return frames
  }
}
