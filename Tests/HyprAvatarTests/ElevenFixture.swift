import Foundation
import HyprIPC
import Synchronization

@testable import HyprAvatarApp

/// Answers like ElevenLabs. Nothing reaches the network.
final class FakeEleven: Sendable {
  private struct State {
    var requests: [URLRequest] = []
    var pages = [Data(#"{"voices":[],"has_more":false}"#.utf8)]
    var refusal: Data?
    var speaking = 0
    var crowd = 0
  }

  static let host = "api.elevenlabs.io"
  private let state = Mutex(State())

  var requests: [URLRequest] { state.withLock { $0.requests } }
  var keys: [String] { requests.compactMap { $0.value(forHTTPHeaderField: "xi-api-key") } }
  /// How many sentences it had to speak at the same time.
  var crowd: Int { state.withLock { $0.crowd } }

  /// The voices of the account, page by page.
  func offer(_ pages: [Message]...) throws {
    let answers = try pages.enumerated().map { index, voices in
      let isLast = index + 1 == pages.count
      var answer: Message = ["voices": voices, "has_more": !isLast]
      answer["next_page_token"] = isLast ? nil : String(index + 1)
      return try JSONSerialization.data(withJSONObject: answer)
    }
    state.withLock { $0.pages = answers }
  }

  /// Refuse everything for this reason, or answer again without one.
  func refuse(_ reason: String?) throws {
    let answer = try reason.map {
      try JSONSerialization.data(withJSONObject: ["detail": ["message": $0]])
    }
    state.withLock { $0.refusal = answer }
  }

  func send(_ request: URLRequest) -> (Data, Int) {
    let refusal = state.withLock {
      $0.requests.append(request)
      return $0.refusal
    }
    if let refusal { return (refusal, 401) }
    return request.httpMethod == "POST" ? speak() : (list(request), 200)
  }

  /// A tenth of a second of silence.
  private func speak() -> (Data, Int) {
    state.withLock {
      $0.speaking += 1
      $0.crowd = max($0.crowd, $0.speaking)
    }
    Thread.sleep(forTimeInterval: 0.02)
    state.withLock { $0.speaking -= 1 }
    return (Data(count: 4800), 200)
  }

  private func list(_ request: URLRequest) -> Data {
    let query = request.url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?
      .queryItems
    let page = query?.first { $0.name == "next_page_token" }?.value.flatMap(Int.init) ?? 0
    return state.withLock { $0.pages[page] }
  }
}
