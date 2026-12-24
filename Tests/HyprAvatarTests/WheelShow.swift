import Foundation
import HyprAvatarControl
import HyprIPC

@testable import HyprAvatarApp

struct WheelShow {
  static let folder = URL(filePath: #filePath).deletingLastPathComponent()
    .appending(path: "../../Examples/avatar-addons/lucky-wheel").standardized
  static let place = ["avatar.prop.set", #"{"id":"lunch","addon":"lucky-wheel"}"#]

  let lights = LightTable()
  let addons: [String: Addon]
  var stage: StageState

  init() throws {
    let url = Self.folder.appending(path: "addon.json")
    let manifest = try AddonManifest(String(contentsOf: url, encoding: .utf8))
    addons = [manifest.id: Addon(manifest: manifest, revision: 1)]
    stage = try StageState(light: "day", camera: .auto, lights: lights)
    try stage.apply(Self.place, lights: lights, addons: addons)
  }

  @MainActor func director(_ clock: FilmClock) throws -> Director {
    Director(
      stage, clock: clock, voice: try spokenVoice(), equipment: { (lights, addons) },
      present: { _ in }, play: { _ in })
  }
}
