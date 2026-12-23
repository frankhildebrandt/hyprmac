import Foundation
import Testing

@testable import HyprMacKit

extension WorkspaceAppTests {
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
