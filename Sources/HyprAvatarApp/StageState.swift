import Foundation
import HyprAvatarControl
import HyprIPC

/// Everything the stage shows. The page always receives the whole state and only draws it.
package struct StageState: Codable, Equatable, Sendable {
  package struct Cue: Codable, Equatable, Sendable {
    package let name: Gesture
    /// A new number plays the same gesture again.
    package let serial: Int
  }

  package struct Presenter: Codable, Equatable, Sendable {
    package var x = 0.0
    package var z = 0.0
    package var yaw = 0.0
    package var gesture: Cue?
    package init() {}
  }

  package private(set) var room: Room
  package private(set) var avatar = Presenter()
  package private(set) var camera: CameraShot
  /// The named light, as long as no single scene change has altered it.
  package private(set) var light: String?

  package init(light: String, camera: CameraShot, lights: LightTable) throws {
    room = try lights.room(light)
    self.light = light
    self.camera = camera
  }

  /// Apply one validated command. An error leaves the state unchanged.
  package mutating func apply(_ args: [String], lights: LightTable) throws {
    let command = try AvatarCommand.validated(args)
    switch command {
    case .setScene:
      room = try ScenePatch(args[1]).applied(to: room)
      light = nil
    case .light:
      room = try lights.room(args[1])
      light = args[1]
    case .gesture:
      guard let name = Gesture(rawValue: args[1]) else { return }
      avatar.gesture = Cue(name: name, serial: (avatar.gesture?.serial ?? 0) + 1)
    case .move:
      guard let x = Double(args[1]), let z = Double(args[2]) else { return }
      (avatar.x, avatar.z) = (x, z)
    case .turn: avatar.yaw = Double(args[1]) ?? avatar.yaw
    case .camera: camera = CameraShot(rawValue: args[1]) ?? camera
    case .status, .resetScene, .activate, .reload, .quit: break
    }
  }

  package func message() throws -> Message {
    try Wire.decode(String(decoding: JSONEncoder().encode(self), as: UTF8.self))
  }
}
