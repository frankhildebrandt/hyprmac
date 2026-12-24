import Foundation
import HyprDictation
import HyprVoice
import Testing

@Test(.timeLimit(.minutes(1))) @MainActor
func movingFocusDuringSpeechStopsBeforeAnotherAudioChunkOrCommit() async throws {
  let peer = livePeer()
  let voice = try liveRuntime(peer)
  let feed = feedLiveAudio(voice)
  try voice.hold(.start)
  let chunk = Data(repeating: 3, count: 4_800)
  feed.yield(chunk)
  try await waitForVoice { voice.state.words == "Worte" || voice.state.dictation.phase == .idle }
  try #require(voice.state.words == "Worte")
  voice.target = { focus(pid: 128002) }
  feed.yield(chunk)
  try await waitForVoice { voice.state.words != "Worte" || voice.state.dictation.phase == .idle }
  #expect(voice.state.failure == .noTarget)
  #expect(voice.state.pending == nil)
  #expect(voice.state.dictation.phase == .idle)
  #expect(peer.types == ["session.update", "input_audio_buffer.append"])
  #expect(peer.isClosed)
  try voice.hold(.stop)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func theDesktopOwnsTheLiveFocusChecksThroughReleaseAndReceivesOnlyTheFinalText() async throws {
  let access = DictationAccess()
  var fieldsChecked = 0
  access.current = {
    fieldsChecked += 1
    return focus()
  }
  access.trusted = { true }
  let inserted = Insertions()
  access.insert = inserted.insert
  let desk = try await DesktopLink(access)
  defer { desk.close() }
  let peer = livePeer()
  let voice = try liveRuntime(peer)
  voice.trusted = { false }
  voice.target = {
    Issue.record("HyprVoice queried AX directly")
    return nil
  }
  voice.link = desk.link
  let feed = feedLiveAudio(voice)
  try voice.hold(.start)
  try await waitForVoice { voice.state.dictation.phase == .listening || voice.state.failure != nil }
  try #require(voice.state.failure == nil)
  let packet = Data(repeating: 3, count: 4_800)
  feed.yield(packet)
  try await waitForVoice { voice.state.words == "Worte" || voice.state.dictation.phase == .idle }
  try #require(voice.state.words == "Worte")
  #expect(inserted.words.isEmpty)
  feed.yield(packet)
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(
    peer.types == [
      "session.update", "input_audio_buffer.append", "input_audio_buffer.append",
      "input_audio_buffer.commit",
    ])
  #expect(fieldsChecked >= 5)
  #expect(inserted.words == ["HyprVoice."])
  #expect(voice.state.pending == nil)
  #expect(voice.state.failure == nil)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func cancellationDuringPreviewClosesTheStreamWithoutCommittingOrRetrying() async throws {
  let peer = livePeer()
  let voice = try liveRuntime(peer)
  let feed = feedLiveAudio(voice)
  try voice.hold(.start)
  feed.yield(Data(repeating: 3, count: 4_800))
  try await waitForVoice { voice.state.words == "Worte" || voice.state.dictation.phase == .idle }
  try #require(voice.state.words == "Worte")
  try voice.hold(.cancel)
  peer.reply(committedTurn)
  peer.reply(finalTranscript)
  try voice.hold(.stop)
  #expect(peer.isClosed)
  #expect(peer.connections.count == 1)
  #expect(peer.types == ["session.update", "input_audio_buffer.append"])
  #expect(voice.state.pending == nil)
  #expect(voice.state.failure == nil)
  #expect(voice.state.words.isEmpty)
  #expect(voice.state.dictation.phase == .idle)
}
