import AppKit
import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

/// The figure of a recording on the built stage without a window. Run through scripts/check-avatar-stage.sh.
@MainActor struct TakeStage {
  let stage: StageView
  private let fixture: RuntimeFixture
  private let id: String

  init(_ movie: Data, mask: @escaping PersonMask) async throws {
    fixture = try RuntimeFixture(mask: mask)
    try fixture.runtime.start()
    id = try #require(
      try await fixture.importTake(["file": fixture.file("talk.mov", movie)])["addon"] as? String)
    try #require(fixture.take?["error"] == nil)
    stage = StageView(
      files: URL(filePath: try #require(stageFiles)), addons: fixture.environment.addons)
  }

  /// The stage after these calls of the functions of the figure.
  func state(_ calls: [String]...) throws -> StageState {
    try fixture.runtime.execute(["avatar.scene.reset"])
    try fixture.runtime.execute(["avatar.use", id])
    for call in calls { try fixture.runtime.execute(["avatar.addon.call", id] + call) }
    return try #require(fixture.shown.last)
  }

  func picture(
    _ states: [(StageState, seconds: Double)], at seconds: Double, width: Int = 480,
    height: Int = 320
  ) async throws -> Data {
    if let last = states.last { stage.show(last.0) }
    try await stage.waitUntilReady()
    let data = try await stage.still(states, at: seconds, width: width, height: height)
    #expect(stage.addonErrors.isEmpty)
    return data
  }

  var folder: URL { fixture.environment.addons.appending(path: id) }

  func close() { fixture.close() }
}

extension Data {
  /// Points in the middle of the picture, where the person is.
  fileprivate func points(where fits: (CGFloat, CGFloat, CGFloat) -> Bool) throws -> Int {
    try #require(NSBitmapImageRep(data: self)).count(x: 180..<300, y: 40..<200, where: fits)
  }

  fileprivate var red: Int { get throws { try points { $0 > 0.6 && $1 < 0.35 && $2 < 0.35 } } }
  fileprivate var blue: Int { get throws { try points { $2 > 0.6 && $0 < 0.35 && $1 < 0.35 } } }
}

/// The recording is red for a second and then blue.
@MainActor @Test(.enabled(if: stageFiles != nil), .timeLimit(.minutes(1)))
func aRecordingWaitsPlaysAndStaysAtItsEnd() async throws {
  let take = try await TakeStage(redThenBlue, mask: person(in: bust))
  defer { take.close() }
  let waiting = try take.state()
  let playing = try take.state(["play", "{}"])
  let states = [(waiting, seconds: 0.0), (playing, seconds: 20)]
  let before = try await take.picture([states[0]], at: 15)
  #expect(try before.red > 1000 && before.blue == 0)
  #expect(try await take.picture(states, at: 20.5).red > 1000)
  let later = try await take.picture(states, at: 21.5)
  #expect(try later.blue > 1000 && later.red == 0)
  #expect(try await take.picture(states, at: 40).blue > 1000)
}

@MainActor @Test(.enabled(if: stageFiles != nil), .timeLimit(.minutes(1)))
func theHologramReplacesTheNaturalColours() async throws {
  let take = try await TakeStage(redThenBlue, mask: person(in: bust))
  defer { take.close() }
  let natural = try await take.picture([(take.state(), seconds: 0)], at: 15)
  let hologram = try await take.picture(
    [(take.state(["look", #"{"style":"hologram"}"#]), seconds: 0)], at: 15)
  #expect(try natural.red > 1000 && hologram.red == 0)
}
