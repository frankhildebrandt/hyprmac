import Foundation

extension VoiceProfile {
  var openAIKeywords: [String] {
    let excluded = CharacterSet(charactersIn: "<>\r\n")
    return cloudWords.filter { $0.rangeOfCharacter(from: excluded) == nil }
  }

  /// Count bytes including separators as a conservative upper bound on Whisper tokens.
  fileprivate func groqPrompt(context: String?) -> String {
    var prompt = ""
    for word in cloudWords {
      let next = prompt.isEmpty ? word : ", " + word
      if prompt.utf8.count + next.utf8.count <= 224 { prompt += next }
    }
    guard let line = cloudContext(context) else { return prompt }
    let separator = prompt.isEmpty ? "" : "\n"
    var bytes = 224 - prompt.utf8.count - separator.utf8.count
    var start = line.endIndex
    while start > line.startIndex {
      let previous = line.index(before: start)
      bytes -= line[previous..<start].utf8.count
      if bytes < 0 { break }
      start = previous
    }
    let suffix = line[start...].trimmingCharacters(in: .whitespaces)
    return suffix.isEmpty ? prompt : prompt + separator + suffix
  }
}

extension VoiceModel {
  /// Only completed recordings use the multipart API.
  var upload: (provider: VoiceKey, model: String)? {
    switch self {
    case .openai: (.openai, "gpt-transcribe")
    case .groqWhisper: (.groq, "whisper-large-v3")
    case .groqTurbo: (.groq, "whisper-large-v3-turbo")
    default: nil
    }
  }
}

extension VoiceKey {
  fileprivate var endpoint: URL {
    switch self {
    case .openai: URL(string: "https://api.openai.com/v1/audio/transcriptions")!
    case .groq: URL(string: "https://api.groq.com/openai/v1/audio/transcriptions")!
    }
  }
}

package enum CloudSpeech {
  private struct Response: Decodable { let text: String }

  package static func transcribe(
    _ wave: Data, for profile: VoiceProfile, key: String, context: String? = nil,
    send: @Sendable (URLRequest) async throws -> (Data, Int)
  ) async throws -> String {
    guard let upload = profile.model.upload else { throw VoiceFailure.service }
    try upload.provider.validate(key)
    let boundary = UUID().uuidString
    var request = URLRequest(url: upload.provider.endpoint)
    request.httpMethod = "POST"
    request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
    request.setValue(
      "multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
    var body = Data()
    func header(_ value: String) {
      body.append(contentsOf: "--\(boundary)\r\nContent-Disposition: form-data; \(value)\r\n".utf8)
    }
    header("name=\"model\"\r\n\r\n\(upload.model)")
    switch upload.provider {
    case .openai:
      header("name=\"languages[]\"\r\n\r\n\(profile.languageCode)")
      if let prompt = profile.cloudContext(context) {
        header("name=\"prompt\"\r\n\r\n\(prompt)")
      }
      for word in profile.openAIKeywords { header("name=\"keywords[]\"\r\n\r\n\(word)") }
    case .groq:
      if profile.languageCode.utf8.count == 2 {
        header("name=\"language\"\r\n\r\n\(profile.languageCode)")
      }
      let prompt = profile.groqPrompt(context: context)
      if !prompt.isEmpty { header("name=\"prompt\"\r\n\r\n\(prompt)") }
    }
    header("name=\"file\"; filename=\"audio.wav\"\r\nContent-Type: audio/wav\r\n")
    body.append(wave)
    body.append(contentsOf: "\r\n--\(boundary)--\r\n".utf8)
    request.httpBody = body
    try Task.checkCancellation()
    let (data, status) = try await send(request)
    try Task.checkCancellation()
    if [401, 403].contains(status) { throw VoiceFailure.key }
    if status == 429 && upload.provider == .groq { throw VoiceFailure.groqLimit }
    guard status == 200, let result = try? JSONDecoder().decode(Response.self, from: data)
    else { throw VoiceFailure.service }
    return result.text
  }
}

/// Never forward a bearer token or audio to a redirect target.
final class TranscriptionRequest: NSObject, URLSessionTaskDelegate {
  func urlSession(
    _ session: URLSession, task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse,
    newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void
  ) {
    completionHandler(nil)
  }

  static func send(_ request: URLRequest) async throws -> (Data, Int) {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.httpCookieStorage = nil
    configuration.urlCredentialStorage = nil
    configuration.urlCache = nil
    configuration.timeoutIntervalForResource = 90
    let session = URLSession(configuration: configuration)
    defer { session.invalidateAndCancel() }
    do {
      let (bytes, response) = try await session.bytes(
        for: request, delegate: TranscriptionRequest())
      guard let response = response as? HTTPURLResponse else { throw VoiceFailure.service }
      if response.statusCode != 200 { return (Data(), response.statusCode) }
      var data = Data()
      for try await byte in bytes {
        guard data.count < 262_144 else { throw VoiceFailure.service }
        data.append(byte)
      }
      return (data, response.statusCode)
    } catch {
      try Task.checkCancellation()
      throw VoiceFailure.service
    }
  }
}
