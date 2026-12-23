import Foundation
import HyprIPC
import Synchronization

@testable import HyprAvatarApp

/// Answers like Google, with a tenth of a second for each character. No sound leaves the test.
final class FakeGoogle: Sendable {
  private struct State {
    var requests: [URLRequest] = []
    var status = 200
    var delay = 0.0
  }
  private let state = Mutex(State())

  var requests: [URLRequest] { state.withLock { $0.requests } }
  var texts: [String] { requests.compactMap(Self.text).sorted() }

  var keys: [String] {
    requests.compactMap { $0.value(forHTTPHeaderField: "X-Goog-Api-Key") }
  }

  func answer(_ status: Int, after delay: Double = 0) {
    state.withLock { ($0.status, $0.delay) = (status, delay) }
  }

  static func text(_ request: URLRequest) -> String? {
    let body = request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? Message
    return (body?["input"] as? Message)?["text"] as? String
  }

  func send(_ request: URLRequest) throws -> (Data, Int) {
    let (status, delay) = state.withLock {
      $0.requests.append(request)
      return ($0.status, $0.delay)
    }
    Thread.sleep(forTimeInterval: delay)
    guard status == 200 else {
      return (Data(#"{"error":{"code":403,"message":"API key not valid."}}"#.utf8), status)
    }
    let sound = Recording.silence(0.1 * Double(Self.text(request)?.count ?? 0))
    let body = try JSONEncoder().encode(["audioContent": sound.wav.base64EncodedString()])
    return (body, 200)
  }
}

extension Recording {
  static func silence(_ seconds: Double, rate: Int = 1000) -> Recording {
    Recording(samples: Data(count: 2 * Int((seconds * Double(rate)).rounded())), rate: rate)
  }
}
