import CoreGraphics
import Testing

@testable import HyprMacKit

private let full = CGRect(x: -2056, y: 310, width: 2056, height: 1290)
private let tile = CGRect(x: -1024, y: 318, width: 1016, height: 1274)

@Test func systemAnimationShrinksBeforeMovingToTheRight() {
  let transition = WindowTransition(from: full, to: tile)
  #expect(transition.systemFrames == [CGRect(x: -2056, y: 310, width: 1016, height: 1274), tile])
}

@Test func systemAnimationMovesBeforeExpandingAcrossADisplayEdge() {
  let transition = WindowTransition(from: tile, to: full)
  #expect(transition.systemFrames == [CGRect(x: -2056, y: 310, width: 1016, height: 1274), full])
}

@Test func twoMatchingOversizedReadingsConfirmOnlyTheConstrainedAxis() {
  let target = CGRect(x: 3848, y: 771, width: 708, height: 1253)
  let clamped = CGRect(x: 3848, y: 771, width: 800, height: 1253)
  let result = Placement(target: target, first: clamped, retry: clamped)
  #expect(result.minimum == CGSize(width: 800, height: 0))
}

@Test func anUnfinishedResizeIsNotAMinimumSize() {
  let partial = CGRect(x: -1024, y: 318, width: 1431, height: 1281)
  let result = Placement(target: tile, first: full, retry: partial)
  #expect(result.minimum == nil)
}

@Test func aLaterHeightLimitKeepsTheKnownWidthAndDoesNotTriggerRepeatedReflow() {
  let target = CGRect(x: 0, y: 0, width: 900, height: 310)
  let clamped = CGRect(x: 0, y: 0, width: 900, height: 410)
  let result = Placement(target: target, first: clamped, retry: clamped)
  let old = CGSize(width: 800, height: 0)
  let both = CGSize(width: 800, height: 410)
  #expect(result.newMinimum(after: old) == both)
  #expect(result.newMinimum(after: both) == nil)
}
