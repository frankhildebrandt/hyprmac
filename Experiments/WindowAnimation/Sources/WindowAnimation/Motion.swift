import CoreGraphics
import Foundation

struct Motion {
  let from: CGRect
  let to: CGRect
  let start: TimeInterval
  let duration: TimeInterval
  var curve: Curve = .linear

  enum Curve: String {
    case linear, ease

    /// Invert the time axis of CSS ease (0.25, 0.1, 0.25, 1) before sampling displacement.
    func progress(at time: Double) -> Double {
      guard self == .ease, time > 0, time < 1 else { return time }
      var lower = 0.0
      var upper = 1.0
      for _ in 0..<24 {
        let t = (lower + upper) / 2
        let x = 0.75 * t * (1 - t) + t * t * t
        if x < time {
          lower = t
        } else {
          upper = t
        }
      }
      let t = (lower + upper) / 2
      return 0.3 * t * (1 - t) * (1 - t) + t * t * (3 - 2 * t)
    }
  }

  func reversed(at time: TimeInterval) -> Motion {
    Motion(from: frame(at: time), to: from, start: time, duration: duration, curve: curve)
  }

  func frame(at time: TimeInterval) -> CGRect {
    if time < start { return from }
    if time >= start + duration { return to }
    let progress = curve.progress(at: (time - start) / duration)
    return CGRect(
      x: from.minX + (to.minX - from.minX) * progress,
      y: from.minY + (to.minY - from.minY) * progress,
      width: from.width + (to.width - from.width) * progress,
      height: from.height + (to.height - from.height) * progress
    )
  }
}
