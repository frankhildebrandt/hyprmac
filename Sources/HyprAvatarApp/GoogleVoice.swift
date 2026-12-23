import Foundation
import HyprAvatarControl
import HyprConfig
import HyprIPC

/// A voice of Google Cloud Text-to-Speech. Its name begins with its language.
package struct GoogleVoice: Equatable, Sendable {
  package let name: String

  package init(_ name: String) throws {
    guard name.wholeMatch(of: /[a-z]{2,3}-[A-Z]{2}(-[A-Za-z0-9]+)+/) != nil else {
      throw CommandError("Expected a voice such as de-DE-Chirp3-HD-Kore, or off")
    }
    self.name = name
  }

  /// The usual voice in this language.
  init(speaking language: AppLanguage) {
    let region = language == .en ? "US" : language.rawValue.uppercased()
    name = "\(language.rawValue)-\(region)-Chirp3-HD-Kore"
  }

  private var languageCode: String { name.split(separator: "-").prefix(2).joined(separator: "-") }

  func request(for text: String, key: String) throws -> URLRequest {
    guard let url = URL(string: "https://texttospeech.googleapis.com/v1/text:synthesize") else {
      throw CommandError("Invalid address of the voice")
    }
    var request = URLRequest(url: url, timeoutInterval: 20)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue(key, forHTTPHeaderField: "X-Goog-Api-Key")
    request.httpBody = try JSONSerialization.data(withJSONObject: [
      "input": ["text": text], "voice": ["languageCode": languageCode, "name": name],
      "audioConfig": ["audioEncoding": "LINEAR16"],
    ])
    return request
  }

  static func recording(from body: Data, status: Int) throws -> Recording {
    let answer = try? JSONSerialization.jsonObject(with: body) as? Message
    guard status == 200 else {
      let reason = (answer?["error"] as? Message)?["message"] as? String
      throw CommandError("Google: " + (reason.map { String($0.prefix(300)) } ?? "Error \(status)"))
    }
    guard let sound = (answer?["audioContent"] as? String).flatMap({ Data(base64Encoded: $0) })
    else { throw CommandError("Google: The answer holds no sound") }
    return try Recording(wav: sound)
  }
}
