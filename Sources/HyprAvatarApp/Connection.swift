import Foundation
import HyprIPC
import Synchronization

/// The way to a cloud service. It keeps no cookies and no cache.
enum Connection {
  private static let session = URLSession(configuration: .ephemeral)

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
