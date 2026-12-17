import CoreGraphics
import Testing

@testable import HyprMacKit

private let full = CGRect(x: -2056, y: 310, width: 2056, height: 1290)
private let tile = CGRect(x: -1024, y: 318, width: 1016, height: 1274)

@Test func anUnreadableStartDuringDockActivityDoesNotDiscardThePlacement() async {
  var frames: [CGRect?] = [nil, full]
  let transition = await WindowTransition.read(to: tile) { frames.removeFirst() }
  #expect(transition?.from == full)
  #expect(transition?.to == tile)
}

@Test func missingStartingFramesStopAfterThreeReads() async {
  var reads = 0
  let transition = await WindowTransition.read(to: tile) {
    reads += 1
    return nil
  }
  #expect(transition == nil)
  #expect(reads == 3)
}

@Test func systemAnimationShrinksBeforeMovingToTheRight() {
  let transition = WindowTransition(from: full, to: tile)
  #expect(
    transition.steps(system: true, duration: 300) == [
      CGRect(x: -2056, y: 310, width: 1016, height: 1274), tile,
    ])
}

@Test func systemAnimationMovesBeforeExpandingAcrossADisplayEdge() {
  let transition = WindowTransition(from: tile, to: full)
  #expect(
    transition.steps(system: true, duration: 300) == [
      CGRect(x: -2056, y: 310, width: 1016, height: 1274), full,
    ])
}

@Test func twoMatchingOversizedReadingsConfirmOnlyTheConstrainedAxis() {
  let target = CGRect(x: 3848, y: 771, width: 708, height: 1253)
  let clamped = CGRect(x: 3848, y: 771, width: 800, height: 1253)
  var result = Placement(target: target)
  result.observe(clamped, resized: true)
  result.observe(clamped, resized: true)
  #expect(result.minimum == CGSize(width: 800, height: 0))
}

@Test func anUnfinishedResizeIsNotAMinimumSize() {
  let partial = CGRect(x: -1024, y: 318, width: 1431, height: 1281)
  var result = Placement(target: tile)
  result.observe(full, resized: true)
  result.observe(partial, resized: true)
  #expect(result.minimum == nil)
}

@Test func aLaterHeightLimitKeepsTheKnownWidthAndDoesNotTriggerRepeatedReflow() {
  let target = CGRect(x: 0, y: 0, width: 900, height: 310)
  let clamped = CGRect(x: 0, y: 0, width: 900, height: 410)
  var result = Placement(target: target)
  result.observe(clamped, resized: true)
  result.observe(clamped, resized: true)
  let old = CGSize(width: 800, height: 0)
  let both = CGSize(width: 800, height: 410)
  #expect(result.newMinimum(after: old) == both)
  #expect(result.newMinimum(after: both) == nil)
}

@Test func anUnconfirmedResizeNeedsTwoSubsequentSuccessesToLearnTheLimit() {
  let target = CGRect(x: 3848, y: -490, width: 616, height: 2514)
  let clamped = CGRect(x: 3848, y: -490, width: 700, height: 2514)
  var result = Placement(target: target)
  result.observe(clamped, resized: false)
  result.observe(clamped, resized: true)
  #expect(result.needsRetry)
  #expect(result.minimum == nil)
  result.observe(clamped, resized: true)
  #expect(result.minimum == CGSize(width: 700, height: 0))
  #expect(!result.needsRetry)
}

@Test func missingOrUnconfirmedRepliesCannotCauseAnEndlessResizeLoop() {
  var result = Placement(target: tile)
  result.observe(nil, resized: false)
  result.observe(full, resized: false)
  #expect(result.needsRetry)
  result.observe(full, resized: false)
  #expect(!result.needsRetry)
  #expect(result.minimum == nil)
}

@Test func adjustingNeighborsForANewMinimumDoesNotReplayTheLayoutAnimation() {
  let resized = CGRect(origin: tile.origin, size: full.size)
  let moved = full.offsetBy(dx: 120, dy: 0)
  #expect(Animation.correction.duration(full, tile) == 0)
  #expect(Animation.correction.duration(tile, resized) == 0)
  #expect(Animation.correction.duration(full, moved) == 0)
  #expect(Animation().duration(full, tile) == 300)
}

@Test func anImmediatePlacementMovesAwayFromTheScreenEdgeBeforeExpanding() {
  let small = CGRect(x: 1959, y: 107, width: 1804, height: 1349)
  let large = CGRect(x: 1924, y: 38, width: 1908, height: 1487)
  let transition = WindowTransition(from: small, to: large)
  #expect(
    transition.steps(system: false, duration: 0) == [
      CGRect(origin: large.origin, size: small.size), large,
    ])
}
