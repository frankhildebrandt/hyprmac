import Foundation

final class HTTP: NSObject, URLSessionTaskDelegate {
  private let session: URLSession

  override init() {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.httpCookieStorage = nil
    configuration.urlCredentialStorage = nil
    configuration.urlCache = nil
    configuration.timeoutIntervalForRequest = 15
    configuration.timeoutIntervalForResource = 45
    session = URLSession(configuration: configuration)
  }

  func cancel() { session.invalidateAndCancel() }

  func urlSession(
    _ session: URLSession, task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse,
    newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void
  ) {
    completionHandler(nil)
  }

  func urlSession(
    _ session: URLSession, task: URLSessionTask, didReceive challenge: URLAuthenticationChallenge,
    completionHandler:
      @escaping @Sendable (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
  ) {
    if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust {
      completionHandler(.performDefaultHandling, nil)
    } else {
      completionHandler(.cancelAuthenticationChallenge, nil)
    }
  }

  func request(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
    do {
      try Task.checkCancellation()
      let (bytes, response) = try await session.bytes(for: request, delegate: self)
      guard let http = response as? HTTPURLResponse else { throw T3Error.invalidResponse }
      switch http.statusCode {
      case 200...299: break
      case 401: throw T3Error.disconnected
      case 403: throw T3Error.forbidden
      default: throw T3Error.requestFailed
      }
      var data = Data()
      for try await byte in bytes {
        guard data.count < 8_388_608 else { throw T3Error.invalidResponse }
        data.append(byte)
      }
      return (data, http)
    } catch {
      try Task.checkCancellation()
      throw error as? T3Error ?? .unavailable
    }
  }
}

extension URLRequest {
  static func post(_ url: URL, json: [String: Any]) throws -> URLRequest {
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = try JSONSerialization.data(withJSONObject: json)
    return request
  }
}

extension Data {
  func object() throws -> [String: Any] {
    guard let object = try? JSONSerialization.jsonObject(with: self) as? [String: Any] else {
      throw T3Error.invalidResponse
    }
    return object
  }
}
