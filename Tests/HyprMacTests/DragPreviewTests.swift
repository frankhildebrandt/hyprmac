import CoreGraphics
import Foundation
import Testing

@testable import HyprMacKit

@Test func hoveringTheCenterOrAnEdgePredictsExactlyTheDropWithoutMovingWindows() throws {
  let d = tiledPair()
  let initial = d.frames(gap: 8)
  let a = try #require(initial["a"])
  let b = try #require(initial["b"])
  let drag = WindowDrag(id: "a", start: a)
  for point in [CGPoint(x: b.midX, y: b.midY), CGPoint(x: b.midX, y: b.minY + 12)] {
    let motion = a.offsetBy(dx: b.midX - a.midX, dy: 80)
    let preview = try #require(
      d.projection(of: drag, frame: motion, at: point, targets: initial, gap: 8))
    #expect(preview.kind == .drop)
    #expect(d.frames(gap: 8) == initial)
    var committed = d
    try committed.drop("a", at: point, frames: initial, observedFrame: motion)
    #expect(preview.changes == committed.frames(gap: 8))
  }
}

private func tiledPair() -> Desktop {
  var d = Desktop()
  d.connect(["main": CGRect(x: 0, y: 30, width: 1600, height: 1000)])
  d.add("a", on: "main")
  d.add("b", on: "main")
  return d
}

@Test func feedbackCanBeSwitchedOffByLuaAndTheCommandAPI() throws {
  var settings = Settings()
  #expect(settings.dragPreview)
  let config = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: config) }
  try "option('drag_preview',false)".write(to: config, atomically: true, encoding: .utf8)
  try settings.reload(config)
  #expect(!settings.dragPreview)
  #expect(try Command.parse(["desktop.preview", "true"]).tool == "desktop_preview")
  #expect(throws: CommandError.self) { try Command.parse(["desktop.preview", "force"]) }
}
