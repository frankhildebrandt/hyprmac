import Foundation
import Testing

@testable import HyprMacKit

private func openingOrders(_ apps: [String]) -> [[String]] {
  guard !apps.isEmpty else { return [[]] }
  return apps.flatMap { app in
    openingOrders(apps.filter { $0 != app }).map { [app] + $0 }
  }
}

extension WorkspaceAppTests {
  @Test func windowMinimumsConstrainTheRowsAndColumnsWithoutChangingTheirWeights() throws {
    var desktop = Desktop()
    try connect(&desktop)
    try desktop.execute(["workspace.focus", "6"])
    for id in ["c", "a", "d", "b"] { open(id, in: &desktop) }
    let standard = desktop.frames(gap: 12)
    let constrained = desktop.frames(gap: 12, minimums: ["c": CGSize(width: 520, height: 450)])
    #expect(constrained["a"] == standard["a"])
    #expect(constrained["c"] == CGRect(x: 1212, y: 738, width: 520, height: 450))
    #expect(constrained["d"] == CGRect(x: 1744, y: 738, width: 244, height: 450))
    #expect(desktop.frames(gap: 12) == standard)
  }

  @Test func narrowingTheRuleTurnsFormerPlacesIntoEditableRestorableTiles() throws {
    var desktop = Desktop()
    try connect(&desktop)
    try desktop.execute(["workspace.focus", "6"])
    for id in ["a", "b", "c"] { open(id, in: &desktop) }
    try connect(&desktop, rows: "b")
    let before = desktop.frames(gap: 12)
    #expect(before["b"] == CGRect(x: 1212, y: 12, width: 776, height: 582))
    try desktop.execute(["window.swap", "a", "down"], frames: before)
    let after = desktop.frames(gap: 12)
    #expect(after["a"] == before["c"])
    let data = try Snapshot(desktop: desktop, session: "boot", minimized: []).data()
    desktop = try Snapshot.read(data, session: "boot").desktop
    try connect(&desktop, rows: "b")
    #expect(desktop.frames(gap: 12) == after)
  }

  @Test(arguments: [false, true])
  func removingTheRuleLeavesAnEditableAndRestorableTree(_ restart: Bool) throws {
    var desktop = Desktop()
    try connect(&desktop)
    try desktop.execute(["workspace.focus", "6"])
    for id in ["a", "b", "c"] { open(id, in: &desktop) }
    if restart {
      let data = try Snapshot(desktop: desktop, session: "boot", minimized: []).data()
      desktop = try Snapshot.read(data, session: "boot").desktop
    }
    desktop.connect(displays, primary: "main", native: native, rules: [:])
    try desktop.drop("b", at: CGPoint(x: 1220, y: 120), frames: desktop.frames(gap: 12))
    #expect(desktop.frames(gap: 12)["b"]?.width == 382)
    _ = try Snapshot.read(
      Snapshot(desktop: desktop, session: "boot", minimized: []).data(), session: "boot")
    desktop.current.remove("b")
    let before = desktop.frames(gap: 12)
    try desktop.execute(["window.swap", "a", "down"], frames: before)
    #expect(desktop.frames(gap: 12)["a"] == before["c"])
    let data = try Snapshot(desktop: desktop, session: "boot", minimized: []).data()
    _ = try Snapshot.read(data, session: "boot")
  }

  @Test func largeFiniteWeightsStillLeaveProportionalSpaceForOtherWindows() throws {
    var desktop = Desktop()
    try connect(&desktop, rows: "1e308:a,1e308:b")
    try desktop.execute(["workspace.focus", "6"])
    open("b", in: &desktop)
    open("a", in: &desktop)
    open("other", in: &desktop, on: "side")
    #expect(desktop.frames(gap: 0)["other"]?.height == 400)
    _ = try Snapshot.read(
      Snapshot(desktop: desktop, session: "boot", minimized: []).data(), session: "boot")
  }

  @Test(arguments: ["1:a,99:b", "99:a,1:b"])
  func smallPositiveSharesRemainValidAcrossRestarts(_ rows: String) throws {
    var desktop = Desktop()
    try connect(&desktop, rows: rows)
    try desktop.execute(["workspace.focus", "6"])
    open("b", in: &desktop)
    open("a", in: &desktop)
    let data = try Snapshot(desktop: desktop, session: "boot", minimized: []).data()
    desktop = try Snapshot.read(data, session: "boot").desktop
    try connect(&desktop, rows: rows)
    #expect(desktop.frames(gap: 0)[rows.hasPrefix("1:") ? "a" : "b"]?.height == 12)
  }

  @Test func aLegacyWorkspaceReflowsInPlaceAsItsWindowsAreRecognized() throws {
    var desktop = Desktop()
    desktop.connect(displays, native: native)
    try desktop.execute(["workspace.focus", "2"])
    try desktop.execute(["workspace.focus", "6"])
    desktop.add("b", on: "side")
    desktop.add("a", on: "side")
    try connect(&desktop)
    open("a", in: &desktop, on: "side")
    open("b", in: &desktop, on: "side")
    #expect(desktop.frames(gap: 0)["a"] == CGRect(x: 1200, y: 0, width: 800, height: 600))
    #expect(desktop.current.focus == "a")
  }

  @Test func aSameBootRestartKeepsEditedSplitsAndRebuildsAfterAReboot() throws {
    var desktop = Desktop()
    try connect(&desktop)
    try desktop.execute(["workspace.focus", "6"])
    for id in ["a", "b", "c", "d"] { open(id, in: &desktop) }
    let standard = desktop.frames(gap: 12)
    try desktop.execute(["layout.ratio", "0.5"])
    try desktop.execute(
      ["window.resize_step", "c", "right", "40"], frames: desktop.frames(gap: 12))
    let resized = desktop.frames(gap: 12)
    let data = try Snapshot(desktop: desktop, session: "boot", minimized: []).data()
    desktop = try Snapshot.read(data, session: "boot").desktop
    try connect(&desktop)
    #expect(desktop.frames(gap: 12) == resized)
    desktop = try Snapshot.read(data, session: "new").desktop
    try connect(&desktop)
    #expect(desktop.frames(gap: 12).isEmpty)
    for id in ["d", "b", "a", "c"] { open(id, in: &desktop) }
    #expect(desktop.frames(gap: 12) == standard)
  }

  @Test func identicalRulesKeepManualResizesWhileChangedWeightsReflowTheExistingTiles() throws {
    var desktop = Desktop()
    try connect(&desktop)
    try desktop.execute(["workspace.focus", "6"])
    for id in ["a", "b", "c", "d"] { open(id, in: &desktop) }
    try desktop.execute(["window.resize_step", "a", "down", "40"], frames: desktop.frames(gap: 12))
    try desktop.execute(
      ["window.resize_step", "c", "right", "40"], frames: desktop.frames(gap: 12))
    let resized = desktop.frames(gap: 12)
    #expect(resized["a"]?.height == 424)
    #expect(resized["c"]?.width == 422)
    try connect(&desktop)
    for id in ["d", "c", "b", "a"] { open(id, in: &desktop) }
    #expect(desktop.frames(gap: 12) == resized)
    try connect(&desktop, rows: "2:a,b,c+d")
    #expect(desktop.current.focus == "d")
    #expect(desktop.frames(gap: 12)["a"]?.height == 576)
    #expect(desktop.frames(gap: 12)["c"]?.width == 382)
  }

  @Test func rowsAndColumnsShareTheSpaceLeftAfterAllGaps() throws {
    var desktop = Desktop()
    try connect(&desktop, rows: "a,b,c+d+e")
    try desktop.execute(["workspace.focus", "6"])
    for id in ["a", "b", "c", "d", "e"] { open(id, in: &desktop) }
    let frames = desktop.frames(gap: 12)
    #expect(frames["a"] == CGRect(x: 1212, y: 12, width: 776, height: 384))
    #expect(frames["b"] == CGRect(x: 1212, y: 408, width: 776, height: 384))
    #expect(frames["c"] == CGRect(x: 1212, y: 804, width: 251, height: 384))
    #expect(frames["d"] == CGRect(x: 1475, y: 804, width: 251, height: 384))
    #expect(frames["e"] == CGRect(x: 1738, y: 804, width: 250, height: 384))
  }

  @Test(arguments: ["a", "b", "c", "d"])
  func closingAWindowFreesItsSpaceUntilANewWindowTakesItsPlace(_ closed: String) throws {
    var desktop = Desktop()
    try connect(&desktop)
    try desktop.execute(["workspace.focus", "6"])
    for id in ["d", "c", "b", "a"] { open(id, in: &desktop) }
    let full = desktop.frames(gap: 0)
    desktop.current.remove(closed)
    let remaining = desktop.frames(gap: 0)
    if closed == "a" || closed == "b" {
      #expect(remaining["c"] == CGRect(x: 1200, y: 600, width: 400, height: 600))
    } else {
      #expect(
        remaining[closed == "c" ? "d" : "c"] == CGRect(x: 1200, y: 800, width: 800, height: 400))
    }
    for focus in remaining.keys {
      var reopened = desktop
      try reopened.execute(["window.focus", focus])
      open("new", in: &reopened, bundle: closed)
      var expected = full
      expected["new"] = expected.removeValue(forKey: closed)
      #expect(reopened.frames(gap: 0) == expected)
    }
  }

  @Test func unlistedAndAdditionalWindowsTileBelowTheOriginalAppEvenAfterFocusChanges() throws {
    var desktop = Desktop()
    try connect(&desktop)
    try desktop.execute(["workspace.focus", "6"])
    open("foreign", in: &desktop, on: "side")
    #expect(desktop.frames(gap: 0) == ["foreign": tall])
    open("first", in: &desktop, bundle: "a")
    open("second", in: &desktop, bundle: "a", on: "side")
    open("b", in: &desktop)
    try desktop.execute(["window.focus", "second"])
    let frames = desktop.frames(gap: 0)
    #expect(frames["first"] == CGRect(x: 1200, y: 0, width: 800, height: 400))
    #expect(frames["b"] == CGRect(x: 1200, y: 400, width: 800, height: 400))
    #expect(frames["foreign"]?.minY == 800)
    #expect(frames["second"]?.minY == 800)
    #expect(frames["foreign"]?.width == 400)
    #expect(frames["second"]?.width == 400)
    #expect(desktop.current.focus == "second")
    _ = try Snapshot.read(
      Snapshot(desktop: desktop, session: "boot", minimized: []).data(), session: "boot")
  }

  @Test(arguments: openingOrders(["a", "b", "c", "d"]))
  func everyOpeningOrderProducesTheSameWeightedRows(_ order: [String]) throws {
    var desktop = Desktop()
    try connect(&desktop, rows: "37:a,37:b,26:c+d")
    try desktop.execute(["workspace.focus", "6"])
    for id in order {
      if let first = desktop.current.order.first { try desktop.execute(["window.focus", first]) }
      open(id, in: &desktop)
    }
    #expect(
      desktop.frames(gap: 0) == [
        "a": CGRect(x: 1200, y: 0, width: 800, height: 444),
        "b": CGRect(x: 1200, y: 444, width: 800, height: 444),
        "c": CGRect(x: 1200, y: 888, width: 400, height: 312),
        "d": CGRect(x: 1600, y: 888, width: 400, height: 312),
      ])
  }
}
