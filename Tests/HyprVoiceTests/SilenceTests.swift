import Foundation
import HyprVoice
import Testing

@Test(.timeLimit(.minutes(1))) @MainActor
func silenceDoesNotRequireTheOriginalCloudTargetToStillBeFocused() async throws {
  let voice = runtime()
  voice.settings = try config("option('model', 'openai')")
  voice.cloudKey = { "fake-test-key" }
  voice.cloudSend = { _ in
    Issue.record("Silence must stay local")
    return (Data(), 403)
  }
  voice.capture = {
    let (audio, feed) = AsyncThrowingStream<Data, any Error>.makeStream()
    feed.yield(Data(count: 320))
    return (audio, { feed.finish() })
  }
  try voice.hold(.start)
  voice.target = { nil }
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(!voice.state.visible)
  #expect(voice.state.failure == nil)
}

@Test(.timeLimit(.minutes(1)), arguments: ["", " \n\t "]) @MainActor
func anEmptyTranscriptDiscardsThePreviewAndDismissesTheOverlay(result: String) async throws {
  let voice = runtime()
  voice.live = { audio, _, publish in
    for await _ in audio { publish("Vorläufig") }
    return result
  }
  try voice.execute(.start)
  try await waitForVoice { voice.state.words == "Vorläufig" }
  try voice.execute(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(!voice.state.visible)
  #expect(voice.state.failure == nil)
  #expect(voice.state.words.isEmpty)
  #expect(voice.state.action == nil)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func eachSilentHoldDismissesTheOverlayOnRelease() async throws {
  let voice = runtime()
  for samples in [Data(), Data(count: 320)] {
    voice.capture = {
      let (audio, feed) = AsyncThrowingStream<Data, any Error>.makeStream()
      if !samples.isEmpty { feed.yield(samples) }
      return (audio, { feed.finish() })
    }
    try voice.hold(.start)
    try #require(voice.state.visible)
    try voice.hold(.stop)
    try await waitForVoice { voice.state.dictation.phase == .idle }
    #expect(!voice.state.visible)
    #expect(voice.state.failure == nil)
    #expect(voice.state.pending == nil)
  }
}
