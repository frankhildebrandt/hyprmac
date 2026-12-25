import AppKit
import Foundation
import HyprAvatarControl
import Testing

@testable import HyprAvatarApp

/// Where to keep the pictures for a review. Without it nothing is saved.
private let album = ProcessInfo.processInfo.environment["HYPRAVATAR_PICTURES"].map {
  URL(filePath: $0)
}
private let open = #"{"entries":"1 Colour\n2 Room\n3 Date\n4 Catering"}"#

/// The prop of the app on the built stage without a window.
@MainActor private struct Projector {
  let stage: StageView
  let addons: [String: Addon]

  init() throws {
    let files = URL(filePath: try #require(stageFiles))
    let folder = StageFiles.bundledAddons(of: files).appending(path: "open-points")
    let manifest = try AddonFolder(folder, isBundled: true).manifest
    addons = [manifest.id: Addon(manifest: manifest, revision: 0)]
    stage = StageView(files: files)
  }

  func state(_ light: String, showing entries: String...) throws -> StageState {
    var state = try StageState(light: light, camera: .auto, lights: LightTable())
    let calls = entries.map { ["avatar.prop.call", "open-points", "show", $0] }
    for args in [["avatar.prop.set", #"{"id":"open-points","x":1.25}"#]] + calls {
      try state.apply(args, lights: LightTable(), addons: addons)
    }
    return state
  }

  func picture(_ name: String, _ states: [(StageState, seconds: Double)], at seconds: Double)
    async throws -> NSBitmapImageRep
  {
    if let last = states.last { stage.show(last.0) }
    try await stage.waitUntilReady()
    let data = try await stage.still(states, at: seconds, width: 1280, height: 800)
    #expect(stage.addonErrors.isEmpty)
    if let album {
      try FileManager.default.createDirectory(at: album, withIntermediateDirectories: true)
      try data.write(to: album.appending(path: name + ".png"))
    }
    return try #require(NSBitmapImageRep(data: data))
  }
}

extension NSBitmapImageRep {
  /// Points of the light letters and of the dark halo that sets them off.
  fileprivate var contrast: (letters: Int, halo: Int) {
    (
      count(x: 640..<1280, step: 2) { min($0, $1, $2) > 0.93 },
      count(x: 640..<1280, step: 2) { max($0, $1, $2) < 0.3 }
    )
  }

  fileprivate var green: Int { count(step: 2) { $1 > 0.85 && $0 < 0.6 && $2 < 0.75 } }
}

@MainActor @Test(.enabled(if: stageFiles != nil), .timeLimit(.minutes(1)))
func openPointsAreLegibleInEveryBuiltInLight() async throws {
  let projector = try Projector()
  for (index, light) in LightTable.builtIn.enumerated() {
    let start = Double(index * 100)
    let state = try projector.state(light, showing: open)
    let (letters, halo) = try await projector.picture(light, [(state, start)], at: start + 50)
      .contrast
    #expect(letters > 300 && halo > 300, "\(light): \(letters) and \(halo)")
  }
}

@MainActor @Test(.enabled(if: stageFiles != nil), .timeLimit(.minutes(1)))
func aDecidedPointTurnsGreenAndIsGoneAfterwards() async throws {
  let projector = try Projector()
  let before = try projector.state("holodeck", showing: open)
  let after = try projector.state(
    "holodeck", showing: open, #"{"entries":"1 Colour\n2 ✓ Room\n3 Date\n4 Catering"}"#)
  let calls = [(before, seconds: 0.0), (after, seconds: 50)]
  let green = try await projector.picture("decided", calls, at: 50.8).green
  #expect(green > 200)
  _ = try await projector.picture("dissolving", calls, at: 51.75)
  #expect(try await projector.picture("afterwards", calls, at: 60).green < green / 10)
  _ = try await projector.picture("empty", [(projector.state("holodeck"), 100)], at: 150)
}

@MainActor @Test(.enabled(if: stageFiles != nil), .timeLimit(.minutes(1)))
func openPointsStandBesideADisplay() async throws {
  let projector = try Projector()
  var state = try projector.state("holodeck", showing: open)
  let card =
    #"{"side":"left","card":{"title":"Summer party","items":["Invitations are out","Music is booked","Four points are open"]}}"#
  state.show(try DisplayPatch(card).applied(to: nil, sources: [], side: .left))
  _ = try await projector.picture("display", [(state, 0)], at: 50)
}

/// Two digits, long keywords and more points than lines.
@MainActor @Test(.enabled(if: stageFiles != nil), .timeLimit(.minutes(1)))
func aFullColumnDrawsWithoutErrors() async throws {
  let projector = try Projector()
  let long =
    #"{"entries":"1 Colour scheme\n2 Meeting room\n8 Date\n10 Photographer\n11 Invitation cards for all\n12 Music\n13 Cake"}"#
  _ = try await projector.picture("full", [(projector.state("day", showing: long), 100)], at: 150)
}
