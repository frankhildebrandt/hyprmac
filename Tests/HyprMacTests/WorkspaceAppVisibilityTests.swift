import Foundation
import Testing

@testable import HyprMacKit

extension WorkspaceAppTests {
  @Test(arguments: [true, false])
  func temporarilyMissingTilesKeepTheirClaimUntilTheyReallyClose(_ hidden: Bool) throws {
    var desktop = Desktop()
    try connect(&desktop)
    try desktop.execute(["workspace.focus", "6"])
    open("a", in: &desktop)
    open("b", in: &desktop)
    open("extra", in: &desktop, bundle: "a", on: "side")
    let before = desktop.frames(gap: 0)
    if hidden { desktop.hidden = ["a"] }
    let frames = desktop.frames(gap: 0, excluding: hidden ? [] : ["a"])
    #expect(frames["a"] == nil)
    #expect(frames["b"] == CGRect(x: 1200, y: 0, width: 800, height: 600))
    #expect(frames["extra"] == CGRect(x: 1200, y: 600, width: 800, height: 600))
    #expect(desktop.activeTiles(in: frames) == ["b", "extra"])
    desktop.hidden = []
    #expect(desktop.frames(gap: 0) == before)
    desktop.current.remove("a")
    #expect(desktop.frames(gap: 0)["extra"] == CGRect(x: 1200, y: 0, width: 800, height: 600))
  }
}
