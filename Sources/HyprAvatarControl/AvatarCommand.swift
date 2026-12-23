import Foundation
import HyprIPC

package enum Gesture: String, CaseIterable, Codable, Sendable {
  case wave, nod, shake, present, think, cheer, bow
}

package enum CameraShot: String, CaseIterable, Codable, Sendable {
  case full, half, close, wide, side
}

/// Everything that HyprAvatar can do. The command line, MCP, Lua and the menu share this list.
package enum AvatarCommand: String, CaseIterable, Sendable {
  case status = "avatar.status"
  case setScene = "avatar.scene.set"
  case resetScene = "avatar.scene.reset"
  case light = "avatar.light"
  case gesture = "avatar.gesture"
  case move = "avatar.move"
  case turn = "avatar.turn"
  case camera = "avatar.camera"
  case activate = "avatar.activate"
  case reload = "avatar.reload"
  case quit = "avatar.quit"

  package static let actions = allCases.map(\.action)

  package var action: Action {
    Action(rawValue, fields.map(\.name), summary, schemas: Dictionary(uniqueKeysWithValues: fields))
  }

  private var fields: [(name: String, schema: String)] {
    switch self {
    case .setScene: [("scene", Self.json(ScenePatch.schema))]
    case .light: [("light", Self.json(["type": "string", "pattern": ScenePatch.idPattern]))]
    case .gesture: [("gesture", Self.choice(Gesture.allCases.map(\.rawValue)))]
    case .move: [("x", Self.number(Floor.x)), ("z", Self.number(Floor.z))]
    case .turn: [("yaw", Self.number(-360...360))]
    case .camera: [("shot", Self.choice(CameraShot.allCases.map(\.rawValue)))]
    case .status, .resetScene, .activate, .reload, .quit: []
    }
  }

  private var summary: String {
    switch self {
    case .status: "Read the scene, the figure, the camera, available lights and errors"
    case .setScene: "Change ambient light, backdrop and spotlights in one step"
    case .resetScene: "Return to the configured light, position and camera"
    case .light: "Replace the light by a named mood. avatar.status lists the available names."
    case .gesture: "Play a gesture once"
    case .move: "Walk to a mark in metres, +x right and +z towards the audience"
    case .turn: "Turn the figure in degrees. 0 faces the audience, 90 faces right."
    case .camera: "Choose a framing around the figure"
    case .activate: "Show the stage window and bring HyprAvatar to the front"
    case .reload: "Reload the personal HyprAvatar Lua configuration"
    case .quit: "Quit HyprAvatar"
    }
  }

  @discardableResult
  package static func validated(_ args: [String]) throws -> Self {
    guard let command = args.first.flatMap(Self.init(rawValue:)),
      args.count == command.fields.count + 1
    else { throw CommandError("Unknown command or invalid arguments") }
    try command.validate(Array(args.dropFirst()))
    return command
  }

  /// Changes to existing spots can only be checked by the app, which knows the current scene.
  private func validate(_ values: [String]) throws {
    switch self {
    case .setScene: _ = try ScenePatch(values[0])
    case .light:
      guard ScenePatch.matches(values[0], ScenePatch.idPattern) else {
        throw CommandError("Invalid light name")
      }
    case .gesture:
      guard Gesture(rawValue: values[0]) != nil else { throw CommandError("Unknown gesture") }
    case .camera:
      guard CameraShot(rawValue: values[0]) != nil else { throw CommandError("Unknown camera") }
    case .move:
      try Self.check(values[0], Floor.x)
      try Self.check(values[1], Floor.z)
    case .turn: try Self.check(values[0], -360...360)
    case .status, .resetScene, .activate, .reload, .quit: break
    }
  }

  private static func check(_ value: String, _ range: ClosedRange<Double>) throws {
    guard let number = Double(value), range.contains(number) else {
      throw CommandError("Expected a number from \(range.lowerBound) to \(range.upperBound)")
    }
  }

  private static func number(_ range: ClosedRange<Double>) -> String {
    json(["type": "number", "minimum": range.lowerBound, "maximum": range.upperBound])
  }

  private static func choice(_ values: [String]) -> String {
    json(["type": "string", "enum": values])
  }

  private static func json(_ schema: Message) -> String {
    (try? Wire.encode(schema)) ?? "{}"
  }
}
