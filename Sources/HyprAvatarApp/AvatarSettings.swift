import Foundation
import HyprAvatarControl
import HyprConfig
import HyprIPC

package struct AvatarSettings: Equatable, Sendable {
  package private(set) var language: AppLanguage?
  package private(set) var light = "day"
  package private(set) var camera = CameraShot.full
  package private(set) var lights = LightTable()
  package private(set) var shortcuts = AppShortcuts()

  package init() {}

  /// The scene at launch and after a reset.
  package func start() throws -> StageState {
    try StageState(light: light, camera: camera, lights: lights)
  }

  package static func read(_ url: URL) throws -> Self {
    var settings = Self()
    guard FileManager.default.fileExists(atPath: url.path) else { return settings }
    var defined = Set<String>()
    for fields in try LuaReader.read(url, declarations: declarations) {
      switch (fields.first, fields.count) {
      case ("option", 3): try settings.setOption(fields[1], fields[2])
      case ("light", 3):
        guard defined.insert(fields[1]).inserted else {
          throw CommandError("Duplicate light " + fields[1])
        }
        try settings.lights.define(fields[1], scene: fields[2])
      case ("bind", _): try settings.shortcuts.bind(fields) { try AvatarCommand.validated($0) }
      default: throw CommandError("Invalid avatar declaration")
      }
    }
    _ = try settings.start()
    return settings
  }

  private mutating func setOption(_ name: String, _ value: String) throws {
    switch name {
    case "language": language = try AppLanguage(value)
    case "light": light = value
    case "camera":
      guard let shot = CameraShot(rawValue: value) else {
        throw CommandError("Unknown camera " + value)
      }
      camera = shot
    default: throw CommandError("Unknown option " + name)
    }
  }
}
