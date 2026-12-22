import Foundation

package enum CloudSpeech {
  private struct Response: Decodable { let text: String }

  package static func transcribe(
    _ wave: Data, for profile: VoiceProfile, key: String,
    send: @Sendable (URLRequest) async throws -> (Data, Int)
  ) async throws -> String {
    guard profile.model == .openai else { throw VoiceFailure.service }
    try VoiceKey.validate(key)
    let boundary = UUID().uuidString
    var request = URLRequest(url: URL(string: "https://api.openai.com/v1/audio/transcriptions")!)
    request.httpMethod = "POST"
    request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
    request.setValue(
      "multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
    var body = Data()
    func header(_ value: String) {
      body.append(contentsOf: "--\(boundary)\r\nContent-Disposition: form-data; \(value)\r\n".utf8)
    }
    header("name=\"model\"\r\n\r\ngpt-transcribe")
    header("name=\"languages[]\"\r\n\r\n\(profile.languageCode)")
    header("name=\"file\"; filename=\"audio.wav\"\r\nContent-Type: audio/wav\r\n")
    body.append(wave)
    body.append(contentsOf: "\r\n--\(boundary)--\r\n".utf8)
    request.httpBody = body
    try Task.checkCancellation()
    let (data, status) = try await send(request)
    try Task.checkCancellation()
    if [401, 403].contains(status) { throw VoiceFailure.key }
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
