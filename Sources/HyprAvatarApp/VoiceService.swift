import Foundation
import HyprAvatarControl
import HyprConfig
import HyprIPC

/// The two services of Google with a voice. Each one has its own key.
enum VoiceService: String, CaseIterable, Sendable {
  case cloud, gemini

  func recording(from body: Data, status: Int) throws -> Recording {
    let answer = try? JSONSerialization.jsonObject(with: body) as? Message
    guard status == 200 else {
      let reason = (answer?["error"] as? Message)?["message"] as? String
      throw CommandError("Google: " + (reason.map { String($0.prefix(300)) } ?? "Error \(status)"))
    }
    let sound = self == .gemini ? GeminiVoice.sound(in: answer) : CloudVoice.sound(in: answer)
    guard let sound = sound.flatMap({ Data(base64Encoded: $0) }) else {
      throw CommandError("Google: The answer holds no sound")
    }
    return try Recording(wav: sound)
  }

  static func request(_ address: String, _ body: Message, key: String, patience: TimeInterval)
    throws -> URLRequest
  {
    guard let url = URL(string: address) else {
      throw CommandError("Invalid address of the voice")
    }
    var request = URLRequest(url: url, timeoutInterval: patience)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue(key, forHTTPHeaderField: "X-Goog-Api-Key")
    request.httpBody = try JSONSerialization.data(withJSONObject: body)
    return request
  }
}

extension Voice {
  /// The usual voice in the language of the app.
  init(speaking language: AppLanguage) {
    let region = language == .en ? "US" : language.rawValue.uppercased()
    self.init(speaking: "\(language.rawValue)-\(region)")
  }

  /// Missing for OpenAI Sound, which needs no key because Codex is signed in.
  var service: VoiceService? {
    if model == .sound { return nil }
    return model.isGemini ? .gemini : .cloud
  }

  func request(for line: Line, key: String) throws -> URLRequest {
    try model.isGemini
      ? GeminiVoice.request(for: line, by: self, key: key)
      : CloudVoice.request(for: line, by: self, key: key)
  }
}
