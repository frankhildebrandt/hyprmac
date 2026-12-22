import Foundation
import HyprVoice
import Testing

@Test(.timeLimit(.minutes(1))) @MainActor
func realtimeResultsOverTheDesktopTextLimitAreNotInsertedOrCopied() async throws {
  let huge = String(repeating: "Ä", count: 65_537)
  let peer = LivePeer { type in
    switch type {
    case "session.update": [readyForLiveAudio]
    case "input_audio_buffer.commit":
      [committedTurn, finalTranscript.replacingOccurrences(of: "hyper voice", with: huge)]
    default: []
    }
  }
  let voice = try liveRuntime(peer)
  var deliveries = 0
  voice.insert = { _, _ in
    deliveries += 1
    return true
  }
  try voice.hold(.start)
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(deliveries == 0)
  #expect(voice.state.pending == nil)
  #expect(voice.state.failure == .service)
  #expect(peer.isClosed)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func realtimeRequiresAMatchingCommitEvenWhenTheCompletionArrivesFirst() async throws {
  for (events, shouldDeliver) in [
    ([finalTranscript, committedTurn], true),
    ([committedTurn, finalTranscript.replacingOccurrences(of: #""t""#, with: #""other""#)], false),
    (
      [
        previewDelta,
        #"{"type":"conversation.item.input_audio_transcription.failed","item_id":"t"}"#,
      ], false
    ),
    ([previewDelta, "broken"], false),
  ] {
    let peer = LivePeer { type in
      switch type {
      case "session.update": [readyForLiveAudio]
      case "input_audio_buffer.commit": events
      default: []
      }
    }
    let voice = try liveRuntime(peer)
    var delivered = [String]()
    voice.insert = { _, words in
      delivered.append(words)
      return true
    }
    try voice.hold(.start)
    try voice.hold(.stop)
    try await waitForVoice { voice.state.dictation.phase == .idle }
    #expect(delivered == (shouldDeliver ? ["HyprVoice."] : []))
    #expect(voice.state.failure == (shouldDeliver ? nil : .service))
    #expect(voice.state.pending == nil)
    #expect(peer.connections.count == 1)
    #expect(peer.isClosed)
  }
}

@Test(.timeLimit(.minutes(1))) @MainActor
func aSilentServerAfterReleaseCannotInsertAPreviewOrALateAnswer() async throws {
  let peer = LivePeer { type in
    switch type {
    case "session.update": [readyForLiveAudio]
    case "input_audio_buffer.append": [previewDelta]
    case "input_audio_buffer.commit": [committedTurn]
    default: []
    }
  }
  let voice = try liveRuntime(peer)
  let feed = feedLiveAudio(voice)
  voice.transcriptionLimit = .milliseconds(500)
  try voice.hold(.start)
  feed.yield(Data(repeating: 3, count: 4_800))
  try await waitForVoice { voice.state.words == "Worte" || voice.state.dictation.phase == .idle }
  try #require(voice.state.words == "Worte")
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  peer.reply(finalTranscript)
  #expect(voice.state.failure == .timeout)
  #expect(voice.state.pending == nil)
  #expect(voice.state.words.isEmpty)
  #expect(peer.isClosed)
  #expect(peer.connections.count == 1)
  #expect(peer.types.last == "input_audio_buffer.commit")
}
