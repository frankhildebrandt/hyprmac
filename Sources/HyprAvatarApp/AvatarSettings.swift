import Foundation
import HyprAvatarControl
import HyprConfig
import HyprIPC

package struct AvatarSettings: Equatable, Sendable {
  package private(set) var language: AppLanguage?
  package private(set) var light = "holodeck"
  /// An own choice wins over the light that a room brings along.
  private var chosenLight = false
  package private(set) var camera = CameraShot.auto
  private var isSilent = false
  private var namedVoice: Voice?
  private var voiceChoice: VoicePatch?
  /// Used instead of the keys in the keychain.
  package private(set) var voiceKeys: [VoiceService: String] = [:]
  package private(set) var lights = LightTable()
  private var cast: [String] = []
  private var props: [String] = []
  /// The projects that the stage can watch, in the order of the configuration.
  package private(set) var watches: [WatchPlan] = []
  package private(set) var shortcuts = AppShortcuts(allowsBareKeys: true)

  package init() {}

  /// Without a choice the figure speaks the language of the app. Off means no voice.
  package var voice: Voice? { isSilent ? nil : usualVoice }

  /// The voice of this configuration, even if it is turned off.
  var usualVoice: Voice {
    let system = Bundle.main.preferredLocalizations.first.flatMap(AppLanguage.init(rawValue:))
    let voice = namedVoice ?? Voice(speaking: language ?? system ?? .en)
    return voiceChoice?.applied(to: voice) ?? voice
  }

  /// The scene at the first launch and after a reset.
  package func start(_ addons: [String: Addon] = [:]) throws -> StageState {
    var state = try StageState(light: light, camera: camera, lights: lights)
    let commands =
      cast.map { [AvatarCommand.use.rawValue, $0] }
      + props.map { [AvatarCommand.setProp.rawValue, $0] }
    for args in commands { try state.apply(args, lights: lights, addons: addons) }
    if state.light == nil && chosenLight {
      try state.apply([AvatarCommand.light.rawValue, light], lights: lights)
    }
    return state
  }

  package static func read(_ url: URL, addons: [String: Addon] = [:]) throws -> Self {
    var settings = Self()
    guard FileManager.default.fileExists(atPath: url.path) else { return settings }
    var defined = Set<String>()
    for fields in try declared(in: url) {
      switch (fields.first, fields.count) {
      case ("option", 3): try settings.setOption(fields[1], fields[2])
      case ("light", 3):
        guard defined.insert(fields[1]).inserted else {
          throw CommandError("Duplicate light " + fields[1])
        }
        try settings.lights.define(fields[1], scene: fields[2])
      case ("voice", 2):
        guard settings.voiceChoice == nil else { throw CommandError("Duplicate voice") }
        settings.voiceChoice = try VoicePatch(fields[1])
      case ("watch", 3):
        let plan = try WatchPlan(fields[1], fields[2])
        guard !settings.watches.contains(where: { $0.name == plan.name }) else {
          throw CommandError("Two watches have the same name")
        }
        settings.watches.append(plan)
      case ("prop", 2): settings.props.append(fields[1])
      case ("bind", _): try settings.shortcuts.bind(fields) { try AvatarCommand.validated($0) }
      default: throw CommandError("Invalid avatar declaration")
      }
    }
    _ = try settings.start(addons)
    return settings
  }

  /// Lua repeats the faulty text after near. Everybody can read the error, so it must not hold the key, which may
  /// also stand there as a name.
  private static func declared(in url: URL) throws -> [[String]] {
    do { return try LuaReader.read(url, declarations: declarations) } catch let error
      as CommandError
    { throw CommandError(error.message.replacing(/(?s) near .*|AIza[\w\-]+/, with: "…")) }
  }

  private mutating func setOption(_ name: String, _ value: String) throws {
    switch name {
    case "language": language = try AppLanguage(value)
    case "light": (light, chosenLight) = (value, true)
    case "avatar", "room", "design": cast.append(value)
    case "camera":
      guard let shot = CameraShot(rawValue: value) else {
        throw CommandError("Unknown camera " + value)
      }
      camera = shot
    case "voice": (isSilent, namedVoice) = value == "off" ? (true, nil) : (false, try Voice(value))
    case "voice_key": voiceKeys[.cloud] = try VoiceKeychain.validated(value)
    case "gemini_key": voiceKeys[.gemini] = try VoiceKeychain.validated(value)
    default: throw CommandError("Unknown option " + name)
    }
  }
}
