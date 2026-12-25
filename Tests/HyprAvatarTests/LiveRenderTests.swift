import AppKit
import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

/// Plays the part of BetterCam: it sends a red person again and again to whoever connects.
private final class FakeBetterCam: Sendable {
  let socket = URL(filePath: "/tmp/live-\(UUID().uuidString.prefix(8)).sock")
  /// Yields true for every connection and false when it ends.
  let viewers: AsyncStream<Bool>
  private let descriptor: Int32

  init() throws {
    let (viewers, continuation) = AsyncStream<Bool>.makeStream()
    self.viewers = viewers
    let descriptor = try LocalSocket.open(socket.path, listening: true)
    self.descriptor = descriptor
    listen(descriptor, 4)
    Thread.detachNewThread {
      while case let viewer = accept(descriptor, nil, nil), viewer >= 0 {
        LocalSocket.configure(viewer)
        continuation.yield(true)
        while Self.send(redPersonLive, to: viewer) { usleep(50_000) }
        close(viewer)
        continuation.yield(false)
      }
    }
  }

  private static func send(_ data: Data, to viewer: Int32) -> Bool {
    data.withUnsafeBytes { write(viewer, $0.baseAddress, $0.count) } == data.count
  }

  func stop() {
    shutdown(descriptor, SHUT_RDWR)
    close(descriptor)
    unlink(socket.path)
  }
}

@MainActor private struct LiveStage {
  let camera: FakeBetterCam
  let stage: StageView
  private let addons: [String: Addon]

  init() throws {
    let files = URL(filePath: try #require(stageFiles))
    let folder = StageFiles.bundledAddons(of: files).appending(path: "live")
    let manifest = try AddonFolder(folder, isBundled: true).manifest
    addons = [manifest.id: Addon(manifest: manifest, revision: 0)]
    camera = try FakeBetterCam()
    stage = StageView(files: files, camera: camera.socket)
  }

  func state(_ figure: String) throws -> StageState {
    var state = try StageState(light: "studio", camera: .auto, lights: LightTable())
    try state.apply(["avatar.use", figure], lights: LightTable(), addons: addons)
    return state
  }

  /// Red points in the middle of the picture, where the person is.
  func red() async throws -> Int {
    let data = try await stage.still([(state("live"), 0)], at: 20, width: 480, height: 320)
    #expect(stage.addonErrors.isEmpty)
    if let album = ProcessInfo.processInfo.environment["HYPRAVATAR_PICTURES"] {
      try data.write(to: URL(filePath: album).appending(path: "live.png"))
    }
    return try #require(NSBitmapImageRep(data: data)).count(x: 180..<300, y: 40..<200) {
      $0 > 0.6 && $1 < 0.35 && $2 < 0.35
    }
  }
}

@MainActor @Test(.enabled(if: stageFiles != nil), .timeLimit(.minutes(1)))
func thePersonAppearsLiveAndTheCameraEndsWithTheFigure() async throws {
  let live = try LiveStage()
  defer { live.camera.stop() }
  var viewers = live.camera.viewers.makeAsyncIterator()
  var answers: [Bool] = []
  live.stage.camera.changed = { answers.append($0) }
  live.stage.show(try live.state("live"))
  try await live.stage.waitUntilReady()
  #expect(await viewers.next() == true)
  #expect(await eventually { live.stage.camera.phase == .running })
  #expect(answers == [true])
  var red = 0
  for _ in 0..<40 where red == 0 {
    try await Task.sleep(for: .milliseconds(100))
    red = try await live.red()
  }
  #expect(red > 1000)
  live.stage.show(try live.state("axo"))
  #expect(live.stage.camera.phase == nil)
  #expect(await viewers.next() == false)
}

@MainActor @Test(.enabled(if: stageFiles != nil), .timeLimit(.minutes(1)))
func aClosedStageTurnsTheCameraOffUntilItOpensAgain() async throws {
  let live = try LiveStage()
  defer { live.camera.stop() }
  var viewers = live.camera.viewers.makeAsyncIterator()
  live.stage.show(try live.state("live"))
  try await live.stage.waitUntilReady()
  #expect(await viewers.next() == true)
  live.stage.isOpen = false
  #expect(await viewers.next() == false)
  live.stage.isOpen = true
  #expect(await viewers.next() == true)
}

@MainActor @Test(.enabled(if: stageFiles != nil), .timeLimit(.minutes(1)))
func aStageWithoutBetterCamTellsThatTheCameraIsMissing() async throws {
  let live = try LiveStage()
  live.camera.stop()
  var answers: [Bool] = []
  live.stage.camera.changed = { answers.append($0) }
  live.stage.show(try live.state("live"))
  try await live.stage.waitUntilReady()
  #expect(await eventually { !answers.isEmpty })
  #expect(answers == [false] && live.stage.camera.phase == .waiting)
}
