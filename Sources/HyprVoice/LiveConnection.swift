import Foundation

package protocol LiveConnection: Sendable {
  func send(_ text: String) async throws
  func receive() async throws -> String
  func close()
}

/// Each dictation owns an ephemeral connection. Redirects never receive the key.
final class LiveSocket: LiveConnection {
  private let session: URLSession
  private let task: URLSessionWebSocketTask

  init(_ request: URLRequest) {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.httpCookieStorage = nil
    configuration.urlCredentialStorage = nil
    configuration.urlCache = nil
    session = URLSession(
      configuration: configuration, delegate: TranscriptionRequest(), delegateQueue: nil)
    task = session.webSocketTask(with: request)
    task.maximumMessageSize = 524_288
    task.resume()
  }

  func send(_ text: String) async throws { try await task.send(.string(text)) }

  func receive() async throws -> String {
    do {
      guard case .string(let text) = try await task.receive() else { throw VoiceFailure.service }
      return text
    } catch {
      if let code = (task.response as? HTTPURLResponse)?.statusCode, code == 401 || code == 403 {
        throw VoiceFailure.key
      }
      throw VoiceFailure.service
    }
  }

  func close() {
    task.cancel(with: .goingAway, reason: nil)
    session.invalidateAndCancel()
  }
}
