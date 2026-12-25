import HyprIPC

/// Another voice for a figure. Omitted fields stay as they are.
package struct VoicePatch: Equatable, Sendable {
  /// Missing for the figure on the stage, in the configuration for all figures.
  package let figure: String?
  private let model: VoiceModel?
  private let language: String?
  private let speaker: String?
  private let style: String?

  private static let styleLimit = 400
  private static let models = VoiceModel.offered + [.sound]

  package init(_ json: String) throws {
    var fields = try ObjectFields(ObjectFields.decode(json), in: "voice")
    figure = try fields.take("figure").map(Self.figure)
    let named = try fields.take("model").map(Self.model)
    language = try fields.take("language").map(Self.language)
    speaker = try fields.take("voice").map(Self.speaker)
    let isOwn = speaker.map(Voice.isOwn) ?? false
    if let named, (named == .sound) != isOwn, isOwn || named == .sound {
      throw CommandError(
        "Only \(VoiceModel.sound.rawValue) speaks with own voices. avatar.voice.list names them.")
    }
    model = isOwn ? .sound : named
    style = try fields.take("style").map(Self.style)
    try fields.finish()
    guard model != nil || language != nil || speaker != nil || style != nil else {
      throw CommandError("Expected model, language, voice or style")
    }
  }

  package func applied(to voice: Voice) -> Voice {
    var next = voice
    next.language = language ?? voice.language
    next.model = model ?? voice.model
    next.speaker = speaker ?? voice.speaker
    next.style = style.map { $0.isEmpty ? nil : $0 } ?? voice.style
    /// Older voices share neither their names nor their models with the offered ones.
    if !VoiceModel.offered.contains(voice.model), model != nil || speaker != nil {
      next.model = model ?? .chirp
      next.speaker = speaker ?? Voice.usualSpeaker
    }
    return next
  }

  private static func figure(_ value: Any) throws -> String {
    guard let id = value as? String, ScenePatch.matches(id, AddonManifest.idPattern) else {
      throw CommandError("Expected figure as the ID of a figure from avatar.addon.list")
    }
    return id
  }

  private static func model(_ value: Any) throws -> VoiceModel {
    let model = (value as? String).map(VoiceModel.init)
    guard let model, models.contains(model) else {
      let names = models.map(\.rawValue).joined(separator: ", ")
      throw CommandError("Expected model as one of \(names)")
    }
    return model
  }

  private static func language(_ value: Any) throws -> String {
    guard let language = value as? String, ScenePatch.matches(language, Voice.languagePattern)
    else { throw CommandError("Expected language with its region, such as de-DE or en-GB") }
    return language
  }

  private static func speaker(_ value: Any) throws -> String {
    guard let name = value as? String,
      Voice.isOwn(name) || Speaker.all.contains(where: { $0.name == name })
    else {
      let names = Speaker.all.map(\.name).joined(separator: ", ")
      throw CommandError("Expected voice as the ID of an own voice or one of \(names)")
    }
    return name
  }

  private static func style(_ value: Any) throws -> String {
    guard let style = value as? String, style.count <= styleLimit else {
      throw CommandError("Expected style as a text of up to \(styleLimit) characters")
    }
    return style.split(whereSeparator: \.isWhitespace).joined(separator: " ")
  }

  static var schema: Message {
    var schema = ScenePatch.object([
      "figure": [
        "type": "string", "pattern": AddonManifest.idPattern,
        "description":
          "The ID of the figure that gets this voice, axo or one from avatar.addon.list. Usually the one on the stage.",
      ],
      "model": ["type": "string", "enum": models.map(\.rawValue)],
      "language": [
        "type": "string", "pattern": Voice.languagePattern,
        "description": "With its region, such as de-DE or en-GB",
      ],
      "voice": [
        "anyOf": [
          ["type": "string", "enum": Speaker.all.map(\.name)],
          ["type": "string", "pattern": Voice.ownPattern],
        ] as [Message],
        "description": "A shared voice or the ID of an own one, which also chooses its model",
      ],
      "style": [
        "type": "string", "maxLength": styleLimit,
        "description":
          "The usual manner of speaking in a few words, such as calm and friendly. Only for models that follow directions. An empty text removes it.",
      ],
    ])
    schema["description"] = "Omitted values stay."
    return schema
  }
}
