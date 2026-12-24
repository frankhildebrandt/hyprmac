import Foundation
import Testing

@testable import HyprMacKit

extension WorkspaceAppTests {
  @Test func ordinaryDwindleSplitsStillStopAtOneTenth() throws {
    var desktop = Desktop()
    desktop.connect(["side": tall])
    for id in ["a", "b"] { open(id, in: &desktop, on: "side") }
    try desktop.execute(["window.resize_step", "a", "up", "550"], frames: desktop.frames(gap: 0))
    #expect(desktop.frames(gap: 0)["a"]?.height == 120)
  }

  @Test(arguments: ["5:a,95:b", "95:b,5:a"])
  func shrinkingASmallFixedRowSurvivesRestart(_ rows: String) throws {
    var desktop = Desktop()
    try connect(&desktop, rows: rows)
    try desktop.execute(["workspace.focus", "6"])
    for id in ["a", "b"] { open(id, in: &desktop) }
    let before = desktop.frames(gap: 0)
    #expect(before["a"]?.height == 60)
    try desktop.execute(["window.resize_step", "a", "up", "10"], frames: before)
    #expect(desktop.frames(gap: 0)["a"]?.height == 50)
    let data = try Snapshot(desktop: desktop, session: "boot", minimized: []).data()
    desktop = try Snapshot.read(data, session: "boot").desktop
    try connect(&desktop, rows: rows)
    #expect(desktop.frames(gap: 0)["a"]?.height == 50)
  }
}
