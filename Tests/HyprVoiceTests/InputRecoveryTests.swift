import Foundation
import HyprVoice
import Observation
import Testing

@MainActor @Observable private final class InputProbe {
  var attempts = 0
  var stops = [Int]()
  var inserted = [String]()

  func attach(to voice: VoiceRuntime, failures: [VoiceFailure]) {
    voice.capture = { _ in
      self.attempts += 1
      let index = self.attempts
      let (audio, feed) = AsyncThrowingStream<Data, any Error>.makeStream()
      if index <= failures.count {
        feed.finish(throwing: failures[index - 1])
      } else {
        feed.yield(Data([0, 60]))
      }
      return (
        audio,
        {
          self.stops.append(index)
          feed.finish()
        }
      )
    }
    voice.insert = { _, words in
      self.inserted.append(words)
      return true
    }
  }
}

@Test(.timeLimit(.minutes(1))) @MainActor
func twoTransientInputFailuresRecoverOnTheSameHoldWithoutTouchingPlaybackTwice() async throws {
  let voice = runtime()
  let input = InputProbe()
  let speaker = PlaybackSpeaker()
  voice.playback.output = { speaker }
  input.attach(to: voice, failures: [.microphone, .invalidAudio])
  try voice.hold(.start)
  let id = try #require(voice.state.dictation.id)
  try await waitForVoice { voice.state.words == "Noch offen" || voice.state.failure != nil }
  #expect(input.attempts == 3)
  #expect(input.stops == [1, 2])
  #expect(voice.state.dictation.id == id)
  #expect(voice.state.failure == nil)
  #expect(speaker.writes == [0.2])
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(input.inserted == ["Geheime Nachricht"])
  #expect(input.stops == [1, 2, 3])
  #expect(!voice.state.visible)
  #expect(speaker.writes == [0.2, 0.5])
}

@Test(.timeLimit(.minutes(1)), arguments: [Data(), Data(count: 320)]) @MainActor
func noSignalAfterAnInterruptionDoesNotInsertHalfASentence(recovery: Data) async throws {
  let voice = runtime()
  let input = InputProbe()
  voice.capture = { _ in
    input.attempts += 1
    let (audio, feed) = AsyncThrowingStream<Data, any Error>.makeStream()
    if input.attempts == 1 {
      feed.yield(Data([0, 60]))
      feed.finish(throwing: VoiceFailure.invalidAudio)
    } else if !recovery.isEmpty {
      feed.yield(recovery)
    }
    return (audio, { feed.finish() })
  }
  voice.insert = { _, words in
    input.inserted.append(words)
    return true
  }
  try voice.hold(.start)
  try await waitForVoice { input.attempts == 2 || voice.state.failure != nil }
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(input.attempts == 2)
  #expect(input.inserted.isEmpty)
  #expect(!voice.state.visible)
  #expect(voice.state.failure == nil)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func recoveredLiveDictationKeepsOneConnectionAndEachAudioBlockExactlyOnce() async throws {
  let peer = livePeer()
  let voice = try liveRuntime(peer)
  let input = InputProbe()
  let before = Data(repeating: 57, count: 4_800)
  let after = Data(repeating: 92, count: 4_800)
  voice.capture = { model in
    #expect(model == .openaiLive)
    input.attempts += 1
    let index = input.attempts
    let (audio, feed) = AsyncThrowingStream<Data, any Error>.makeStream()
    feed.yield(index == 1 ? before : after)
    if index == 1 { feed.finish(throwing: VoiceFailure.microphone) }
    return (
      audio,
      {
        input.stops.append(index)
        feed.finish()
      }
    )
  }
  voice.insert = { _, words in
    input.inserted.append(words)
    return true
  }
  try voice.hold(.start)
  try await waitForVoice {
    voice.state.words == "WorteWorte" || voice.state.dictation.phase == .idle
  }
  #expect(input.inserted.isEmpty)
  #expect(peer.connections.count == 1)
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(
    peer.types == [
      "session.update", "input_audio_buffer.append", "input_audio_buffer.append",
      "input_audio_buffer.commit",
    ])
  #expect(
    peer.messages.compactMap { $0["audio"] as? String } == [
      before.base64EncodedString(), after.base64EncodedString(),
    ])
  #expect(input.inserted == ["HyprVoice."])
  #expect(input.attempts == 2)
  #expect(input.stops == [1, 2])
  #expect(peer.isClosed)
  #expect(!voice.state.visible)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func onlyTheThirdInputFailureSurfacesAndTheNextHoldStartsFresh() async throws {
  let voice = runtime()
  let input = InputProbe()
  input.attach(to: voice, failures: [.invalidAudio, .microphone, .invalidAudio])
  var failedOn = [Int]()
  voice.changed = { [weak voice] in
    if voice?.state.failure != nil { failedOn.append(input.attempts) }
  }
  try voice.hold(.start)
  try await waitForVoice { voice.state.dictation.phase == .idle || input.attempts > 3 }
  #expect(input.attempts == 3)
  #expect(failedOn == [3])
  #expect(input.stops == [1, 2, 3])
  #expect(input.inserted.isEmpty)
  #expect(voice.state.failure == .invalidAudio)
  #expect(voice.state.visible)
  try voice.hold(.stop)
  try voice.hold(.start)
  try await waitForVoice { voice.state.words == "Noch offen" }
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(input.attempts == 4)
  #expect(input.inserted == ["Geheime Nachricht"])
  #expect(!voice.state.visible)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func releaseBetweenAttemptsPreventsOpeningAnotherMicrophone() async throws {
  let voice = runtime()
  let input = InputProbe()
  input.attach(to: voice, failures: [.invalidAudio])
  let speaker = PlaybackSpeaker()
  voice.playback.output = { speaker }
  try voice.hold(.start)
  try await waitForVoice { !input.stops.isEmpty }
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(input.attempts == 1)
  #expect(input.stops == [1])
  #expect(speaker.writes == [0.2, 0.5])
  #expect(input.inserted.isEmpty)
  #expect(!voice.state.visible)
}
