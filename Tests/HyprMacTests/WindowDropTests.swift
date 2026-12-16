import CoreGraphics
import Testing

@testable import HyprMacKit

private let left = CGRect(x: -800, y: 0, width: 800, height: 600)
private let right = left.offsetBy(dx: 800, dy: 0)

@Test func droppingInTheCenterSwapsDwindleLeavesKeepingRatiosAndMasterOrder() throws {
  var d = Desktop()
  d.connect(["left": left])
  for id in ["a", "b", "c"] { d.add(id, on: "left") }
  try d.execute(["layout.ratio", "0.6"])
  let before = d.frames(gap: 8)
  try d.drop("a", at: CGPoint(x: -160, y: 450), frames: before)
  let after = d.frames(gap: 8)
  #expect(after["a"] == before["c"])
  #expect(after["c"] == before["a"])
  #expect(after["b"] == before["b"])
  #expect(d.current.focus == "a")
  try d.execute(["layout.set", "master"])
  #expect(d.frames(gap: 0)["a"]?.minX == left.minX)
}

@Test func centerDropSwapsMasterWithAStackRowWithoutChangingDwindle() throws {
  var d = Desktop()
  d.connect(["left": left])
  for id in ["a", "b", "c"] { d.add(id, on: "left") }
  let original = d.frames(gap: 0)
  try d.execute(["layout.set", "master"])
  let before = d.frames(gap: 0)
  try d.drop("c", at: CGPoint(x: -600, y: 300), frames: before)
  let after = d.frames(gap: 0)
  #expect(after["c"] == before["a"])
  #expect(after["a"] == before["c"])
  try d.execute(["layout.set", "dwindle"])
  #expect(d.frames(gap: 0) == original)
}

@Test func dwindleEdgeDropRebuildsTheTargetSplitOnTheChosenSide() throws {
  for (x, y, expected) in [
    (-390, 150, CGRect(x: -400, y: 0, width: 200, height: 600)),
    (-10, 150, CGRect(x: -200, y: 0, width: 200, height: 600)),
    (-200, 10, CGRect(x: -400, y: 0, width: 400, height: 300)),
    (-200, 290, CGRect(x: -400, y: 300, width: 400, height: 300)),
  ] {
    var d = Desktop()
    d.connect(["left": left])
    for id in ["a", "b", "c"] { d.add(id, on: "left") }
    try d.drop("c", at: CGPoint(x: x, y: y), frames: d.frames(gap: 0))
    let frames = d.frames(gap: 0)
    #expect(frames["c"] == expected)
    #expect(frames["a"] == CGRect(x: -800, y: 0, width: 400, height: 600))
  }
}

@Test func masterEdgesReorderTheStackAndKeepTheSavedDwindleTree() throws {
  var d = Desktop()
  d.connect(["left": left])
  for id in ["a", "b", "c", "d"] { d.add(id, on: "left") }
  let original = d.frames(gap: 8)
  try d.execute(["layout.set", "master"])
  try d.drop("d", at: CGPoint(x: -180, y: 12), frames: d.frames(gap: 8))
  #expect(d.frames(gap: 8)["d"]?.minY == 8)
  try d.drop("a", at: CGPoint(x: -180, y: 586), frames: d.frames(gap: 8))
  #expect(d.frames(gap: 8)["a"]?.maxY == 592)
  #expect(d.frames(gap: 8)["d"]?.minX == -792)
  try d.execute(["layout.set", "dwindle"])
  #expect(d.frames(gap: 8) == original)
}

@Test func crossingDisplaysSplitsTheDestinationTileAndClosesTheSourceGap() throws {
  var d = Desktop()
  d.connect(["left": left, "right": right, "other": right.offsetBy(dx: 800, dy: 0)])
  for id in ["a", "b"] { d.add(id, on: "left") }
  for id in ["c", "d"] { d.add(id, on: "right") }
  d.add("e", on: "other")
  let before = d.frames(gap: 0)
  try d.drop("b", at: CGPoint(x: 200, y: 300), frames: before)
  let after = d.frames(gap: 0)
  #expect(after["a"] == left)
  #expect(after["b"] == CGRect(x: 0, y: 300, width: 400, height: 300))
  #expect(after["c"] == CGRect(x: 0, y: 0, width: 400, height: 300))
  #expect(after["d"] == before["d"])
  #expect(after["e"] == before["e"])
  #expect(d.active == "right")
  #expect(d.current.focus == "b")
  _ = try Snapshot.read(
    Snapshot(desktop: d, session: "boot", minimized: []).data(), session: "boot")
}

@Test func draggingAFloatingWindowBetweenDisplaysKeepsItsFrameOutsideTheTiles() throws {
  var d = Desktop()
  d.connect(["left": left, "right": right])
  d.add("a", on: "left")
  d.add("b", on: "right")
  try d.execute(["window.set_floating", "a", "true"])
  let actual = CGRect(x: 120, y: 180, width: 300, height: 200)
  try d.drop("a", at: CGPoint(x: 210, y: 195), frames: d.frames(gap: 0), observedFrame: actual)
  #expect(d.frames(gap: 0) == ["a": actual, "b": right])
  #expect(d.current.floating["a"] == actual)
  #expect(d.current.focus == "a")
}

@Test func anOuterGapCountsAsTheNearestEdgeOfTheDestination() throws {
  var d = Desktop()
  d.connect(["left": left, "right": right])
  d.add("a", on: "left")
  d.add("b", on: "right")
  try d.drop("a", at: CGPoint(x: 400, y: 1), frames: d.frames(gap: 12))
  let after = d.frames(gap: 12)
  #expect(after["a"] == CGRect(x: 12, y: 12, width: 776, height: 282))
  #expect(after["b"]?.minY == 306)
  #expect(d.spaces["1"]?.order.isEmpty == true)
}

@Test func windowDropCommandUsesTheVisibleTilesIncludingNegativeCoordinates() throws {
  var d = Desktop()
  d.connect(["left": left])
  d.add("a", on: "left")
  d.add("b", on: "left")
  d.add("hidden", on: "left")
  try d.execute(["window.focus", "a"])
  let tiles = d.frames(gap: 12, excluding: ["hidden"])
  try d.execute(["window.drop", "focused", "-200", "300"], frames: tiles)
  #expect(d.frames(gap: 12, excluding: ["hidden"])["a"] == tiles["b"])
  #expect(throws: CommandError.self) {
    try d.execute(["window.drop", "hidden", "-200", "300"], frames: tiles)
  }
}

@Test func draggingIntoTheMenuBarUsesTheTopEdgeOfThatMonitor() throws {
  var d = Desktop()
  d.connect(["left": left, "right": right])
  d.add("a", on: "left")
  d.add("b", on: "right")
  let actual = CGRect(x: 200, y: 0, width: 400, height: 300)
  try d.drop("a", at: CGPoint(x: 400, y: -3), frames: d.frames(gap: 0), observedFrame: actual)
  #expect(d.frames(gap: 0)["a"] == CGRect(x: 0, y: 0, width: 800, height: 300))
}
