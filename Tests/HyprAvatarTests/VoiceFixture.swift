import Foundation
import HyprAvatarControl
import HyprIPC
import Synchronization

@testable import HyprAvatarApp

/// Answers like Google, with a tenth of a second for each character. No sound leaves the test.
final class FakeGoogle: Sendable {
  private struct State {
    var requests: [URLRequest] = []
    var status = 200
    var delay = 0.0
    var reason = "API key not valid."
    var gate: DispatchSemaphore?
  }
  private let state = Mutex(State())

  var requests: [URLRequest] { state.withLock { $0.requests } }
  var texts: [String] { requests.compactMap(Self.text).sorted() }

  var keys: [String] {
    requests.compactMap { $0.value(forHTTPHeaderField: "X-Goog-Api-Key") }
  }

  /// The voices of Google Cloud that had to speak.
  var voices: Set<String> {
    Set(requests.compactMap(Self.voice))
  }

  /// Each answer waits for a signal of the gate.
  func answer(
    _ status: Int, after delay: Double = 0, because reason: String = "API key not valid.",
    gate: DispatchSemaphore? = nil
  ) {
    state.withLock {
      ($0.status, $0.delay, $0.reason, $0.gate) = (status, delay, reason, gate)
    }
  }

  static func text(_ request: URLRequest) -> String? {
    let input = body(request)?["input"] as? Message
    return (input ?? content(request))?["text"] as? String
  }

  /// The voice with which Google Cloud has to speak.
  static func voice(_ request: URLRequest) -> String? {
    (body(request)?["voice"] as? Message)?["name"] as? String
  }

  /// The direction for Gemini.
  static func style(_ request: URLRequest) -> String? {
    (content(request)?["annotations"] as? [Message])?.first?["style"] as? String
  }

  private static func body(_ request: URLRequest) -> Message? {
    request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? Message
  }

  private static func content(_ request: URLRequest) -> Message? {
    let input = body(request)?["input"] as? [Message]
    return (input?.first?["content"] as? [Message])?.first
  }

  func send(_ request: URLRequest) throws -> (Data, Int) {
    if request.url?.absoluteString == FakeSound.address { return (FakeSound.file, 200) }
    let (status, delay, reason, gate) = state.withLock {
      $0.requests.append(request)
      return ($0.status, $0.delay, $0.reason, $0.gate)
    }
    _ = gate?.wait(timeout: .now() + 20)
    Thread.sleep(forTimeInterval: delay)
    guard status == 200 else {
      return (Data(#"{"error":{"code":403,"message":"\#(reason)"}}"#.utf8), status)
    }
    let sound = Recording.silence(0.1 * Double(Self.text(request)?.count ?? 0)).wav
      .base64EncodedString()
    let isGemini = request.url?.host() == "generativelanguage.googleapis.com"
    let answer: Message =
      isGemini
      ? [
        "steps": [
          ["type": "thought"],
          ["type": "model_output", "content": [["type": "audio", "data": sound]]],
        ]
      ]
      : ["audioContent": sound]
    return (try JSONSerialization.data(withJSONObject: answer), 200)
  }
}

/// A running app with a voice and its key.
@MainActor func speaking(
  _ google: FakeGoogle, listen: @escaping VoiceDesk.Listener = { _, _ in [] }
) throws -> RuntimeFixture {
  let fixture = try RuntimeFixture(
    config: #"option("voice", "de-DE-Chirp3-HD-Kore")"#, google: google, listen: listen)
  try fixture.runtime.start()
  fixture.runtime.useVoiceKey("secret", for: .cloud)
  return fixture
}

extension Recording {
  static func silence(_ seconds: Double) -> Recording {
    Recording(samples: Data(count: 2 * Int((seconds * 1000).rounded())), rate: 1000)
  }
}

/// A key that somebody has entered.
extension VoiceKey: ExpressibleByStringLiteral {
  public init(stringLiteral key: String) { self = .known(key) }
}

/// A sentence without a direction.
extension Line: ExpressibleByStringLiteral {
  public init(stringLiteral text: String) { self = Line.all(in: text)[0] }
}

/// A stage with only one figure, which says all these texts.
extension VoiceDesk {
  var failure: String? { outlook().failure }

  func use(_ voice: Voice?) { use(VoiceCast("axo", voices: ["axo": voice])) }

  func lacks(_ texts: [String]) -> Bool { lacks(texts.map { Passage($0) }) }

  func prepare(_ texts: [String], patience: Duration) throws {
    try prepare(texts.map { Passage($0) }, patience: patience)
  }
}
