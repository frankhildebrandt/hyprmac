import CoreGraphics

struct StreamMotion {
  enum Readiness: Equatable {
    case wait(Double)
    case ready, fallback
  }

  let area: CGRect
  private let interval: Double
  let start: Double
  let duration: Double

  init?(from: CGRect, to: CGRect, in area: CGRect, animation: Animation, fps: Int, now: Double) {
    guard !from.matches(to), area.contains(from), area.contains(to) else { return nil }
    self.area = area
    interval = fps > 0 ? 1 / Double(fps) : 0.033
    start = now + interval
    duration = Double(animation.duration(from, to)) / 1000
    guard duration > 0 else { return nil }
  }

  /// Count actual checks. The main run loop can miss refreshes while creating a panel.
  func readiness(at now: Double, visible: Bool, misses: Int = 0) -> Readiness {
    if now < start { return .wait(start - now) }
    guard now < start + duration else { return .fallback }
    if visible { return .ready }
    guard misses < 2 else { return .fallback }
    return .wait(min(interval, start + duration - now))
  }

  /// WindowServer uses top-left global coordinates. The panel's layer starts at bottom left.
  func local(_ frame: CGRect) -> CGRect {
    frame.topLeftCoordinates(top: area.maxY).offsetBy(dx: -area.minX, dy: 0)
  }

  func global(_ frame: CGRect) -> CGRect {
    frame.topLeftCoordinates(top: area.maxY).offsetBy(dx: area.minX, dy: 0)
  }
}
