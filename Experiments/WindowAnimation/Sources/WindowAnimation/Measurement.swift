import CoreGraphics
import Foundation

func p95(_ samples: [Double]) -> String {
  guard !samples.isEmpty else { return "n/a" }
  let index = Int(ceil(Double(samples.count) * 0.95)) - 1
  return String(format: "%.2f", samples.sorted()[index])
}

extension CGRect {
  /// The largest absolute deviation in position or size.
  func frameError(to goal: CGRect) -> CGFloat {
    max(
      abs(minX - goal.minX), abs(minY - goal.minY),
      abs(width - goal.width), abs(height - goal.height))
  }
}
