import Foundation
import HyprIPC

package enum Gesture: String, CaseIterable, Codable, Sendable {
  case wave, nod, shake, present, think, cheer, bow, welcome, clap, shrug, surprise
}

/// Stays until another one follows. neutral is the usual face.
package enum Mood: String, CaseIterable, Codable, Sendable {
  case neutral, happy, curious, serious, sad, sleepy
}

/// Plays once on the whole stage.
package enum Effect: String, CaseIterable, Codable, Sendable {
  case confetti, fireworks, sparkle, pulse, spotlight, beam, snow
}

/// How a command changes something that is either on or off.
package enum SwitchMode: String, CaseIterable, Sendable {
  case on, off, toggle

  package func applied(to isOn: Bool) -> Bool { self == .toggle ? !isOn : self == .on }
}

package enum CameraShot: String, CaseIterable, Codable, Sendable {
  /// auto follows the size of the figure and of every prop on the stage.
  case auto, full, half, close, wide, side
}

/// Everything that HyprAvatar can do. The command line, MCP, Lua and the menu share this list.
package enum AvatarCommand: String, CaseIterable, Sendable {
  case status = "avatar.status"
  case setScene = "avatar.scene.set"
  case resetScene = "avatar.scene.reset"
  case light = "avatar.light"
  case gesture = "avatar.gesture"
  case mood = "avatar.mood"
  case say = "avatar.say"
  case silence = "avatar.silence"
  case microphone = "avatar.microphone"
  case mirror = "avatar.mirror"
  case listVoices = "avatar.voice.list"
  case setVoice = "avatar.voice.set"
  case createVoice = "avatar.voice.create"
  case askForVoiceKey = "avatar.voice.key"
  case connectVoices = "avatar.voice.connect"
  case effect = "avatar.effect"
  case move = "avatar.move"
  case turn = "avatar.turn"
  case camera = "avatar.camera"
  case setPhoto = "avatar.photo.set"
  case removePhoto = "avatar.photo.remove"
  case setDisplay = "avatar.display.set"
  case removeDisplay = "avatar.display.remove"
  case openDeck = "avatar.deck.open"
  case goDeck = "avatar.deck.go"
  case closeDeck = "avatar.deck.close"
  case exportFilm = "avatar.film.export"
  case cancelFilm = "avatar.film.cancel"
  case setNotice = "avatar.notice.set"
  case removeNotice = "avatar.notice.remove"
  case watch = "avatar.watch"
  case recap = "avatar.recap"
  case use = "avatar.use"
  case listProps = "avatar.prop.list"
  case setProp = "avatar.prop.set"
  case removeProp = "avatar.prop.remove"
  case callProp = "avatar.prop.call"
  case listAddons = "avatar.addon.list"
  case installAddon = "avatar.addon.install"
  case removeAddon = "avatar.addon.remove"
  case callAddon = "avatar.addon.call"
  case importTake = "avatar.take.import"
  case readTake = "avatar.take.transcript"
  case picture = "avatar.picture"
  case activate = "avatar.activate"
  case console = "avatar.console"
  case reload = "avatar.reload"
  case quit = "avatar.quit"

  package static let actions = allCases.map(\.action)

  package var action: Action {
    Action(
      rawValue, fields.map(\.name), summary,
      schemas: Dictionary(uniqueKeysWithValues: fields.map { ($0.name, $0.json) }))
  }

  /// Changes to existing spots can only be checked by the app, which knows the current scene.
  private var fields: [CommandField] {
    switch self {
    case .setScene: [CommandField("scene", ScenePatch.schema) { _ = try ScenePatch($0) }]
    case .setPhoto: [CommandField("photo", PhotoPatch.schema) { _ = try PhotoPatch($0) }]
    case .setDisplay: [CommandField("display", DisplayPatch.schema) { _ = try DisplayPatch($0) }]
    case .openDeck: [CommandField("deck", DeckPlan.schema) { _ = try DeckPlan($0) }]
    case .exportFilm: [CommandField("film", FilmPlan.schema) { _ = try FilmPlan($0) }]
    case .setNotice: [CommandField("notice", NoticePatch.schema) { _ = try NoticePatch($0) }]
    case .setVoice: [CommandField("voice", VoicePatch.schema) { _ = try VoicePatch($0) }]
    case .createVoice: [CommandField("voice", VoicePlan.schema) { _ = try VoicePlan($0) }]
    case .connectVoices: [.choice("service", of: VoiceService.self)]
    case .setProp: [CommandField("prop", PropPatch.schema) { _ = try PropPatch($0) }]
    case .importTake: [CommandField("take", TakePlan.schema) { _ = try TakePlan($0) }]
    case .goDeck: [.slide]
    case .say: [.words]
    case .installAddon: [.folder]
    case .removeAddon: [.removableAddon]
    case .removeNotice: [.name("notice", ScenePatch.idPattern)]
    case .light: [.name("light", ScenePatch.idPattern)]
    case .watch: [.name("project", ScenePatch.idPattern)]
    case .use, .readTake: [.name("addon", AddonManifest.idPattern)]
    case .removeProp: [.name("prop", ScenePatch.idPattern)]
    case .callProp: [.name("prop", ScenePatch.idPattern), .function, .values]
    case .callAddon: [.name("addon", AddonManifest.idPattern), .function, .values]
    case .gesture: [.choice("gesture", of: Gesture.self)]
    case .mood: [.choice("mood", of: Mood.self)]
    case .effect: [.choice("effect", of: Effect.self)]
    case .camera: [.choice("shot", of: CameraShot.self)]
    case .microphone, .mirror, .console: [.choice("mode", of: SwitchMode.self)]
    case .move: [.number("x", in: Floor.x), .number("z", in: Floor.z)]
    case .turn: [.number("yaw", in: -360...360)]
    case .status, .silence, .listVoices, .askForVoiceKey, .resetScene, .removePhoto, .removeDisplay,
      .closeDeck, .recap, .cancelFilm, .listProps, .listAddons, .picture, .activate, .reload, .quit:
      []
    }
  }

  /// The pictures, movies and songs that a command wants to show.
  package static func files(_ args: [String]) -> [String] {
    guard args.count == 2 else { return [] }
    return switch Self(rawValue: args[0]) {
    case .setPhoto: (try? PhotoPatch(args[1]))?.file.map { [$0] } ?? []
    case .setDisplay: (try? DisplayPatch(args[1]))?.files ?? []
    case .openDeck, .exportFilm: talk(args)?.files ?? []
    default: []
    }
  }

  /// The texts that the figures will speak because of this command. A film waits for its own words.
  package static func words(_ args: [String]) -> [Passage] {
    guard args.count == 2 else { return [] }
    return switch Self(rawValue: args[0]) {
    case .say: [Passage(args[1])]
    case .openDeck: (try? DeckPlan(args[1]))?.words ?? []
    default: []
    }
  }

  package static func mayBringFiles(_ args: [String]) -> Bool {
    [.setPhoto, .setDisplay, .openDeck, .exportFilm].contains(
      args.first.flatMap(Self.init(rawValue:)))
  }

  /// The document whose pages become the slides of a new deck.
  package static func document(_ args: [String]) -> String? {
    talk(args)?.document
  }

  /// The talk that a command opens or films.
  private static func talk(_ args: [String]) -> DeckPlan? {
    guard args.count == 2 else { return nil }
    return switch Self(rawValue: args[0]) {
    case .openDeck: try? DeckPlan(args[1])
    case .exportFilm: (try? FilmPlan(args[1]))?.deck
    default: nil
    }
  }

  @discardableResult
  package static func validated(_ args: [String]) throws -> Self {
    guard let command = args.first.flatMap(Self.init(rawValue:)),
      case let fields = command.fields, args.count == fields.count + 1
    else { throw CommandError("Unknown command or invalid arguments") }
    for (field, value) in zip(fields, args.dropFirst()) { try field.check(value) }
    return command
  }
}
