import HyprIPC

/// Who speaks for the figure and how.
package struct Voice: Codable, Hashable, Sendable {
  package internal(set) var model: VoiceModel
  /// A language with its region, such as de-DE.
  package internal(set) var language: String
  package internal(set) var speaker: String
  /// The usual manner of speaking. A direction in the text replaces it.
  package internal(set) var style: String?

  package static let usualSpeaker = "Kore"
  static let ownPattern = "^voice_[A-Za-z0-9_-]{1,250}$"
  static let elevenPattern = "^[A-Za-z0-9]{20,64}$"
  static let languagePattern = "^[a-z]{2,3}-[A-Z]{2}$"

  /// The usual voice in this language.
  package init(speaking language: String) {
    (model, speaker) = (.chirp, Self.usualSpeaker)
    self.language = language
  }

  /// The full name of a voice of Google Cloud, which begins with its language.
  package init(_ name: String) throws {
    guard
      let parts = name.wholeMatch(
        of: /([a-z]{2,3}-[A-Z]{2})-([A-Za-z0-9]+(?:-[A-Za-z0-9]+)*)-([A-Za-z0-9]+)/)
    else {
      throw CommandError("Expected a voice such as de-DE-Chirp3-HD-Kore, or off")
    }
    (language, speaker) = (String(parts.1), String(parts.3))
    model = VoiceModel(rawValue: String(parts.2))
  }

  /// Whether this is the ID of a voice in OpenAI Sound.
  package static func isOwn(_ speaker: String) -> Bool { ScenePatch.matches(speaker, ownPattern) }

  /// Whether this is the ID of a voice in ElevenLabs. The names of Google are shorter.
  package static func isEleven(_ speaker: String) -> Bool {
    ScenePatch.matches(speaker, elevenPattern)
  }

  /// The name of a voice of Google Cloud.
  package var name: String { "\(language)-\(model.rawValue)-\(speaker)" }

  /// The same fields as in a choice.
  package var message: Message {
    var message: Message = ["model": model.rawValue, "language": language, "voice": speaker]
    message["style"] = style
    return message
  }
}
