import Foundation
import HyprAvatarControl
import HyprIPC

/// The Gemini API. It also follows directions and does not keep what it has spoken.
enum GeminiVoice {
  static func request(for line: Line, by voice: Voice, key: String) throws -> URLRequest {
    var words: Message = ["type": "text", "text": line.script]
    if let style = line.direction ?? voice.style {
      words["annotations"] = [["type": "speech_metadata", "style": style]]
    }
    return try VoiceService.gemini.request(
      "https://generativelanguage.googleapis.com/v1beta/interactions",
      [
        "model": voice.model.rawValue, "store": false,
        "input": [["type": "user_input", "content": [words]] as Message],
        "response_format": ["type": "audio"],
        "generation_config": [
          "speech_config": [["voice": voice.speaker, "language": voice.language]]
        ],
      ], key: key, patience: 60)
  }

  static func sound(in answer: Message?) -> String? {
    let steps = answer?["steps"] as? [Message] ?? []
    let content = steps.filter { $0["type"] as? String == "model_output" }
      .flatMap { $0["content"] as? [Message] ?? [] }
    return content.last { $0["type"] as? String == "audio" }?["data"] as? String
  }
}
