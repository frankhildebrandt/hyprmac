import Foundation
import HyprVoice
import Testing

@Test(.timeLimit(.minutes(1))) @MainActor
func realtimeNegotiatesOneManualTurnBeforeSendingAnyAudio() async throws {
  let peer = LivePeer { _ in [#"{"type":"error","error":{"code":"invalid_api_key"}}"#] }
  let voice = try liveRuntime(peer)
  try voice.hold(.start)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(voice.state.failure == .key)
  #expect(peer.isClosed)
  #expect(peer.connections.count == 1)
  let request = try #require(peer.connections.first)
  #expect(request.url?.absoluteString == "wss://api.openai.com/v1/realtime?intent=transcription")
  #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer mock-live-secret")
  #expect(peer.types == ["session.update"])
  let session = try #require(peer.messages.first?["session"] as? [String: Any])
  #expect(session["type"] as? String == "transcription")
  let audio = try #require(session["audio"] as? [String: Any])
  let input = try #require(audio["input"] as? [String: Any])
  #expect(input["turn_detection"] is NSNull)
  let format = try #require(input["format"] as? [String: Any])
  #expect(format["rate"] as? Int == 24_000)
  #expect(format["type"] as? String == "audio/pcm")
  let settings = try #require(input["transcription"] as? [String: Any])
  #expect(settings["model"] as? String == "gpt-live-transcribe")
  #expect(settings["languages"] as? [String] == ["de"])
  #expect(settings["delay"] as? String == "low")
  #expect(settings["keywords"] == nil)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func partialTextStaysInTheOverlayUntilReleaseAndOnlyTheFormattedFinalIsInserted() async throws {
  let peer = LivePeer { type in
    switch type {
    case "session.update": [readyForLiveAudio]
    case "input_audio_buffer.append":
      [
        #"{"type":"conversation.item.input_audio_transcription.delta","item_id":"t","delta":"Guten"}"#,
        #"{"type":"conversation.item.input_audio_transcription.delta","item_id":"t","delta":" Tag"}"#,
      ]
    case "input_audio_buffer.commit": [committedTurn, finalTranscript]
    default: throw VoiceFailure.service
    }
  }
  let voice = try liveRuntime(peer)
  var inserted = [String]()
  voice.insert = { _, words in
    inserted.append(words)
    return true
  }
  let block = Data(repeating: 36, count: 4_800)
  voice.capture = { model in
    #expect(model.sampleRate == 24_000)
    let (audio, feed) = AsyncThrowingStream<Data, any Error>.makeStream()
    feed.yield(block)
    return (audio, { feed.finish() })
  }

  try voice.hold(.start)
  try await waitForVoice {
    voice.state.words == "Guten Tag" || voice.state.dictation.phase == .idle
  }
  try #require(voice.state.words == "Guten Tag")
  #expect(voice.state.dictation.phase == .listening)
  #expect(inserted.isEmpty)
  #expect(peer.types == ["session.update", "input_audio_buffer.append"])
  let encoded = try #require(peer.messages.last?["audio"] as? String)
  #expect(Data(base64Encoded: encoded) == block)
  try voice.hold(.stop)
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(voice.state.failure == nil)
  #expect(inserted == ["HyprVoice."])
  #expect(
    peer.types == ["session.update", "input_audio_buffer.append", "input_audio_buffer.commit"])
  #expect(peer.isClosed)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func microphoneBoundariesBecome100msChunksAndReleaseFlushesTheExactTail() async throws {
  let peer = livePeer()
  let voice = try liveRuntime(peer)
  let feed = feedLiveAudio(voice)
  var inserted = [String]()
  voice.insert = { _, words in
    inserted.append(words)
    return true
  }
  try voice.hold(.start)
  let first = Data(repeating: 3, count: 260)
  let second = Data(repeating: 7, count: 9_460)
  let last = Data(repeating: 13, count: 8)
  for bytes in [first, second, last] { feed.yield(bytes) }
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  let packets = peer.messages.compactMap {
    ($0["audio"] as? String).flatMap { Data(base64Encoded: $0) }
  }
  #expect(packets.map(\.count) == [4_800, 4_800, 128])
  #expect(packets.reduce(Data(), +) == first + second + last)
  #expect(peer.types.last == "input_audio_buffer.commit")
  #expect(inserted == ["HyprVoice."])
}

@Test(.timeLimit(.minutes(1))) @MainActor
func unexpectedSessionSettingsNeverReceiveAudio() async throws {
  for event in [
    readyForLiveAudio.replacingOccurrences(of: "gpt-live-transcribe", with: "gpt-transcribe"),
    readyForLiveAudio.replacingOccurrences(of: "24000", with: "16000"),
    readyForLiveAudio.replacingOccurrences(of: "null", with: #"{"type":"server_vad"}"#),
  ] {
    let peer = LivePeer { type in
      type == "session.update" ? [event] : [#"{"type":"error"}"#]
    }
    let voice = try liveRuntime(peer)
    try voice.hold(.start)
    try voice.hold(.stop)
    try await waitForVoice { voice.state.dictation.phase == .idle }
    #expect(voice.state.failure == .service)
    #expect(peer.types == ["session.update"])
    #expect(peer.isClosed)
  }
}
