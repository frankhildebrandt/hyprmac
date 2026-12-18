import CoreGraphics
import Testing

@testable import HyprMacKit

private let frame = CGRect(x: 0, y: 0, width: 400, height: 600)

@Test func onlyAnActualWindowMoveUsesTheReleasePoint() {
  let point = CGPoint(x: 480, y: 30)
  let drag = WindowDrag(id: "a", start: frame, release: point)
  #expect(drag.dropPoint(after: frame) == nil)
  #expect(drag.dropPoint(after: frame.offsetBy(dx: 1, dy: 0)) == nil)
  #expect(drag.dropPoint(after: frame.offsetBy(dx: 300, dy: 15)) == point)
}

@Test func resizingFromTheLeftDoesNotSwapTiles() {
  let drag = WindowDrag(id: "a", start: frame, release: CGPoint(x: -120, y: 120))
  #expect(drag.dropPoint(after: CGRect(x: -120, y: 0, width: 520, height: 600)) == nil)
}

@Test func anExternalTranslationWithoutAMouseEventUsesTheNewWindowCenter() {
  let drag = WindowDrag(id: "a", start: frame)
  #expect(drag.dropPoint(after: frame.offsetBy(dx: -500, dy: 80)) == CGPoint(x: -300, y: 380))
}

@Test func anUnconfirmedAnimationOrARefusedTargetDoesNotTriggerAnImplicitDrop() {
  let drag = WindowDrag(id: "a", start: frame)
  let current = frame.offsetBy(dx: 160, dy: 0)
  #expect(drag.dropPoint(after: current, target: frame.offsetBy(dx: 340, dy: 0)) == nil)
  #expect(drag.dropPoint(after: current, target: frame) == CGPoint(x: 360, y: 300))
}

@Test @MainActor func onlyTheGrabbedWindowIsInterruptedOnceAndKeepsTheReleasePoint() {
  let events = WindowEvents()
  events.press(WindowDrag(id: "a", start: frame))
  #expect(events.beginDrag() == "a")
  #expect(events.beginDrag() == nil)
  let point = CGPoint(x: -520, y: 120)
  events.release(at: point)
  #expect(events.drag?.id == "a")
  #expect(events.drag?.dropPoint(after: frame.offsetBy(dx: -630, dy: 90)) == point)
}

@Test @MainActor func titleBarDragsCanEndWithoutIntermediateMouseSamples() {
  let events = WindowEvents()
  events.press(WindowDrag(id: "a", start: frame))
  let point = CGPoint(x: -390, y: 30)
  events.release(at: point)
  #expect(events.drag?.dropPoint(after: frame) == nil)
  #expect(events.drag?.dropPoint(after: frame.offsetBy(dx: -200, dy: 3)) == point)
}

@Test func anAnchoredEdgeChangeOnlyResizesWhenTheStartWasConfirmed() {
  let drag = WindowDrag(id: "a", start: frame)
  let larger = CGRect(x: 0, y: 0, width: 500, height: 600)
  #expect(drag.isResize(larger, target: frame))
  #expect(!drag.isResize(larger, target: frame.offsetBy(dx: 120, dy: 0)))
  #expect(!drag.isResize(frame, target: frame))
  #expect(!drag.isResize(larger.offsetBy(dx: 50, dy: 100), target: frame))
}

@Test func resizeHandlesInTheGapBelongToTheNearestVisibleWindow() {
  let targets = ["a": frame, "b": frame.offsetBy(dx: 408, dy: 0)]
  #expect(WindowDrag.nearestEdge(to: CGPoint(x: 402, y: 40), frames: targets) == "a")
  #expect(WindowDrag.nearestEdge(to: CGPoint(x: 406, y: 200), frames: targets) == "b")
  #expect(WindowDrag.nearestEdge(to: CGPoint(x: -80, y: 0), frames: targets) == nil)
  #expect(WindowDrag.nearestEdge(to: CGPoint(x: 200, y: 40), frames: targets) == nil)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func aHeldTitleBarStartsTrackingWithoutAnIntermediateMouseEvent() async throws {
  let events = WindowEvents()
  var tracked: [String] = []
  let (holds, signal) = AsyncStream<Void>.makeStream()
  events.press(
    WindowDrag(id: "a", start: frame),
    onHold: { drag in
      tracked.append(drag.id)
      signal.yield()
    })
  #expect(tracked.isEmpty)
  var iterator = holds.makeAsyncIterator()
  try #require(await iterator.next() != nil)
  try #require(tracked == ["a"])
  #expect(events.beginDrag() == nil)
  events.release(at: CGPoint(x: 18, y: 23))
  events.press(WindowDrag(id: "b", start: frame), onHold: { drag in tracked.append(drag.id) })
  events.release(at: CGPoint(x: 100, y: 100))
  try await Task.sleep(for: .milliseconds(160))
  #expect(tracked == ["a"])
}

@Test @MainActor func theFirstDraggedEventRecoversAMissedTitleBarPressExactlyOnce() {
  let events = WindowEvents()
  let first = WindowDrag(id: "a", start: frame)
  let second = WindowDrag(id: "b", start: frame.offsetBy(dx: 408, dy: 0))
  #expect(events.beginDrag(recovering: first) == "a")
  #expect(events.beginDrag(recovering: second) == nil)
  #expect(events.drag == first)
  events.release(at: CGPoint(x: 470, y: 100))
  #expect(events.beginDrag(recovering: second) == "b")
  #expect(events.drag == second)
}

@Test @MainActor func aBusyWindowAtTheHoldThresholdKeepsItsPressForAnActualDrag() async {
  let events = WindowEvents()
  var started = false
  events.press(
    WindowDrag(id: "a", start: frame), canStartOnHold: { false }, onHold: { _ in started = true })
  try? await Task.sleep(for: .milliseconds(160))
  #expect(!started)
  #expect(events.beginDrag(recovering: WindowDrag(id: "b", start: frame)) == "a")
  #expect(events.beginDrag() == nil)
}

@Test func draggingUsesTheVisibleWindowBoundsEvenWhenAccessibilityStillReportsTheOldFrame() {
  let moved = frame.offsetBy(dx: -740, dy: 232)
  let info: [String: Any] = [
    kCGWindowNumber as String: CGWindowID(43), kCGWindowOwnerPID as String: pid_t(29),
    kCGWindowBounds as String: moved.dictionaryRepresentation,
  ]
  var reads = 0
  func slowFrame() -> CGRect {
    reads += 1
    return frame
  }
  let live = WindowGeometry.frame(for: 43, pid: 29, in: info) ?? slowFrame()
  #expect(live == moved)
  #expect(reads == 0)
  #expect(WindowGeometry.frame(for: 43, pid: 32, in: info) == nil)
  #expect(WindowGeometry.frame(for: 45, pid: 29, in: info) == nil)
  #expect(WindowGeometry.frame(for: 43, pid: 29, in: nil) ?? slowFrame() == frame)
  #expect(reads == 1)
}

@Test @MainActor func onlyARealTranslationUnderThePointerRecoversAMissingMouseSequence() {
  let events = WindowEvents()
  let move = WindowDrag(id: "a", start: frame)
  let point = CGPoint(x: 120, y: 37)
  #expect(!events.recover(move, frame: frame, at: point))
  #expect(!events.recover(move, frame: frame.offsetBy(dx: 600, dy: 0), at: point))
  let moved = frame.offsetBy(dx: 40, dy: 21)
  #expect(events.recover(move, frame: moved, at: point))
  #expect(events.drag == move)
  #expect(!events.recover(move, frame: moved, at: point))
}

@Test @MainActor func draggingAnExternalFileOverAStationaryWindowDoesNotGrabATile() {
  let events = WindowEvents()
  events.press(nil)
  let other = WindowDrag(id: "a", start: frame)
  let point = CGPoint(x: 105, y: 17)
  #expect(events.beginDrag(recovering: other.moving(to: frame, under: point)) == nil)
  #expect(events.drag == nil)
  #expect(
    events.beginDrag(recovering: other.moving(to: frame.offsetBy(dx: 40, dy: 8), under: point))
      == "a")
}
