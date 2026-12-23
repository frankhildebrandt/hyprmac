import AppKit
import Foundation
import Testing

@testable import HyprAvatarApp

private let files = ProcessInfo.processInfo.environment["HYPRAVATAR_STAGE"]

/// Renders the built stage in WebKit without a window. Run through scripts/check-avatar-stage.sh.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func theBundledStageDrawsTheFigureInFrontOfTheBackdrop() async throws {
  let stage = StageView(files: URL(filePath: try #require(files)))
  let lights = LightTable()
  let day = try StageState(light: "day", camera: .full, lights: lights)
  stage.show(day)
  while stage.phase == .loading { try await Task.sleep(for: .milliseconds(20)) }
  #expect(stage.phase == .ready)

  func colors(_ state: StageState) async throws -> (corner: NSColor, center: NSColor) {
    let data = try await stage.still([(state, seconds: 0)], at: 9, width: 320, height: 400)
    let picture = try #require(NSBitmapImageRep(data: data))
    #expect(picture.pixelsWide == 320 && picture.pixelsHigh == 400)
    return (
      try #require(picture.colorAt(x: 4, y: 4)), try #require(picture.colorAt(x: 160, y: 200))
    )
  }
  let bright = try await colors(day)
  #expect(bright.corner.brightnessComponent > 0.98)
  #expect(bright.center.brightnessComponent < 0.8)

  var night = day
  try night.apply(["avatar.light", "night"], lights: lights)
  #expect(try await colors(night).corner.brightnessComponent < 0.2)
}

/// WebKit can reload the page at any time, also from its context menu.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func theSceneReturnsAfterThePageWasReloaded() async throws {
  let stage = StageView(files: URL(filePath: try #require(files)))
  stage.show(try StageState(light: "night", camera: .full, lights: LightTable()))
  func ready() async throws {
    while stage.phase == .loading { try await Task.sleep(for: .milliseconds(20)) }
  }
  try await ready()
  stage.view.reload()
  while stage.phase == .ready { try await Task.sleep(for: .milliseconds(5)) }
  try await ready()
  #expect(stage.phase == .ready)
  let isDrawing = try await stage.view.callAsyncJavaScript(
    "return avatar.running", contentWorld: .page)
  #expect(isDrawing as? Bool == true)
  try await Task.sleep(for: .seconds(2.6))
  let picture = try #require(NSBitmapImageRep(data: try await stage.picture()))
  #expect(try #require(picture.colorAt(x: 4, y: 4)).brightnessComponent < 0.2)
}
