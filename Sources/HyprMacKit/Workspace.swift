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

  func frames(in area: CGRect, gap: Double) -> [String: CGRect] {
    tiles(in: area, gap: gap).merging(floating.mapValues { $0.fitting(area) }) { _, frame in frame }
  }

  private func tiles(in area: CGRect, gap: Double) -> [String: CGRect] {
    let inset = min(gap, min(area.width, area.height) / 4)
    let inner = area.insetBy(dx: inset, dy: inset)
    if layout == .master, order.count > 1 {
      let (master, stack) = inner.split(true, masterRatio, gap)
      var frames = [order[0]: master]
      var remaining = stack
      for (index, id) in order.dropFirst().enumerated() {
        let count = order.count - index - 1
        if count == 1 {
          frames[id] = remaining
        } else {
          let spacing = min(gap, remaining.height / Double(count * 2))
          let height = ((remaining.height - spacing * Double(count - 1)) / Double(count)).rounded()
          let (tile, rest) = remaining.divided(atDistance: height, from: .minYEdge)
          frames[id] = tile
          remaining = rest.divided(atDistance: spacing, from: .minYEdge).remainder
        }
      }
      return frames
    }
    return tree?.frames(in: inner, gap: gap) ?? [:]
  }
}
