import Foundation
import HyprAvatarControl
import HyprConfig
import HyprIPC

extension VoiceService {
  func recording(from body: Data, status: Int) throws -> Recording {
    let sound = try accepted(body, status)
    let recording: Recording? =
      switch self {
      case .cloud: try Self.recording(encoded: CloudVoice.sound(in: Self.message(sound)))
      case .gemini: try Self.recording(encoded: GeminiVoice.sound(in: Self.message(sound)))
      case .elevenLabs: ElevenVoice.recording(of: sound)
      }
    guard let recording else { throw failure("The answer holds no sound") }
    return recording
  }

  /// The content of an answer, or the reason why there is none.
  func accepted(_ body: Data, _ status: Int) throws -> Data {
    guard status == 200 else {
      let answer = Self.message(body)
      let reason =
        self == .elevenLabs
        ? ElevenVoice.reason(in: answer) : (answer?["error"] as? Message)?["message"] as? String
      throw failure(reason ?? "Error \(status)")
    }
    return body
  }

  func failure(_ reason: String) -> CommandError {
    CommandError("\(provider): \(reason.prefix(300))")
  }

  static func message(_ body: Data) -> Message? {
    try? JSONSerialization.jsonObject(with: body) as? Message
  }

  private static func recording(encoded sound: String?) throws -> Recording? {
    try sound.flatMap { Data(base64Encoded: $0) }.map(Recording.init(wav:))
  }

  /// Send this body, or only ask for something without one.
  func request(_ address: String, _ body: Message? = nil, key: String, patience: TimeInterval)
    throws -> URLRequest
  {
    guard let url = URL(string: address) else {
      throw CommandError("Invalid address of the voice")
    }
    var request = URLRequest(url: url, timeoutInterval: patience)
    request.setValue(
      key, forHTTPHeaderField: self == .elevenLabs ? "xi-api-key" : "X-Goog-Api-Key")
    if let body {
      request.httpMethod = "POST"
      request.setValue("application/json", forHTTPHeaderField: "Content-Type")
      request.httpBody = try JSONSerialization.data(withJSONObject: body)
    }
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
    switch model {
    case .sound: nil
    case .eleven, .elevenFlash: .elevenLabs
    default: model.isGemini ? .gemini : .cloud
    }
  }

  func request(for line: Line, key: String) throws -> URLRequest {
    switch service {
    case .elevenLabs: try ElevenVoice.request(for: line, by: self, key: key)
    case .gemini: try GeminiVoice.request(for: line, by: self, key: key)
    default: try CloudVoice.request(for: line, by: self, key: key)
    }
  }
}
