import AppKit
import Foundation
import HyprAvatarControl
import Testing

@testable import HyprAvatarApp

private func line(yaw: Double) -> Data {
  Data(#"{"yaw":\#(yaw),"pitch":0,"roll":0,"closed":0,"smile":0}"#.utf8 + [UInt8(ascii: "\n")])
}

@MainActor private func mirroring() throws -> StageState {
  var state = try StageState(light: "day", camera: .close, lights: LightTable())
  state.mirror = true
  return state
}

@MainActor private func openStage(_ betterCam: FakeBetterCam) throws -> StageView {
  StageView(files: URL(filePath: try #require(stageFiles)), betterCam: betterCam.folder)
}

/// The middle of the dark mouth, from 0 at the left edge to 1 at the right one.
@MainActor private func mouth(of yaw: Double) async throws -> Double {
  let camera = try FakeBetterCam("face.sock", sends: line(yaw: yaw))
  defer { camera.stop() }
  let stage = try openStage(camera)
  stage.view.frame = CGRect(x: 0, y: 0, width: 480, height: 480)
  stage.show(try mirroring())
  try await stage.waitUntilReady()
  #expect(await eventually { stage.face.phase == .running })
  try await Task.sleep(for: .seconds(1))
  let data = try await stage.picture()
  if let album = ProcessInfo.processInfo.environment["HYPRAVATAR_PICTURES"] {
    try data.write(to: URL(filePath: album).appending(path: "mirror\(Int(yaw)).png"))
  }
  let picture = try #require(NSBitmapImageRep(data: data))
  var places: [Double] = []
  for x in stride(from: 0.2, to: 0.8, by: 0.005) {
    for y in stride(from: 0.4, to: 0.9, by: 0.005) {
      let colour = try #require(
        picture.colorAt(
          x: Int(x * Double(picture.pixelsWide)), y: Int(y * Double(picture.pixelsHigh))))
      if colour.redComponent < 0.45 && colour.redComponent > 2 * colour.greenComponent {
        places.append(x)
      }
    }
  }
  try #require(!places.isEmpty)
  return places.reduce(0, +) / Double(places.count)
}

/// Whoever turns to their own left sees the figure turn to the left of the screen.
@MainActor @Test(.enabled(if: stageFiles != nil), .timeLimit(.minutes(1)))
func theFigureTurnsItsHeadLikeAMirror() async throws {
  let (left, right) = (try await mouth(of: 30), try await mouth(of: -30))
  #expect(left + 0.05 < right, "\(left) \(right)")
}

@MainActor @Test(.enabled(if: stageFiles != nil), .timeLimit(.minutes(1)))
func theCameraIsOnOnlyWhileTheFigureMirrorsSomebodyWhoCanSeeIt() async throws {
  let camera = try FakeBetterCam("face.sock", sends: line(yaw: 0))
  defer { camera.stop() }
  var viewers = camera.viewers.makeAsyncIterator()
  let stage = try openStage(camera)
  var state = try mirroring()
  stage.show(state)
  try await stage.waitUntilReady()
  #expect(await viewers.next() == true)
  stage.isOpen = false
  #expect(await viewers.next() == false)
  stage.isOpen = true
  #expect(await viewers.next() == true)
  state.mirror = nil
  stage.show(state)
  #expect(stage.face.phase == nil)
  #expect(await viewers.next() == false)
}
