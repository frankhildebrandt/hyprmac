import CoreGraphics
import Testing

@testable import WindowAnimation

private let target = CGRect(x: 4100, y: -450, width: 900, height: 500)
private let handoff = SnapshotHandoff(end: 5, targets: [target])

@Test func fastWindowsWaitOnlyUntilAnimationEnd() {
  #expect(handoff.action(at: 4.875, observed: [target], completed: true) == .wait(0.125))
  #expect(handoff.action(at: 5, observed: [target], completed: true) == .reveal)
}

@Test func matchingGeometryStillRequiresCompletedWrites() {
  #expect(handoff.action(at: 5.25, observed: [target], completed: false) == .wait(0.5))
  #expect(handoff.action(at: 5.30, observed: [target], completed: true) == .reveal)
}

@Test func lateWindowsRevealAsSoonAsTheirGeometryMatches() {
  let old = target.offsetBy(dx: 30, dy: 0)
  guard case .wait(let retry) = handoff.action(at: 5.05, observed: [old], completed: true) else {
    Issue.record("A completed AX request can still leave the old frame on screen")
    return
  }
  #expect(retry > 0 && retry < 1.0 / 60)
  #expect(handoff.action(at: 5.05 + retry, observed: [target], completed: true) == .reveal)
}

@Test func missingWindowStopsRetriesAtTheDeadline() {
  #expect(handoff.action(at: 5.75, observed: [], completed: true) == .timeout)
}

@Test func readyWindowsExcludeUnfinishedAndObstructedTargets() {
  let second = target.offsetBy(dx: 0, dy: 516)
  let third = second.offsetBy(dx: 0, dy: 516)
  let targets = [target, second, third]
  let transition = SnapshotHandoff(end: 5, targets: targets)
  let overlap = target.offsetBy(dx: 0, dy: 50)
  #expect(transition.readyWindows([overlap, second, third], finished: [1, 2]) == [2])
  #expect(transition.readyWindows(targets, finished: [1, 2]) == [1, 2])
  #expect(transition.readyWindows([target, second], finished: [0, 1]) == [])
}
