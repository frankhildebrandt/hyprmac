import CoreGraphics
import Foundation

indirect enum Split: Codable, Equatable {
  case leaf(String)
  case branch(horizontal: Bool, ratio: Double, Split, Split)

  var ids: [String] {
    switch self {
    case .leaf(let id): [id]
    case .branch(_, _, let a, let b): a.ids + b.ids
    }
  }

  var valid: Bool {
    switch self {
    case .leaf: true
    case .branch(_, let ratio, let a, let b): (0.1...0.9).contains(ratio) && a.valid && b.valid
    }
  }

  func inserting(_ id: String, beside target: String, in area: CGRect) -> Split {
    switch self {
    case .leaf(let existing):
      guard existing == target else { return self }
      return .branch(horizontal: area.width >= area.height, ratio: 0.5, self, .leaf(id))
    case .branch(let horizontal, let ratio, let a, let b):
      let (left, right) = area.split(horizontal, ratio, 0)
      return .branch(
        horizontal: horizontal, ratio: ratio, a.inserting(id, beside: target, in: left),
        b.inserting(id, beside: target, in: right))
    }
  }

  func removing(_ id: String) -> Split? {
    switch self {
    case .leaf(let key): return key == id ? nil : self
    case .branch(let horizontal, let ratio, let a, let b):
      guard let first = a.removing(id) else { return b }
      guard let second = b.removing(id) else { return a }
      return .branch(horizontal: horizontal, ratio: ratio, first, second)
    }
  }

  func frames(in area: CGRect, gap: Double) -> [String: CGRect] {
    switch self {
    case .leaf(let id): return [id: area]
    case .branch(let horizontal, let ratio, let a, let b):
      let (left, right) = area.split(horizontal, ratio, gap)
      return a.frames(in: left, gap: gap).merging(b.frames(in: right, gap: gap)) { first, _ in first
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

  func split(_ horizontal: Bool, _ ratio: Double, _ gap: Double) -> (CGRect, CGRect) {
    let edge: CGRectEdge = horizontal ? .minXEdge : .minYEdge
    let extent = horizontal ? width : height
    let spacing = min(gap, max(0, extent - 2))
    let (a, rest) = divided(atDistance: ((extent - spacing) * ratio).rounded(), from: edge)
    return (a, rest.divided(atDistance: spacing, from: edge).remainder)
  }
}
