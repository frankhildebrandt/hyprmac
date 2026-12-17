import CoreGraphics
import Testing

@testable import HyprMacKit

private let main = CGRect(x: -1600, y: 20, width: 1600, height: 1000)

private func tiled(_ ids: [String]) -> Desktop {
  var d = Desktop()
  d.connect(["screen": main])
  for id in ids { d.add(id, on: "screen") }
  return d
}

@Test func resizingACornerUsesOnlyTheTwoSharedSplitEdges() throws {
  var d = tiled(["a", "b", "c"])
  let initial = d.frames(gap: 8)
  var proposed = try #require(initial["b"])
  proposed.origin.x -= 100
  proposed.size.width += 100
  proposed.size.height += 55
  try d.resize("b", to: proposed, frames: initial)
  let result = d.frames(gap: 8)
  #expect(result["b"] == proposed)
  #expect(result["a"]?.maxX == proposed.minX - 8)
  #expect(result["c"]?.minY == proposed.maxY + 8)
  #expect(result["c"]?.maxY == initial["c"]?.maxY)
}

@Test func resizingTheMasterUsesTheAxisThatActuallyFitsAndKeepsDwindle() throws {
  for stacked in [false, true] {
    var d = tiled(["a", "b", "c"])
    let dwindle = d.frames(gap: 8)
    try d.execute(["layout.set", "master"])
    let minimums =
      stacked ? ["a": CGSize(width: 890, height: 50), "b": CGSize(width: 800, height: 50)] : [:]
    let before = d.frames(gap: 8, minimums: minimums)
    var proposed = try #require(before["a"])
    if stacked { proposed.size.height += 80 } else { proposed.size.width += 80 }
    try d.resize("a", to: proposed, frames: before)
    #expect(d.frames(gap: 8, minimums: minimums)["a"] == proposed)
    try d.execute(["layout.set", "dwindle"])
    #expect(d.frames(gap: 8) == dwindle)
  }
}

@Test func resizingTwoStackNeighborsPreservesTheOtherRowsAndSurvivesRestart() throws {
  var d = tiled(["a", "b", "c", "d"])
  try d.execute(["layout.set", "master"])
  let initial = d.frames(gap: 8)
  var row = try #require(initial["c"])
  row.size.height += 76
  try d.resize("c", to: row, frames: initial)
  let data = try Snapshot(desktop: d, session: "test", minimized: []).data()
  var restored = try Snapshot.read(data, session: "test").desktop
  restored.connect(["screen": main])
  let final = restored.frames(gap: 8)
  #expect(final["a"] == initial["a"])
  #expect(final["b"] == initial["b"])
  #expect(final["c"] == row)
  #expect(final["d"]?.minY == row.maxY + 8)
  #expect(final["d"]?.maxY == initial["d"]?.maxY)
}

@Test func invalidStackWeightsAreRejectedBeforeTheyCanDistortAnEntireLayout() throws {
  for weight in [0.0, -1.0, Double.greatestFiniteMagnitude] {
    var d = tiled(["a", "b"])
    d.current.stackWeights = ["b": weight]
    let data = try Snapshot(desktop: d, session: "test", minimized: []).data()
    #expect(throws: CommandError.self) { try Snapshot.read(data, session: "test") }
  }
}

@Test func resizeCommandsUseAbsoluteScreenCoordinatesAndRespectLearnedLimits() throws {
  var d = tiled(["a", "b"])
  let args = ["window.resize", "a", "-1592", "28", "1300", "984"]
  #expect(try Command.parse(args).tool == "window_resize")
  try d.execute(args, frames: d.frames(gap: 8))
  let frames = d.frames(gap: 8, minimums: ["b": CGSize(width: 610, height: 60)])
  #expect(frames["b"]?.width == 610)
  #expect(frames["a"]?.width == 966)
  for width in ["0", "-1", "nan", "inf"] {
    #expect(throws: CommandError.self) {
      try Command.parse(["window.resize", "a", "0", "0", width, "300"])
    }
  }
}

@Test func closingStackNeighborsCannotInvalidateASavedResize() throws {
  var d = tiled(["a", "b", "c", "d", "e", "f", "g"])
  try d.execute(["layout.set", "master"])
  for id in ["c", "d", "e", "f", "g"].reversed() {
    let before = d.frames(gap: 8)
    let old = try #require(before[id])
    var shrink = old
    shrink.origin.y = old.maxY - 20
    shrink.size.height = 20
    try d.resize(id, to: shrink, frames: before)
  }
  for id in ["c", "d", "e", "f", "g"] { d.current.remove(id) }
  let data = try Snapshot(desktop: d, session: "test", minimized: []).data()
  #expect(try Snapshot.read(data, session: "test").desktop.current.order == ["a", "b"])
}

@Test func resizingPreviewsOnlyChangedTilesWithoutCommittingTheDrag() throws {
  var d = tiled(["a", "b", "c"])
  try d.execute(["layout.set", "master"])
  let initial = d.frames(gap: 8)
  let original = try #require(initial["c"])
  let drag = WindowDrag(id: "c", start: original)
  var changed = original
  changed.origin.y -= 30
  changed.size.height += 30
  let preview = try #require(d.projection(of: drag, frame: changed, targets: initial, gap: 8))
  #expect(preview.kind == .resize)
  #expect(preview.changes["c"] == changed)
  #expect(preview.changes["b"]?.maxY == changed.minY - 8)
  #expect(preview.changes["a"] == nil)
  #expect(d.frames(gap: 8) == initial)
  #expect(d.projection(of: drag, frame: original, targets: initial, gap: 8) == nil)
}
