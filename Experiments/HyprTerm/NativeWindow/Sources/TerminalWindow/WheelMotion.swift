import AppKit

/// AppKit reports precise movement in points and discrete wheel steps in rows.
public struct WheelMotion: Sendable {
  private var remainder = 0.0
  public init() {}

  public mutating func rows(
    deltaY: Double, precise: Bool, cellHeight: Double, began: Bool = false
  ) -> Int {
    if began || !precise { remainder = 0 }
    guard deltaY.isFinite, deltaY != 0, cellHeight.isFinite, cellHeight >= 1 else { return 0 }
    if !precise {
      let steps = Int(min(64, max(1, abs(deltaY).rounded())))
      return deltaY > 0 ? -steps : steps
    }
    let distance = min(64, max(-64, (remainder - deltaY) / cellHeight))
    let steps = Int(distance)
    remainder = (distance - Double(steps)) * cellHeight
    return steps
  }
}

/// Capture AppKit state before passing the event to the terminal's ordered input queue.
struct WheelGesture: Sendable {
  let point: CGPoint
  let delta: Double
  let precise: Bool
  let began: Bool
  let modifiers: NSEvent.ModifierFlags

  @MainActor init(event: NSEvent, point: CGPoint, scale: Double) {
    self.point = point
    precise = event.hasPreciseScrollingDeltas
    began = event.phase.contains(.began)
    modifiers = event.modifierFlags
    // AppKit moves Shift-wheel steps onto the horizontal axis.
    let shifted = modifiers.contains(.shift) && event.scrollingDeltaY == 0
    delta = (shifted ? event.scrollingDeltaX : event.scrollingDeltaY) * (precise ? scale : 1)
  }
}
