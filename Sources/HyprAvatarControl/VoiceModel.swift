/// A speech model of Google, OpenAI or ElevenLabs. Older voices of Google Cloud have further ones, such as Neural2.
package struct VoiceModel: RawRepresentable, Codable, Hashable, Sendable {
  package let rawValue: String

  package init(rawValue: String) { self.rawValue = rawValue }

  package static let chirp = Self(rawValue: "Chirp3-HD")
  package static let flash = Self(rawValue: "gemini-3.8-flash-tts")
  package static let flashLite = Self(rawValue: "gemini-3.8-flash-lite-tts")

  /// Speaks only with the own voices of the user. Choosing one of them also chooses the model.
  package static let sound = Self(rawValue: "openai-sound")

  package static let eleven = Self(rawValue: "eleven_v4")
  package static let elevenFlash = Self(rawValue: "eleven_flash_v2_5")

  /// The models of Google, which share the same voices.
  package static let offered = [chirp, flash, flashLite]

  package var title: String {
    switch self {
    case .chirp: "Chirp 3 HD"
    case .flash: "Gemini 3.8 Flash"
    case .flashLite: "Gemini 3.8 Flash-Lite"
    case .sound: "OpenAI Sound"
    case .eleven: "Eleven v4"
    case .elevenFlash: "Eleven Flash v2.5"
    default: rawValue
    }
  }

  package var isGemini: Bool { rawValue.hasPrefix("gemini-") }

  /// Whether the manner of speaking follows directions, a style and sounds.
  package var followsDirections: Bool { isGemini || self == .sound || self == .eleven }

  var prompt: String {
    switch self {
    case .flash: "The most expressive acting. Needs a Gemini API key."
    case .flashLite: "Faster and cheaper, also follows directions. Needs a Gemini API key."
    case .sound:
      "Speaks with the voices in ownVoices, which the user has described in words. Needs Codex on this Mac and a paid ChatGPT plan, but no key. A sentence takes about ten seconds."
    case .eleven:
      "The most expressive model of ElevenLabs, follows directions. Speaks with the voices in elevenLabsVoices. Needs an ElevenLabs API key."
    case .elevenFlash:
      "Faster and cheaper, always in the same manner. Speaks with the voices in elevenLabsVoices. Needs an ElevenLabs API key."
    default: "Even and natural, always in the same manner. Needs a Google Cloud key."
    }
  }
}
