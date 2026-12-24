import Foundation
import Testing

@testable import HyprMacKit

extension WorkspaceAppTests {
  @Test func aSmallDividerMoveIsMeasuredAfterTheGapsBetweenLaterRows() throws {
    var desktop = try populated()
    let before = desktop.frames(gap: 12)
    #expect(before["a"]?.height == 384)
    try desktop.execute(["window.resize_step", "a", "down", "4"], frames: before)
    #expect(desktop.frames(gap: 12)["a"]?.height == 388)
    try connect(&desktop)
    #expect(desktop.frames(gap: 12)["a"]?.height == 388)
  }

  private func populated() throws -> Desktop {
    var desktop = Desktop()
    try connect(&desktop)
    try desktop.execute(["workspace.focus", "6"])
    for id in ["a", "b", "other", "last"] { open(id, in: &desktop, on: "side") }
    return desktop
  }

  @Test(arguments: [["a", "down"], ["b", "down"], ["other", "up"]])
  func swappingToOrFromAFixedPlaceLeavesTilesAndFocusAlone(_ move: [String]) throws {
    var desktop = try populated()
    let before = desktop.frames(gap: 0)
    try desktop.execute(["window.swap"] + move, frames: before)
    #expect(desktop.frames(gap: 0) == before)
    #expect(desktop.current.focus == "last")
  }

  @Test(arguments: [["a", "b"], ["other", "a"], ["b", "other"]])
  func draggingAcrossAFixedPlacePredictsAndRestoresTheOriginalTile(_ move: [String]) throws {
    var desktop = try populated()
    let before = desktop.frames(gap: 0)
    let start = try #require(before[move[0]])
    let end = try #require(before[move[1]])
    let drag = WindowDrag(id: move[0], start: start)
    for y in [end.midY, end.minY + 10] {
      let point = CGPoint(x: end.midX, y: y)
      let motion = start.offsetBy(dx: point.x - start.midX, dy: point.y - start.midY)
      let preview = desktop.projection(of: drag, frame: motion, at: point, targets: before, gap: 0)
      #expect(preview?.changes == [move[0]: start])
      try desktop.drop(move[0], at: point, frames: before, observedFrame: motion)
      #expect(desktop.frames(gap: 0) == before)
      #expect(desktop.current.focus == "last")
    }
  }

  @Test func masterCanPromoteASecondWindowWithoutTakingTheOriginalDwindlePlace() throws {
    var desktop = try populated()
    open("second", in: &desktop, bundle: "a", on: "side")
    try desktop.execute(["layout.set", "master"])
    let master = desktop.frames(gap: 0)
    let left = try #require(master["a"])
    try desktop.drop("second", at: CGPoint(x: left.midX, y: left.midY), frames: master)
    open("c", in: &desktop)
    #expect(desktop.frames(gap: 0)["second"] == left)
    try desktop.execute(["layout.set", "dwindle"])
    let frames = desktop.frames(gap: 0)
    #expect(frames["a"] == CGRect(x: 1200, y: 0, width: 800, height: 300))
    #expect(frames["c"] == CGRect(x: 1200, y: 600, width: 800, height: 300))
    #expect(try #require(frames["second"]).minY >= 900)
    #expect(desktop.current.focus == "c")
  }

  @Test func anExplicitMonitorMoveOutlastsAStaleSpaceObservation() throws {
    var desktop = try populated()
    try desktop.execute(["window.move_monitor", "a", "left"], frames: desktop.frames(gap: 0))
    desktop.assign("a", to: NativeDesktop(display: "side", uuid: "chat"), in: tall)
    #expect(desktop.owner(of: "a") == "1")
    desktop.assign("a", to: NativeDesktop(display: "main", uuid: "work"), in: wide)
    open("next", in: &desktop, bundle: "a")
    #expect(desktop.frames(gap: 0)["a"] == wide)
    #expect(desktop.frames(gap: 0)["next"] == CGRect(x: 1200, y: 0, width: 800, height: 400))
  }

  @Test func unlistedTilesCanStillSwapAndSplitBelowTheFixedRows() throws {
    var desktop = try populated()
    let before = desktop.frames(gap: 0)
    try desktop.execute(["window.swap", "other", "right"], frames: before)
    let swapped = desktop.frames(gap: 0)
    #expect(swapped["last"] == before["other"])
    #expect(swapped["other"] == before["last"])
    try desktop.drop("last", at: CGPoint(x: 1800, y: 810), frames: swapped)
    let split = desktop.frames(gap: 0)
    #expect(split["a"] == before["a"])
    #expect(split["b"] == before["b"])
    #expect(split["last"] == CGRect(x: 1200, y: 800, width: 800, height: 200))
    #expect(split["other"] == CGRect(x: 1200, y: 1000, width: 800, height: 200))
  }
}
