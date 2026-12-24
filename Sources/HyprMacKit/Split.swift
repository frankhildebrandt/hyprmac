import CoreGraphics
import Foundation

indirect enum Split: Codable, Equatable {
  /// Keep the automatic share alongside a manual resize so a reload can recognize the same rows.
  struct Share: Codable, Equatable {
    let ratio: Double
    let trailingGaps: Int
    /// An edit with hidden rows can equal the full tree's automatic ratio.
    var manuallySized: Bool?
  }

  case leaf(String)
  case branch(horizontal: Bool, ratio: Double, Split, Split, share: Share? = nil)

  var ids: [String] {
    switch self {
    case .leaf(let id): [id]
    case .branch(_, _, let a, let b, _): a.ids + b.ids
    }
  }

  var valid: Bool {
    switch self {
    case .leaf: return true
    case .branch(_, let ratio, let a, let b, let share):
      if let share {
        guard share.ratio > 0, share.ratio < 1, (0..<b.ids.count).contains(share.trailingGaps)
        else { return false }
      }
      let validRatio = share == nil ? (0.1...0.9).contains(ratio) : ratio > 0 && ratio < 1
      return validRatio && a.valid && b.valid
    }
  }

  func inserting(_ id: String, beside target: String, in area: CGRect) -> Split {
    switch self {
    case .leaf(let existing):
      guard existing == target else { return self }
      return .branch(horizontal: area.width >= area.height, ratio: 0.5, self, .leaf(id))
    case .branch(let horizontal, let ratio, let a, let b, let share):
      let (left, right) = area.split(horizontal, ratio, 0)
      return .branch(
        horizontal: horizontal, ratio: ratio, a.inserting(id, beside: target, in: left),
        b.inserting(id, beside: target, in: right), share: share)
    }
  }

  func removing(_ id: String) -> Split? {
    removing { $0 == id }
  }

  func removing(where matches: (String) -> Bool) -> Split? {
    switch self {
    case .leaf(let key): return matches(key) ? nil : self
    case .branch(let horizontal, let ratio, let a, let b, let share):
      let first = a.removing(where: matches)
      let second = b.removing(where: matches)
      guard let first, let second else { return first ?? second }
      return .branch(horizontal: horizontal, ratio: ratio, first, second, share: share)
    }
  }

  private func minimum(horizontal: Bool, gap: Double, sizes: [String: CGSize]) -> Double {
    switch self {
    case .leaf(let id):
      let size = sizes[id] ?? .zero
      return max(1, horizontal ? size.width : size.height)
    case .branch(let axis, _, let a, let b, _):
      let first = a.minimum(horizontal: horizontal, gap: gap, sizes: sizes)
      let second = b.minimum(horizontal: horizontal, gap: gap, sizes: sizes)
      return axis == horizontal ? first + gap + second : max(first, second)
    }
  }

  func frames(in area: CGRect, gap: Double, minimums: [String: CGSize]) -> [String: CGRect] {
    switch self {
    case .leaf(let id): return [id: area]
    case .branch(let horizontal, let ratio, let a, let b, let share):
      let (left, right) = area.split(
        horizontal, ratio, gap,
        first: a.minimum(horizontal: horizontal, gap: gap, sizes: minimums),
        second: b.minimum(horizontal: horizontal, gap: gap, sizes: minimums),
        trailingGaps: share?.trailingGaps ?? 0)
      return a.frames(in: left, gap: gap, minimums: minimums).merging(
        b.frames(in: right, gap: gap, minimums: minimums)
      ) { first, _ in first
      }
    }
  }
}

extension CGRect {
  func fitting(_ area: CGRect) -> CGRect {
    let w = min(width, area.width)
    let h = min(height, area.height)
    return CGRect(
      x: min(max(minX, area.minX), area.maxX - w), y: min(max(minY, area.minY), area.maxY - h),
      width: w, height: h)
  }

  func split(
    _ horizontal: Bool, _ ratio: Double, _ gap: Double,
    first: Double = 1, second: Double = 1, trailingGaps: Int = 0
  ) -> (CGRect, CGRect) {
    let edge: CGRectEdge = horizontal ? .minXEdge : .minYEdge
    let extent = horizontal ? width : height
    let spacing = min(gap, max(0, extent - 2))
    let available = extent - spacing
    let remaining = available - Double(trailingGaps) * spacing
    let preferred = ((remaining > 0 ? remaining : available) * ratio).rounded()
    let distance =
      first + second <= available ? min(max(first, preferred), available - second) : preferred
    let (a, rest) = divided(atDistance: distance, from: edge)
    return (a, rest.divided(atDistance: spacing, from: edge).remainder)
  }
}
