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
  case listVoices = "avatar.voice.list"
  case setVoice = "avatar.voice.set"
  case askForVoiceKey = "avatar.voice.key"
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
  case picture = "avatar.picture"
  case activate = "avatar.activate"
  case console = "avatar.console"
  case reload = "avatar.reload"
  case quit = "avatar.quit"

  package static let actions = allCases.map(\.action)

  package var action: Action {
    Action(rawValue, fields.map(\.name), summary, schemas: Dictionary(uniqueKeysWithValues: fields))
  }

  private var fields: [(name: String, schema: String)] {
    switch self {
    case .setScene: [("scene", Self.json(ScenePatch.schema))]
    case .setPhoto: [("photo", Self.json(PhotoPatch.schema))]
    case .setDisplay: [("display", Self.json(DisplayPatch.schema))]
    case .openDeck: [("deck", Self.json(DeckPlan.schema))]
    case .exportFilm: [("film", Self.json(FilmPlan.schema))]
    case .goDeck: [("slide", Self.name(Deck.targets))]
    case .setNotice: [("notice", Self.json(NoticePatch.schema))]
    case .removeNotice: [("notice", Self.name(ScenePatch.idPattern))]
    case .light: [("light", Self.name(ScenePatch.idPattern))]
    case .watch: [("project", Self.name(ScenePatch.idPattern))]
    case .gesture: [("gesture", Self.choice(Gesture.allCases.map(\.rawValue)))]
    case .mood: [("mood", Self.choice(Mood.allCases.map(\.rawValue)))]
    case .say:
      [("text", Self.json(["type": "string", "minLength": 1, "maxLength": Speech.limit]))]
    case .setVoice: [("voice", Self.json(VoicePatch.schema))]
    case .microphone, .console: [("mode", Self.choice(SwitchMode.allCases.map(\.rawValue)))]
    case .effect: [("effect", Self.choice(Effect.allCases.map(\.rawValue)))]
    case .move: [("x", Self.number(Floor.x)), ("z", Self.number(Floor.z))]
    case .turn: [("yaw", Self.number(-360...360))]
    case .camera: [("shot", Self.choice(CameraShot.allCases.map(\.rawValue)))]
    case .use, .removeAddon: [("addon", Self.name(AddonManifest.idPattern))]
    case .setProp: [("prop", Self.json(PropPatch.schema))]
    case .removeProp: [("prop", Self.name(ScenePatch.idPattern))]
    case .callProp: [("prop", Self.name(ScenePatch.idPattern))] + Self.call
    case .callAddon: [("addon", Self.name(AddonManifest.idPattern))] + Self.call
    case .installAddon: [("folder", Self.name("^/"))]
    case .status, .silence, .listVoices, .askForVoiceKey, .resetScene, .removePhoto, .removeDisplay,
      .closeDeck, .recap,
      .cancelFilm, .listProps,
      .listAddons,
      .picture,
      .activate, .reload,
      .quit:
      []
    }
  }

  /// The pictures and movies that a command wants to show.
  package static func files(_ args: [String]) -> [String] {
    guard args.count == 2 else { return [] }
    return switch Self(rawValue: args[0]) {
    case .setPhoto: (try? PhotoPatch(args[1]))?.file.map { [$0] } ?? []
    case .setDisplay: (try? DisplayPatch(args[1]))?.files ?? []
    case .openDeck, .exportFilm: talk(args)?.files ?? []
    default: []
    }
  }

  /// The texts that the figure will speak because of this command. A film waits for its own words.
  package static func words(_ args: [String]) -> [String] {
    guard args.count == 2 else { return [] }
    return switch Self(rawValue: args[0]) {
    case .say: [args[1]]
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
      args.count == command.fields.count + 1
    else { throw CommandError("Unknown command or invalid arguments") }
    try command.validate(Array(args.dropFirst()))
    return command
  }

  /// Changes to existing spots can only be checked by the app, which knows the current scene.
  private func validate(_ values: [String]) throws {
    switch self {
    case .setScene: _ = try ScenePatch(values[0])
    case .setDisplay: _ = try DisplayPatch(values[0])
    case .openDeck: _ = try DeckPlan(values[0])
    case .exportFilm: _ = try FilmPlan(values[0])
    case .goDeck:
      guard ScenePatch.matches(values[0], Deck.targets) else {
        throw CommandError(
          "Expected next, previous, first, last, play, pause or the number of a slide")
      }
    case .setPhoto: _ = try PhotoPatch(values[0])
    case .setNotice: _ = try NoticePatch(values[0])
    case .light, .watch, .removeProp, .removeNotice: try Self.check(values[0], ScenePatch.idPattern)
    case .use: try Self.check(values[0], AddonManifest.idPattern)
    case .removeAddon:
      try Self.check(values[0], AddonManifest.idPattern)
      guard !AddonManifest.builtIn.contains(values[0]) else {
        throw CommandError(values[0] + " belongs to HyprAvatar")
      }
    case .setProp: _ = try PropPatch(values[0])
    case .callProp, .callAddon:
      try Self.check(
        values[0], self == .callAddon ? AddonManifest.idPattern : ScenePatch.idPattern)
      try Self.check(values[1], Manifest.namePattern)
      try AddonFunction.decode(values[2])
    case .installAddon:
      guard values[0].hasPrefix("/"), values[0].utf8.count <= 1024 else {
        throw CommandError("Expected the absolute path of the add-on folder")
      }
    case .gesture:
      guard Gesture(rawValue: values[0]) != nil else { throw CommandError("Unknown gesture") }
    case .mood:
      guard Mood(rawValue: values[0]) != nil else { throw CommandError("Unknown mood") }
    case .say:
      guard values[0].count <= Speech.limit, !Line.all(in: values[0]).isEmpty else {
        throw CommandError(
          "Expected words of up to \(Speech.limit) characters, not only directions or sounds")
      }
    case .setVoice: _ = try VoicePatch(values[0])
    case .microphone, .console:
      guard SwitchMode(rawValue: values[0]) != nil else {
        throw CommandError("Expected on, off or toggle")
      }
    case .effect:
      guard Effect(rawValue: values[0]) != nil else { throw CommandError("Unknown effect") }
    case .camera:
      guard CameraShot(rawValue: values[0]) != nil else { throw CommandError("Unknown camera") }
    case .move:
      try Self.check(values[0], Floor.x)
      try Self.check(values[1], Floor.z)
    case .turn: try Self.check(values[0], -360...360)
    case .status, .silence, .listVoices, .askForVoiceKey, .resetScene, .removePhoto, .removeDisplay,
      .closeDeck, .recap,
      .cancelFilm, .listProps,
      .listAddons,
      .picture,
      .activate, .reload,
      .quit:
      break
    }
  }

  private static var call: [(name: String, schema: String)] {
    [("function", name(Manifest.namePattern)), ("values", json(["type": "object"]))]
  }

  private static func check(_ value: String, _ pattern: String) throws {
    guard ScenePatch.matches(value, pattern) else { throw CommandError("Invalid name " + value) }
  }

  private static func check(_ value: String, _ range: ClosedRange<Double>) throws {
    guard let number = Double(value), range.contains(number) else {
      throw CommandError("Expected a number from \(range.lowerBound) to \(range.upperBound)")
    }
  }

  private static func number(_ range: ClosedRange<Double>) -> String {
    json(["type": "number", "minimum": range.lowerBound, "maximum": range.upperBound])
  }

  private static func name(_ pattern: String) -> String {
    json(["type": "string", "pattern": pattern])
  }

  private static func choice(_ values: [String]) -> String {
    json(["type": "string", "enum": values])
  }

  private static func json(_ schema: Message) -> String {
    (try? Wire.encode(schema)) ?? "{}"
  }
}
