import CoreGraphics
import Foundation

/// A pending window can still move across the area between its current frame and its target.
struct SnapshotHandoff {
  enum Action: Equatable {
    case wait(TimeInterval)
    case reveal
    case timeout
  }

  let end: TimeInterval
  let targets: [CGRect]

  func readyWindows(_ observed: [CGRect], finished: Set<Int>) -> Set<Int> {
    guard observed.count == targets.count else { return [] }
    return finished.filter { i in
      guard observed[i].frameError(to: targets[i]) <= 1 else { return false }
      return targets.indices.allSatisfy { j in
        i == j || !observed[j].union(targets[j]).intersects(targets[i])
      }
    }
  }

  func action(at now: TimeInterval, observed: [CGRect], completed: Bool) -> Action {
    if now < end { return .wait(end - now) }
    if completed && SnapshotLayout.canReveal(observed: observed, targets: targets) {
      return .reveal
    }
    let remaining = end + 0.75 - now
    guard remaining > 0 else { return .timeout }
    return .wait(completed ? min(0.004, remaining) : remaining)
  }
}
