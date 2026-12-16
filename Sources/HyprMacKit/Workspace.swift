import CoreGraphics
import Foundation

enum Layout: String, Codable { case dwindle, master }

struct Workspace: Codable, Equatable {
  var layout = Layout.dwindle
  var masterRatio = 0.55
  var focus: String?
  var tree: Split?
  var order: [String] = []
  var floating: [String: CGRect] = [:]

  mutating func remove(_ id: String) {
    tree = tree?.removing(id)
    order.removeAll { $0 == id }
    floating[id] = nil
    if focus == id { focus = order.last ?? floating.keys.sorted().first }
  }

  mutating func setFloating(_ id: String, frame: CGRect) {
    remove(id)
    floating[id] = frame
    focus = id
  }

  mutating func insert(_ id: String, in area: CGRect) {
    guard !order.contains(id) else { return }
    floating[id] = nil
    if let target = focus.flatMap({ order.contains($0) ? $0 : nil }) ?? order.last, let tree {
      self.tree = tree.inserting(id, beside: target, in: area)
    } else {
      tree = .leaf(id)
    }
    order.append(id)
    focus = id
  }

  func frames(in area: CGRect, gap: Double, minimums: [String: CGSize] = [:]) -> [String: CGRect] {
    tiles(in: area, gap: gap, minimums: minimums).merging(floating.mapValues { $0.fitting(area) }) {
      _, frame in frame
    }
  }

  private func tiles(in area: CGRect, gap: Double, minimums: [String: CGSize]) -> [String: CGRect] {
    let inset = min(gap, min(area.width, area.height) / 4)
    let inner = area.insetBy(dx: inset, dy: inset)
    if layout == .master, order.count > 1 {
      let widest = order.dropFirst().compactMap { minimums[$0]?.width }.max() ?? 0
      let (master, stack) = inner.split(
        true, masterRatio, gap,
        first: max(1, minimums[order[0]]?.width ?? 0), second: max(1, widest))
      var frames = stackFrames(in: stack, gap: gap, minimums: minimums)
      frames[order[0]] = master
      return frames
    }
    return tree?.frames(in: inner, gap: gap, minimums: minimums) ?? [:]
  }

  /// Reserve tall windows first, then share the remaining points in stack order.
  private func stackFrames(in stack: CGRect, gap: Double, minimums: [String: CGSize]) -> [String:
    CGRect]
  {
    let ids = order.dropFirst()
    var count = Double(ids.count)
    let spacing = min(gap, stack.height / (count * 2))
    var remaining = stack.height - spacing * (count - 1)
    var fixed: [String: Double] = [:]
    let heights = ids.map { (id: $0, height: max(1, minimums[$0]?.height ?? 0)) }
    if heights.reduce(0, { $0 + $1.height }) <= remaining {
      for item in heights.sorted(by: { $0.height > $1.height }) {
        guard item.height > remaining / count else { break }
        fixed[item.id] = item.height
        remaining -= item.height
        count -= 1
      }
    }
    var frames: [String: CGRect] = [:]
    var y = stack.minY
    for id in ids {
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
