import Foundation
import HyprAvatarControl
import HyprIPC

/// ElevenLabs speaks with the voices that the user has collected there.
enum ElevenVoice {
  /// Higher rates need a more expensive plan.
  private static let rate = 24_000
  /// Google names these languages in another way.
  private static let languages = ["cmn": "zh", "nb": "no"]

  static func request(for line: Line, by voice: Voice, key: String) throws -> URLRequest {
    let language = String(voice.language.prefix { $0 != "-" })
    return try VoiceService.elevenLabs.request(
      "https://api.elevenlabs.io/v1/text-to-speech/\(voice.speaker)?output_format=pcm_\(rate)",
      [
        "text": text(of: line, by: voice), "model_id": voice.model.rawValue,
        "language_code": languages[language] ?? language,
      ], key: key, patience: 60)
  }

  /// The small model would read a direction aloud, and it stumbles over digits.
  private static func text(of line: Line, by voice: Voice) -> String {
    guard voice.model.followsDirections else {
      return SpokenNumbers(language: voice.language).words(for: line.text)
    }
    let direction = line.direction ?? voice.style
    return (direction.map { "[\($0)] " } ?? "") + line.bracketed
  }

  /// The answer is nothing but the samples.
  static func recording(of samples: Data) -> Recording? {
    samples.count < 2
      ? nil : Recording(samples: samples.dropLast(samples.count % 2), rate: rate)
  }

  /// A text, a message or a list with one entry for each faulty value.
  static func reason(in answer: Message?) -> String? {
    let detail = answer?["detail"]
    let first = (detail as? [Message])?.first
    return detail as? String ?? (detail as? Message)?["message"] as? String
      ?? first?["msg"] as? String
  }
}

extension Line {
  /// The words with their sounds in square brackets. Those of the text itself must not become directions.
  var bracketed: String {
    script.replacing("[", with: "(").replacing("]", with: ")")
      .replacing(/<([A-Za-z][A-Za-z \-]+)>/) { "[\($0.1)]" }
  }
}
