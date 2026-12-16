import CoreGraphics

struct StreamHandoff {
  enum Action: Equatable {
    case wait(Double)
    case reveal
    case timeout
  }

  let end: Double
  let target: CGRect

  func action(
    at now: Double, completed: Bool, observed: CGRect?, neighbors: [WindowTransition?] = []
  ) -> Action {
    if now < end { return .wait(end - now) }
    if completed && observed?.matches(target) == true && neighbors.allSatisfy(clearOfTarget) {
      return .reveal
    }
    let remaining = end + 0.75 - now
    guard remaining > 0 else { return .timeout }
    return .wait(completed ? min(0.004, remaining) : remaining)
  }

  private func clearOfTarget(_ neighbor: WindowTransition?) -> Bool {
    guard let neighbor else { return false }
    return neighbor.from.union(neighbor.to).intersection(target).isEmpty
  }
}
