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

@Test @MainActor func aHeldTitleBarStartsTrackingWithoutAnIntermediateMouseEvent() async {
  let events = WindowEvents()
  var tracked: [String] = []
  events.press(WindowDrag(id: "a", start: frame)) { drag in tracked.append(drag.id) }
  try? await Task.sleep(for: .milliseconds(180))
  #expect(tracked == ["a"])
  #expect(events.beginDrag() == nil)
  events.release(at: CGPoint(x: 18, y: 23))
  events.press(WindowDrag(id: "b", start: frame)) { drag in tracked.append(drag.id) }
  events.release(at: CGPoint(x: 100, y: 100))
  try? await Task.sleep(for: .milliseconds(160))
  #expect(tracked == ["a"])
}
