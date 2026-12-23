import Foundation
import Testing

@testable import HyprMacKit

extension WorkspaceAppTests {
  @Test func aVisibleResizeCanMatchTheDefaultRatioOfTheCompleteTree() throws {
    var desktop = Desktop()
    let rows = "5:a,1:b"
    try connect(&desktop, rows: rows)
    try desktop.execute(["workspace.focus", "6"])
    for id in ["a", "b", "extra"] { open(id, in: &desktop, on: "side") }
    let full = desktop.frames(gap: 0)
    desktop.hidden = ["a"]
    #expect(desktop.frames(gap: 0)["b"]?.height == 600)
    try desktop.execute(["layout.ratio", "0.25"])
    #expect(desktop.frames(gap: 0)["b"]?.height == 300)
    #expect(desktop.frames(gap: 0)["extra"]?.height == 900)

    let data = try Snapshot(desktop: desktop, session: "boot", minimized: []).data()
    desktop = try Snapshot.read(data, session: "boot").desktop
    try connect(&desktop, rows: rows)
    #expect(desktop.frames(gap: 0) == full)
    desktop.hidden = ["a"]
    #expect(desktop.frames(gap: 0)["b"]?.height == 300)
    try connect(&desktop, rows: "3:a,1:b")
    #expect(desktop.frames(gap: 0)["b"]?.height == 600)
  }

  @Test(arguments: [[], ["b", "c"]])
  func incompleteTargetsAfterWorkspaceFocusDoNotHideRows(_ ready: [String]) throws {
    var desktop = Desktop()
    try connect(&desktop, rows: "a,b,c")
    open("main", in: &desktop)
    for id in ["a", "b", "c"] { open(id, in: &desktop) }
    try desktop.execute(["workspace.focus", "6"])
    let partial = desktop.frames(gap: 0).filter { $0.key == "main" || ready.contains($0.key) }
    try desktop.execute(["layout.ratio", "0.6"], frames: partial)
    #expect(desktop.frames(gap: 0)["a"]?.height == 720)
    try desktop.execute(["layout.ratio", "0.4"], frames: partial, excluding: ["a"])
    #expect(desktop.frames(gap: 0, excluding: ["a"])["b"]?.height == 480)
  }

  @Test(arguments: ["9:a,b", "37:a,37:b,26:c+d"])
  func repeatedReturnsRespectTheEditedVisibleProportions(_ rows: String) throws {
    var desktop = Desktop()
    var settings = Settings()
    try settings.apply(["workspace", "6", "portrait", "dwindle", rows])
    let area = CGRect(x: 0, y: 0, width: 1440, height: 2530)
    desktop.connect(
      ["side": area], primary: "side", native: ["side": "chat"], rules: settings.workspaceRules)
    try desktop.execute(["workspace.focus", "6"])
    let pair = rows.hasPrefix("37")
    let ids = pair ? ["a", "b", "c", "d", "extra"] : ["a", "b", "extra"]
    for id in ids { open(id, in: &desktop, on: "side") }
    let before = desktop.frames(gap: 8)
    desktop.hidden = ["a"]
    let visible = desktop.frames(gap: 8)
    try desktop.execute(["layout.ratio", "0.6"], frames: visible, gap: 8)
    let edited = desktop.frames(gap: 8)
    #expect(edited["b"]?.height == (pair ? 1499 : 1504))
    for _ in 0..<3 {
      desktop.hidden = []
      let restored = desktop.frames(gap: 8)
      #expect(restored["a"] == before["a"])
      #expect(restored["b"]?.height == (pair ? 1079 : 599))
      desktop.hidden = ["a"]
      #expect(desktop.frames(gap: 8) == edited)
    }
  }

  @Test func aWeightedRowReclaimsItsShareAfterResizingAgainstAnExtra() throws {
    var desktop = Desktop()
    try connect(&desktop, rows: "3:a,b")
    try desktop.execute(["workspace.focus", "6"])
    for id in ["a", "b", "extra"] { open(id, in: &desktop, on: "side") }
    #expect(desktop.frames(gap: 0)["a"]?.height == 600)
    desktop.hidden = ["a"]
    try desktop.execute(["layout.ratio", "0.6"])
    #expect(desktop.frames(gap: 0)["b"]?.height == 720)
    desktop.hidden = []
    #expect(desktop.frames(gap: 0)["a"]?.height == 600)
  }

  @Test func aVisibleTenthCanBeLessThanATenthInTheCompleteTree() throws {
    var desktop = Desktop()
    try connect(&desktop, rows: "a,b,c")
    try desktop.execute(["workspace.focus", "6"])
    for id in ["a", "b", "c"] { open(id, in: &desktop) }
    desktop.hidden = ["c"]
    try desktop.execute(["layout.ratio", "0.1"])
    let data = try Snapshot(desktop: desktop, session: "boot", minimized: []).data()
    desktop = try Snapshot.read(data, session: "boot").desktop
    try connect(&desktop, rows: "a,b,c")
    #expect(desktop.frames(gap: 0)["a"]?.height == 80)
    desktop.hidden = ["c"]
    #expect(desktop.frames(gap: 0)["a"]?.height == 120)
  }

  @Test func aDragInTheOverflowStillMovesItsDividerWhenARowIsHidden() throws {
    var desktop = Desktop()
    try connect(&desktop, rows: "a,b")
    try desktop.execute(["workspace.focus", "6"])
    for id in ["a", "b", "first", "second"] { open(id, in: &desktop, on: "side") }
    desktop.hidden = ["b"]
    let before = desktop.frames(gap: 12)
    var proposed = try #require(before["first"])
    let drag = WindowDrag(id: "first", start: proposed)
    proposed.size.width += 32
    let preview = desktop.projection(of: drag, frame: proposed, targets: before, gap: 12)
    #expect(preview?.changes["first"] == proposed)
    _ = try desktop.interact(drag, frame: proposed, targets: before)
    #expect(desktop.frames(gap: 12)["first"] == proposed)
    desktop.hidden = []
    #expect(desktop.frames(gap: 12)["first"]?.width == proposed.width)
  }

  @Test func ratioEditsTheFirstVisibleDividerAndReturnsTheHiddenRowsShare() throws {
    var desktop = Desktop()
    try connect(&desktop, rows: "a,b,c")
    try desktop.execute(["workspace.focus", "6"])
    for id in ["a", "b", "c"] { open(id, in: &desktop) }
    desktop.hidden = ["a"]
    try desktop.execute(["layout.ratio", "0.6"], frames: desktop.frames(gap: 0))
    #expect(desktop.frames(gap: 0)["b"]?.height == 720)
    desktop.hidden = []
    #expect(desktop.frames(gap: 0)["a"]?.height == 400)
    #expect(desktop.frames(gap: 0)["b"]?.height == 480)
  }

  @Test(arguments: ["c", "extra"], [0.0, 12.0])
  func resizingUsesOnlyVisibleRowsAndTheirGaps(_ missing: String, gap: Double) throws {
    var desktop = Desktop()
    try connect(&desktop, rows: "a,b,c")
    try desktop.execute(["workspace.focus", "6"])
    for id in ["a", "b", missing] { open(id, in: &desktop, on: "side") }
    let before = desktop.frames(gap: gap, excluding: [missing])
    #expect(before["a"]?.height == (gap == 0 ? 600 : 582))
    try desktop.execute(["window.resize_step", "a", "down", "40"], frames: before, gap: gap)
    let after = desktop.frames(gap: gap, excluding: [missing])
    #expect(after["a"]?.height == (gap == 0 ? 640 : 622))
    #expect(after["b"]?.height == (gap == 0 ? 560 : 542))
  }
}
