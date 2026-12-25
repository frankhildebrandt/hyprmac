import Foundation
import HyprAvatarControl
import HyprConfig
import HyprIPC

struct AvatarSettings: Equatable, Sendable {
  private(set) var language: AppLanguage?
  private(set) var light = "holodeck"
  /// An own choice wins over the light that a room brings along.
  private var chosenLight = false
  private(set) var camera = CameraShot.auto
  private var isSilent = false
  private var namedVoice: Voice?
  /// The first one without a figure belongs to all of them.
  private var voiceChoices: [String?: VoicePatch] = [:]
  /// Used instead of the keys in the keychain.
  private(set) var voiceKeys: [VoiceService: String] = [:]
  private(set) var lights = LightTable()
  private var cast: [String] = []
  private var props: [String] = []
  /// The projects that the stage can watch, in the order of the configuration.
  private(set) var watches: [WatchPlan] = []
  private(set) var shortcuts = AppShortcuts(allowsBareKeys: true)

  /// Without a choice a figure speaks the language of the app. Off means no voice for all of them.
  func voice(of figure: String? = nil) -> Voice? { isSilent ? nil : usualVoice(of: figure) }

  /// The voice of this configuration, even if it is turned off.
  func usualVoice(of figure: String? = nil) -> Voice {
    let system = Bundle.main.preferredLocalizations.first.flatMap(AppLanguage.init(rawValue:))
    let voice = namedVoice ?? Voice(speaking: language ?? system ?? .en)
    let shared = voiceChoices[nil]?.applied(to: voice) ?? voice
    return figure.flatMap { voiceChoices[$0] }?.applied(to: shared) ?? shared
  }

  /// The scene at the first launch and after a reset.
  func start(_ addons: [String: Addon] = [:]) throws -> StageState {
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

  /// The file can hold a key and everybody can read the messages, so they must not repeat anything from it.
  /// Lights go first, because an option may stand above the light that it chooses.
  static func read(_ url: URL, addons: [String: Addon] = [:]) throws -> Self {
    var settings = Self()
    guard FileManager.default.fileExists(atPath: url.path) else { return settings }
    var defined = Set<String>()
    let rows = try LuaReader.declarations(in: url, program: declarations)
    let lights = rows.filter { $0.fields[0] == "light" }
    for row in lights + rows.filter({ $0.fields[0] != "light" }) {
      try row.check {
        try settings.add($0, &defined)
        _ = try settings.start(addons)
      }
    }
    return settings
  }

  private mutating func add(_ fields: [String], _ defined: inout Set<String>) throws {
    switch (fields[0], fields.count) {
    case ("option", 3): try setOption(fields[1], fields[2])
    case ("light", 3):
      guard defined.insert(fields[1]).inserted else {
        throw CommandError("Two lights have the same name")
      }
      try lights.define(fields[1], scene: fields[2])
    case ("voice", 2):
      let patch = try VoicePatch(fields[1])
      guard voiceChoices.updateValue(patch, forKey: patch.figure) == nil else {
        throw CommandError("Duplicate voice")
      }
    case ("watch", 3):
      let plan = try WatchPlan(fields[1], fields[2])
      guard !watches.contains(where: { $0.name == plan.name }) else {
        throw CommandError("Two watches have the same name")
      }
      watches.append(plan)
    case ("prop", 2): props.append(fields[1])
    case ("bind", _):
      try shortcuts.bind(fields) {
        guard (try? AvatarCommand.validated($0)) != nil else {
          throw CommandError("Expected a command of HyprAvatar with valid values")
        }
      }
    default: throw CommandError("Invalid avatar declaration")
    }
  }

  private enum Option: String, CaseIterable {
    case language, light, avatar, room, design, camera, voice
    case cloudKey = "voice_key"
    case geminiKey = "gemini_key"
    case elevenLabsKey = "elevenlabs_key"
  }

  private mutating func setOption(_ name: String, _ value: String) throws {
    switch Option(rawValue: name) {
    case .language: language = try AppLanguage(value)
    case .light: (light, chosenLight) = (value, true)
    case .avatar, .room, .design: cast.append(value)
    case .camera:
      guard let shot = CameraShot(rawValue: value) else {
        let names = CameraShot.allCases.map(\.rawValue).joined(separator: ", ")
        throw CommandError("Expected camera as one of " + names)
      }
      camera = shot
    case .voice: (isSilent, namedVoice) = value == "off" ? (true, nil) : (false, try Voice(value))
    case .cloudKey: voiceKeys[.cloud] = try VoiceKeychain.validated(value)
    case .geminiKey: voiceKeys[.gemini] = try VoiceKeychain.validated(value)
    case .elevenLabsKey: voiceKeys[.elevenLabs] = try VoiceKeychain.validated(value)
    case nil:
      let names = Option.allCases.map(\.rawValue).joined(separator: ", ")
      throw CommandError("Unknown option. Expected one of " + names)
    }
  }
}
