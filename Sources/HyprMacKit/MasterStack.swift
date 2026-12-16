import CoreGraphics

struct MasterStack {
  private let rows: [(id: String, height: CGFloat)]
  private let width: CGFloat
  private let height: CGFloat

  init(ids: ArraySlice<String>, minimums: [String: CGSize]) {
    rows = ids.map { (id: $0, height: max(1, minimums[$0]?.height ?? 0)) }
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

  /// Reserve tall windows first, then share the remaining points in stack order.
  func frames(in stack: CGRect, gap: Double) -> [String: CGRect] {
    var count = CGFloat(rows.count)
    let spacing = min(gap, stack.height / (count * 2))
    var remaining = stack.height - spacing * (count - 1)
    var fixed: [String: CGFloat] = [:]
    if height <= remaining {
      for row in rows.sorted(by: { $0.height > $1.height }) {
        guard row.height > remaining / count else { break }
        fixed[row.id] = row.height
        remaining -= row.height
        count -= 1
      }
    }
    var frames: [String: CGRect] = [:]
    var y = stack.minY
    for (id, _) in rows {
      let height = fixed[id] ?? (remaining / count).rounded()
      frames[id] = CGRect(x: stack.minX, y: y, width: stack.width, height: height)
      y += height + spacing
      if fixed[id] == nil {
        remaining -= height
        count -= 1
      }
    }
    return frames
  }
}
