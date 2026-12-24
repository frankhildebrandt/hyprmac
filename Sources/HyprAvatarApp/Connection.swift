import Foundation
import HyprIPC
import Synchronization

/// The way to a cloud service. It keeps no cookies and no cache and follows no redirect.
enum Connection {
  private static let session = {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.httpCookieStorage = nil
    configuration.urlCredentialStorage = nil
    configuration.urlCache = nil
    return URLSession(configuration: configuration, delegate: Straight(), delegateQueue: nil)
  }()

  /// Wait for the answer. This belongs on a background queue.
  @Sendable static func send(_ request: URLRequest) throws -> (Data, Int) {
    let answer = Mutex<Result<(Data, Int), any Error>?>(nil)
    let arrived = DispatchSemaphore(value: 0)
    session.dataTask(with: request) { data, response, error in
      let status = (response as? HTTPURLResponse)?.statusCode ?? 0
      answer.withLock { $0 = error.map(Result.failure) ?? .success((data ?? Data(), status)) }
      arrived.signal()
    }.resume()
    arrived.wait()
    guard let result = answer.withLock({ $0 }) else { throw CommandError("No answer") }
    return try result.get()
  }
}

/// Never forwards the key or the words to the target of a redirect.
private final class Straight: NSObject, URLSessionTaskDelegate {
  func urlSession(
    _ session: URLSession, task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
    completionHandler: @escaping @Sendable (URLRequest?) -> Void
  ) { completionHandler(nil) }
}
