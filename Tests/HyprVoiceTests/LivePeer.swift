import Foundation
import HyprVoice
import Synchronization
import Testing

/// A one-turn endpoint. No audio, credentials or WebSocket traffic leaves the test.
final class LivePeer: LiveConnection, Sendable {
  private let incoming = AsyncThrowingStream<String, any Error>.makeStream()
  private let sent = Mutex<[String]>([])
  private let requests = Mutex<[URLRequest]>([])
  private let closed = Mutex(false)
  private let respond: @Sendable (String) throws -> [String]

  init(respond: @escaping @Sendable (String) throws -> [String]) {
    self.respond = respond
    reply(#"{"type":"session.created"}"#)
  }

  func connect(_ request: URLRequest) -> any LiveConnection {
    requests.withLock { $0.append(request) }
    return self
  }

  func send(_ text: String) async throws {
    let type = try #require(Self.decode(text)["type"] as? String)
    sent.withLock { $0.append(text) }
    for event in try respond(type) { reply(event) }
  }

  func receive() async throws -> String {
    var iterator = incoming.stream.makeAsyncIterator()
    guard let event = try await iterator.next() else { throw VoiceFailure.service }
    return event
  }

  func reply(_ event: String) { incoming.continuation.yield(event) }

  func close() {
    closed.withLock { $0 = true }
    incoming.continuation.finish()
  }

  var isClosed: Bool { closed.withLock { $0 } }
  var connections: [URLRequest] { requests.withLock { $0 } }
  var messages: [[String: Any]] { sent.withLock { $0 }.map(Self.decode) }
  var types: [String] { messages.compactMap { $0["type"] as? String } }

  /// The transcription settings of the first message.
  func transcription() throws -> [String: Any] {
    let session = try #require(messages.first?["session"] as? [String: Any])
    let audio = try #require(session["audio"] as? [String: Any])
    let input = try #require(audio["input"] as? [String: Any])
    return try #require(input["transcription"] as? [String: Any])
  }

  private static func decode(_ text: String) -> [String: Any] {
    (try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any]) ?? [:]
  }
}

private let liveSettings = Result {
  try config(
    """
    replace("*", "hyper voice", "HyprVoice")
    app("private.app", {model="openai-live", locale="de-DE", punctuation="sentence"})
    """)
}

@MainActor func liveRuntime(_ peer: LivePeer) throws -> VoiceRuntime {
  let voice = runtime()
  voice.settings = try liveSettings.get()
  voice.cloudKey = { provider in
    #expect(provider == .openai)
    return "mock-live-secret"
  }
  voice.connectLive = peer.connect
  voice.live = { _, _, _ in
    Issue.record("Live transcription must not depend on Apple Speech")
    throw VoiceFailure.speechUnavailable
  }
  voice.cloudSend = { _ in
    Issue.record("Live transcription must not start a file upload")
    throw VoiceFailure.service
  }
  voice.limit = .seconds(4)
  voice.transcriptionLimit = .seconds(4)
  return voice
}

let readyForLiveAudio =
  #"{"type":"session.updated","session":{"type":"transcription","audio":{"input":{"format":{"type":"audio/pcm","rate":24000},"transcription":{"model":"gpt-live-transcribe"},"turn_detection":null}}}}"#
let committedTurn = #"{"type":"input_audio_buffer.committed","item_id":"t"}"#
let finalTranscript =
  #"{"type":"conversation.item.input_audio_transcription.completed","item_id":"t","transcript":"hyper voice"}"#

let previewDelta =
  #"{"type":"conversation.item.input_audio_transcription.delta","item_id":"t","delta":"Worte"}"#

func livePeer() -> LivePeer {
  LivePeer { type in
    switch type {
    case "session.update": [readyForLiveAudio]
    case "input_audio_buffer.append": [previewDelta]
    case "input_audio_buffer.commit": [committedTurn, finalTranscript]
    default: throw VoiceFailure.service
    }
  }
}

@MainActor func feedLiveAudio(_ voice: VoiceRuntime)
  -> AsyncThrowingStream<Data, any Error>.Continuation
{
  let (audio, feed) = AsyncThrowingStream<Data, any Error>.makeStream()
  voice.capture = { _ in (audio, { feed.finish() }) }
  return feed
}
