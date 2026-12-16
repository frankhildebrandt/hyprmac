import CoreGraphics
import Testing

@testable import HyprMacKit

private let target = CGRect(x: -1440, y: 58, width: 712, height: 1100)

@Test func previewWaitsForItsEndEvenWhenTheRealWindowArrivesEarly() {
  let handoff = StreamHandoff(end: 3, target: target)
  #expect(handoff.action(at: 2.75, completed: true, observed: target) == .wait(0.25))
  #expect(handoff.action(at: 3, completed: true, observed: target) == .reveal)
}

@Test func handoffChecksBothAXCompletionAndTheVisibleFrameWithOnePointTolerance() {
  let handoff = StreamHandoff(end: 3, target: target)
  #expect(handoff.action(at: 3, completed: false, observed: target) == .wait(0.75))
  #expect(handoff.action(at: 3, completed: true, observed: nil) == .wait(0.004))
  let late = target.offsetBy(dx: -2, dy: 0)
  #expect(handoff.action(at: 3, completed: true, observed: late) == .wait(0.004))
  let close = target.offsetBy(dx: -1, dy: 1)
  #expect(handoff.action(at: 3, completed: true, observed: close) == .reveal)
}

@Test func anUnresponsiveAppCannotLeaveItsPreviewOnScreenForever() {
  let handoff = StreamHandoff(end: 3, target: target)
  #expect(handoff.action(at: 3.5, completed: false, observed: nil) == .wait(0.25))
  #expect(handoff.action(at: 3.75, completed: false, observed: nil) == .timeout)
  #expect(handoff.action(at: 4, completed: true, observed: .zero) == .timeout)
}

private let screen = CGRect(x: -1440, y: -300, width: 1440, height: 2540)

@Test func previewUsesOneRefreshOfLeadAndTheConfiguredMotionDuration() throws {
  let motion = try #require(
    StreamMotion(
      from: target.offsetBy(dx: 10, dy: -40), to: target, in: screen,
      animation: Animation(move: 450), schedule: StreamSchedule(frameRates: [120], now: 1)))
  #expect(abs(motion.start - 1.0083333333) < 0.000001)
  #expect(motion.duration == 0.45)
  #expect(motion.local(target) == CGRect(x: 0, y: 1082, width: 712, height: 1100))
}

@Test func noPreviewForCorrectionsUnchangedGeometryOrDisplayCrossings() {
  func motion(from: CGRect, animation: Animation = Animation()) -> StreamMotion? {
    StreamMotion(
      from: from, to: target, in: screen, animation: animation,
      schedule: StreamSchedule(frameRates: [60], now: 0))
  }
  #expect(motion(from: target, animation: Animation()) == nil)
  #expect(motion(from: target.offsetBy(dx: 10, dy: 0), animation: .correction) == nil)
  #expect(motion(from: target.offsetBy(dx: 1440, dy: 0)) == nil)
  #expect(motion(from: target.offsetBy(dx: -20, dy: 0)) == nil)
}

@Test func onlyAnUnobstructedTileCanGiveWayToItsRealWindow() {
  let handoff = StreamHandoff(end: 5, target: target)
  let right = target.offsetBy(dx: 720, dy: 0)
  let crossing = WindowTransition(from: right.offsetBy(dx: -200, dy: 0), to: right)
  let clear = WindowTransition(from: right.offsetBy(dx: 0, dy: 24), to: right)
  func decision(_ neighbor: WindowTransition?) -> StreamHandoff.Action {
    handoff.action(at: 5, completed: true, observed: target, neighbors: [neighbor])
  }
  #expect(decision(crossing) == .wait(0.004))
  #expect(decision(nil) == .wait(0.004))
  #expect(decision(clear) == .reveal)
}

@Test func aLatePanelCanBecomeReadyOnTheNextRefreshButNeverAfterTheDeadline() throws {
  let motion = try #require(
    StreamMotion(
      from: target.offsetBy(dx: 10, dy: 0), to: target, in: screen,
      animation: Animation(), schedule: StreamSchedule(frameRates: [100], now: 0)))
  #expect(motion.readiness(at: 0, visible: true) == .wait(0.01))
  #expect(motion.readiness(at: 0.01, visible: false) == .wait(0.01))
  #expect(motion.readiness(at: 0.02, visible: true) == .ready)
  #expect(motion.readiness(at: 0.09, visible: false) == .fallback)
  #expect(motion.readiness(at: 0.2, visible: true) == .fallback)
}

@Test func retargetingUsesTheVisiblePositionOnAnOffsetDisplay() throws {
  let motion = try #require(
    StreamMotion(
      from: target.offsetBy(dx: 160, dy: 80), to: target, in: screen,
      animation: Animation(), schedule: StreamSchedule(frameRates: [60], now: 0)))
  let layer = CGRect(x: 96, y: 920, width: 635, height: 1100)
  #expect(motion.global(layer) == CGRect(x: -1344, y: 220, width: 635, height: 1100))
}

@Test func aDelayedFirstRunLoopTurnStillAllowsThePanelToAppear() throws {
  let motion = try #require(
    StreamMotion(
      from: target.offsetBy(dx: 10, dy: 0), to: target, in: screen,
      animation: Animation(), schedule: StreamSchedule(frameRates: [100], now: 0)))
  #expect(motion.readiness(at: 0.052, visible: false) == .wait(0.01))
  #expect(motion.readiness(at: 0.062, visible: true) == .ready)
}

@Test func oneLayoutStartsTogetherOneRefreshAfterTheLastDisplayIsPrepared() {
  let schedule = StreamSchedule(frameRates: [120, 60, 120], now: 22)
  #expect(abs(schedule.start - 22.0166667) < 0.000001)
  #expect(StreamSchedule(frameRates: [60, 0], now: 0).start == 0.033)
}

@Test func aThirdRefreshCanStillRevealThePanelWithoutDelayingAReadyOne() throws {
  let motion = try #require(
    StreamMotion(
      from: target.offsetBy(dx: 10, dy: 0), to: target, in: screen, animation: Animation(),
      schedule: StreamSchedule(frameRates: [60], now: 0)))
  let late = motion.start + 0.037
  #expect(motion.readiness(at: late, visible: false) == .wait(1.0 / 60))
  #expect(motion.readiness(at: late + 0.017, visible: true) == .ready)
  #expect(motion.readiness(at: motion.start + 0.075, visible: false) == .fallback)
}

@Test func windowServerCanConfirmALatePanelOnlyBeforeTheAnimationEnds() throws {
  let motion = try #require(
    StreamMotion(
      from: target.offsetBy(dx: 10, dy: 0), to: target, in: screen, animation: Animation(),
      schedule: StreamSchedule(frameRates: [60], now: 0)))
  var queries = 0
  func check(_ elapsed: Double, visible: Bool) -> StreamMotion.Readiness {
    motion.readiness(at: motion.start + elapsed, visible: visible) {
      queries += 1
      return true
    }
  }
  #expect(check(0.01, visible: false) == .wait(1.0 / 60))
  #expect(check(0.08, visible: true) == .ready)
  #expect(check(0.20, visible: false) == .fallback)
  #expect(queries == 0)
  #expect(check(0.08, visible: false) == .ready)
  #expect(queries == 1)
}
