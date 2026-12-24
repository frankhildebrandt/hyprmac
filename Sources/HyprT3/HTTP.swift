import Foundation

struct MCPSessionExpired: Error {}

final class HTTP: NSObject, URLSessionTaskDelegate {
  private let session: URLSession

  init(resourceTimeout: TimeInterval = 45, bypassProxy: Bool = false) {
    let configuration = URLSessionConfiguration.ephemeral
    if bypassProxy { configuration.connectionProxyDictionary = [:] }
    configuration.httpCookieStorage = nil
    configuration.urlCredentialStorage = nil
    configuration.urlCache = nil
    configuration.timeoutIntervalForRequest = min(15, resourceTimeout)
    configuration.timeoutIntervalForResource = resourceTimeout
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

  func request(_ request: URLRequest, rpcID: String? = nil, limit: Int = 8_388_608) async throws
    -> (Data, HTTPURLResponse)
  {
    do {
      try Task.checkCancellation()
      let (bytes, response) = try await session.bytes(for: request, delegate: self)
      guard let http = response as? HTTPURLResponse else { throw T3Error.invalidResponse }
      switch http.statusCode {
      case 200...299: break
      case 401: throw T3Error.disconnected
      case 404 where request.value(forHTTPHeaderField: "Mcp-Session-Id") != nil:
        throw MCPSessionExpired()
      case 403: throw T3Error.forbidden
      case 408, 500...599: throw T3Error.unavailable
      default: throw T3Error.requestFailed
      }
      if let rpcID, http.mimeType == "text/event-stream" {
        defer { bytes.task.cancel() }
        var events = EventStream(remaining: limit)
        for try await byte in bytes {
          if let reply = try events.consume(byte, rpcID: rpcID) { return (reply, http) }
        }
        throw T3Error.invalidResponse
      }
      var data = Data()
      for try await byte in bytes {
        guard data.count < limit else { throw T3Error.invalidResponse }
        data.append(byte)
      }
      return (data, http)
    } catch {
      if error as? T3Error == .disconnected || error is MCPSessionExpired { throw error }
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

/// Match the response as soon as its event ends, even if the server keeps streaming.
private struct EventStream {
  private var line = Data()
  private var event = Data()
  private var remaining: Int

  init(remaining: Int) { self.remaining = remaining }

  mutating func consume(_ byte: UInt8, rpcID: String) throws -> Data? {
    guard remaining > 0 else { throw T3Error.invalidResponse }
    remaining -= 1
    guard byte == 10 else {
      line.append(byte)
      return nil
    }
    defer { line.removeAll(keepingCapacity: true) }
    if line.last == 13 { line.removeLast() }
    if line.isEmpty {
      defer { event.removeAll(keepingCapacity: true) }
      guard !event.isEmpty, try event.object()["id"] as? String == rpcID else { return nil }
      return event
    }
    if line.starts(with: "data:".utf8) {
      let value = line.dropFirst(5)
      if !event.isEmpty { event.append(10) }
      event.append(contentsOf: value.dropFirst(value.first == 32 ? 1 : 0))
    }
    return nil
  }
}
