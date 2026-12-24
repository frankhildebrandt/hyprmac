import HyprIPC

/// Another voice for the figure. Omitted fields stay as they are.
package struct VoicePatch: Equatable, Sendable {
  private let model: VoiceModel?
  private let language: String?
  private let speaker: String?
  private let style: String?

  private static let styleLimit = 400

  package init(_ json: String) throws {
    var fields = try ObjectFields(AddonFunction.decode(json), in: "voice")
    model = try fields.take("model").map(Self.model)
    language = try fields.take("language").map(Self.language)
    speaker = try fields.take("voice").map(Self.speaker)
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

  private static func model(_ value: Any) throws -> VoiceModel {
    let model = (value as? String).map(VoiceModel.init)
    guard let model, VoiceModel.offered.contains(model) else {
      let names = VoiceModel.offered.map(\.rawValue).joined(separator: ", ")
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
    guard let name = value as? String, Speaker.all.contains(where: { $0.name == name }) else {
      let names = Speaker.all.map(\.name).joined(separator: ", ")
      throw CommandError("Expected voice as one of \(names)")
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
      "model": ["type": "string", "enum": VoiceModel.offered.map(\.rawValue)],
      "language": [
        "type": "string", "pattern": Voice.languagePattern,
        "description": "With its region, such as de-DE or en-GB",
      ],
      "voice": ["type": "string", "enum": Speaker.all.map(\.name)],
      "style": [
        "type": "string", "maxLength": styleLimit,
        "description":
          "The usual manner of speaking in a few words, such as calm and friendly. Only for Gemini models. An empty text removes it.",
      ],
    ])
    schema["description"] = "Omitted values stay."
    return schema
  }
}
