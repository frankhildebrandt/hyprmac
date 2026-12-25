import Foundation
import HyprAvatarControl

@testable import HyprAvatarApp

struct WheelShow {
  static let folder = URL(filePath: #filePath).deletingLastPathComponent()
    .appending(path: "../../Examples/avatar-addons/lucky-wheel").standardized
  static let place = ["avatar.prop.set", #"{"id":"lunch","addon":"lucky-wheel"}"#]

  let lights = LightTable()
  let addons: [String: Addon]
  var stage: StageState

  static func manifest() throws -> String {
    try String(contentsOf: folder.appending(path: "addon.json"), encoding: .utf8)
  }

  static func addon() throws -> Addon {
    Addon(manifest: try AddonManifest(manifest()), revision: 1)
  }

  init() throws {
    addons = ["lucky-wheel": try Self.addon()]
    stage = try StageState(light: "day", camera: .auto, lights: lights)
    try stage.apply(Self.place, lights: lights, addons: addons)
  }

  @MainActor func director(_ clock: FilmClock) throws -> Director {
    Director(
      stage, clock: clock, voice: try spokenVoice(), equipment: { (lights, addons, { _ in nil }) },
      present: { _ in }, play: { _ in })
  }
}
