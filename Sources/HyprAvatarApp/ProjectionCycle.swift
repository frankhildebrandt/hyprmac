import Foundation
import HyprAvatarControl

/// The live stage and the film both choose at the cue, independently of image loading and frame rate.
struct ProjectionCycle: Codable, Equatable, Sendable {
  private var next: Display.Projection
  private var closedAt: Date?

  init(next: Display.Projection = .unfold) { self.next = next }

  /// During the 1.1 seconds of withdrawal in track.mjs all requests compete for one opening.
  mutating func show(_ slide: Display?, after previous: Display?, now: Date) -> Display? {
    var result = slide
    if let previous, (closedAt ?? .distantPast).timeIntervalSince(now) <= 1e-6 {
      let active = previous.projection ?? .unfold
      if previous.side == slide?.side {
        result?.projection = active
        return result
      }
      closedAt = now.addingTimeInterval(1.1)
      next = active.successor
    }
    result?.projection = slide?.projection ?? next
    return result
  }
}

extension Display.Projection {
  fileprivate var successor: Self {
    switch self {
    case .unfold: .scan
    case .scan: .tiles
    case .tiles: .line
    case .line: .unfold
    }
  }
}
