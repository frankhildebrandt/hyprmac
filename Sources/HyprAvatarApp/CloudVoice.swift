import Foundation
import HyprAvatarControl
import HyprIPC

/// Google Cloud Text-to-Speech. It speaks only the words.
enum CloudVoice {
  static func request(for line: Line, by voice: Voice, key: String) throws -> URLRequest {
    try VoiceService.cloud.request(
      "https://texttospeech.googleapis.com/v1/text:synthesize",
      [
        "input": ["text": line.text],
        "voice": ["languageCode": voice.language, "name": voice.name],
        "audioConfig": ["audioEncoding": "LINEAR16"],
      ], key: key, patience: 20)
  }

  static func sound(in answer: Message?) -> String? { answer?["audioContent"] as? String }
}
