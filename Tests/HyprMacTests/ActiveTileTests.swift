import CoreGraphics
import Testing

@testable import HyprMacKit

@Test func activeTilesRequireBothATiledSlotAndAVisibleTarget() throws {
  var desktop = Desktop()
  desktop.connect(["main": CGRect(x: 0, y: 0, width: 1400, height: 900)])
  for id in ["docs", "floating", "hidden", "suspended", "other"] {
    desktop.add(id, on: "main")
  }
  try desktop.execute(["window.set_floating", "floating", "true"])
  try desktop.execute(["window.move", "other", "work"])
  desktop.hidden = ["hidden"]
  let frames = desktop.frames(gap: 8, excluding: ["suspended"])
  #expect(frames["floating"] != nil)
  #expect(desktop.activeTiles(in: frames) == ["docs"])
  try desktop.execute(["window.set_floating", "docs", "true"], frames: frames)
  #expect(desktop.activeTiles(in: frames).isEmpty)
}
