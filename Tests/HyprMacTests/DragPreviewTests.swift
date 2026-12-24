import CoreGraphics
import Foundation
import Testing

@testable import HyprMacKit

@Test func hoveringTheCenterOrAnEdgePredictsExactlyTheDropWithoutMovingWindows() throws {
  let d = Desktop.tiled(["a", "b"], width: 1600)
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

@Test func feedbackCanBeSwitchedOffByLuaAndTheCommandAPI() throws {
  #expect(Settings().dragPreview)
  #expect(try !Settings.load("option('drag_preview',false)").dragPreview)
  #expect(try Command.parse(["desktop.preview", "true"]).tool == "desktop_preview")
  #expect(throws: CommandError.self) { try Command.parse(["desktop.preview", "force"]) }
}
