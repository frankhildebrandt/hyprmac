import CoreGraphics
import Testing

@testable import HyprMacKit

@Test func hidingAnAppGivesItsTileToTheNeighborUntilItReturns() {
  let screen = CGRect(x: 0, y: 0, width: 1200, height: 900)
  var desktop = Desktop()
  desktop.connect(["main": screen])
  desktop.add("11-251-1", on: "main")
  desktop.add("22-121-2", on: "main")
  let original = desktop.frames(gap: 8)
  desktop.setHiddenApplications([11])
  #expect(desktop.frames(gap: 8) == ["22-121-2": screen.insetBy(dx: 8, dy: 8)])
  desktop.setHiddenApplications([])
  #expect(desktop.frames(gap: 8) == original)
}

@Test func keyboardFocusNeverRevealsAnAppHiddenInMacOS() throws {
  var d = Desktop()
  d.connect(["main": CGRect(x: 0, y: 0, width: 1200, height: 900)])
  d.add("11-251-1", on: "main")
  d.add("22-121-2", on: "main")
  d.setHiddenApplications([11])
  try d.execute(["window.focus", "next"])
  #expect(d.current.focus == "22-121-2")
  #expect(throws: CommandError.self) { try d.execute(["window.focus", "11-251-1"]) }
}
