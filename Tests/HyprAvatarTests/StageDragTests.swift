import AppKit
import Testing

@testable import HyprAvatarApp

/// Without a title bar the stage itself is the handle. No window opens in this test.
@MainActor @Test func pressingAnywhereOnTheStageStartsToMoveTheWindow() throws {
  let stage = StageWebView(frame: CGRect(x: 0, y: 0, width: 400, height: 300))
  var drags = 0
  stage.drag = { _ in drags += 1 }
  let press = try #require(
    NSEvent.mouseEvent(
      with: .leftMouseDown, location: CGPoint(x: 200, y: 150), modifierFlags: [], timestamp: 0,
      windowNumber: 0, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
  let target = try #require(stage.hitTest(CGPoint(x: 200, y: 150)))
  target.mouseDown(with: press)
  #expect(drags == 1)
  #expect(target.acceptsFirstMouse(for: press))
}
