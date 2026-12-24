import HyprIPC

/// A speech model of Google. Older voices of Google Cloud have further ones, such as Neural2.
package struct VoiceModel: RawRepresentable, Codable, Hashable, Sendable {
  package let rawValue: String

  package init(rawValue: String) { self.rawValue = rawValue }

  package static let chirp = Self(rawValue: "Chirp3-HD")
  package static let flash = Self(rawValue: "gemini-3.8-flash-tts")
  package static let flashLite = Self(rawValue: "gemini-3.8-flash-lite-tts")

  /// The models that can be chosen by a command or in the menu.
  package static let offered = [chirp, flash, flashLite]

  package var title: String {
    switch self {
    case .chirp: "Chirp 3 HD"
    case .flash: "Gemini 3.8 Flash"
    case .flashLite: "Gemini 3.8 Flash-Lite"
    default: rawValue
    }
  }

  package var isGemini: Bool { rawValue.hasPrefix("gemini-") }

  /// Whether the manner of speaking follows directions, a style and sounds.
  package var followsDirections: Bool { isGemini }

  var prompt: String {
    switch self {
    case .flash: "The most expressive acting. Needs a Gemini API key."
    case .flashLite: "Faster and cheaper, also follows directions. Needs a Gemini API key."
    default: "Even and natural, always in the same manner. Needs a Google Cloud key."
    }
  }
}
