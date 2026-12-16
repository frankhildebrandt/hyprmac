import CoreGraphics

struct SnapshotLayout {
  let region: CGRect

  static func canReveal(observed: [CGRect], targets: [CGRect]) -> Bool {
    guard !targets.isEmpty, observed.count == targets.count else { return false }
    return zip(observed, targets).allSatisfy { $0.frameError(to: $1) <= 1 }
  }

  func localFrame(_ frame: CGRect) -> CGRect {
    CGRect(
      x: frame.minX - region.minX, y: region.maxY - frame.maxY,
      width: frame.width, height: frame.height)
  }
}

extension CGRect {
  func frameError(to goal: CGRect) -> CGFloat {
    max(
      abs(minX - goal.minX), abs(minY - goal.minY),
      abs(width - goal.width), abs(height - goal.height))
  }
}
