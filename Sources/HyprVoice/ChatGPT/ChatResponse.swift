import Foundation

package struct ChatResponse: Sendable {
  let data: Data
  let status: Int
  let requestID: String?

  package init(_ data: Data, status: Int = 200, requestID: String? = nil) {
    self.data = data
    self.status = status
    self.requestID = requestID
  }

  /// Keep the system browser and API credentials separate, including on redirects.
  @concurrent static func load(_ request: URLRequest) async throws -> Self {
    let config = URLSessionConfiguration.ephemeral
    config.httpCookieStorage = nil
    config.urlCredentialStorage = nil
    config.urlCache = nil
    config.timeoutIntervalForResource = 15
    let session = URLSession(configuration: config)
    defer { session.invalidateAndCancel() }
    let (bytes, response) = try await session.bytes(for: request, delegate: TranscriptionRequest())
    guard let http = response as? HTTPURLResponse else { throw ChatFailure.unavailable }
    var data = Data()
    for try await byte in bytes {
      guard data.count < 4_194_304 else { throw ChatFailure.unavailable }
      data.append(byte)
    }
    return Self(
      data, status: http.statusCode, requestID: http.value(forHTTPHeaderField: "x-request-id"))
  }
}

extension ChatResponse {
  private struct Problem: Decodable { let code: String? }
  private struct Envelope: Decodable {
    let code, status, type, delta: String?
    let error: Problem?
    let response: Response?
    struct Response: Decodable {
      let status: String?
      let error: Problem?
    }

    var failure: ChatFailure? {
      switch code ?? error?.code ?? response?.error?.code {
      case "subscription_sharing_usage_limit_exceeded": .limit
      case "subscription_sharing_user_not_eligible": .permission
      case "invalid_grant": .signIn
      default: nil
      }
    }
  }

  func requireSuccess() throws {
    guard status != 200 else { return }
    if let error = try? JSONDecoder().decode(Envelope.self, from: data).failure { throw error }
    switch status {
    case 401: throw ChatFailure.signIn
    case 403: throw ChatFailure.permission
    case 429: throw ChatFailure.limit
    default: throw ChatFailure.unavailable
    }
  }

  /// Never insert a partial answer, a refusal, or diagnostics from the stream.
  func completed() throws -> String {
    guard let stream = String(data: data, encoding: .utf8) else { throw ChatFailure.unavailable }
    var text = ""
    for line in stream.split(whereSeparator: \.isNewline) where line.hasPrefix("data:") {
      let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
      guard let event = try? JSONDecoder().decode(Envelope.self, from: Data(payload.utf8))
      else { throw ChatFailure.unavailable }
      if let error = event.failure { throw error }
      switch event.type {
      case "response.output_text.delta":
        guard let delta = event.delta else { throw ChatFailure.unavailable }
        text += delta
      case "response.completed":
        guard event.response?.status == "completed", !text.isEmpty, event.response?.error == nil
        else { throw ChatFailure.unavailable }
        return text
      case "response.refusal.delta", "response.refusal.done", "response.failed",
        "response.incomplete",
        "error", nil:
        throw ChatFailure.unavailable
      default: continue
      }
    }
    throw ChatFailure.unavailable
  }
}
