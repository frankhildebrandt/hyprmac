import Foundation
import HyprVoice
import Testing

@Test(.timeLimit(.minutes(1)), arguments: ["apple-dictation", "apple", "openai-live"])
@MainActor func onlyAppleDictationReceivesTrailingSilence(_ model: String) async throws {
  let profile = try config("option('model', '\(model)')").profile(for: "editor")
  let samples = Data([0, 60])
  let take = SpeechTake(
    profile: profile,
    live: { audio, _, _ in
      var received = Data()
      for await bytes in audio { received.append(bytes) }
      let silence = model == "apple-dictation" ? Data(count: 8_000) : Data()
      #expect(received == samples + silence)
      return "Done"
    }, partial: { _ in }, unavailable: { _ in })
  _ = try take.append(samples)
  let result = try await take.finish { _, _ in
    Issue.record("Unexpected second pass")
    return ""
  }
  #expect(result == "Done")
}

private let endingAudio = ProcessInfo.processInfo.environment["HYPRVOICE_DICTATION_END_AUDIO"]

/// The synthesized sentence ends immediately after “testen”. Do not wait after the last buffer.
@Test(.enabled(if: endingAudio != nil), .timeLimit(.minutes(1))) @MainActor
func appleDictationFinishesTheLastWordOnRelease() async throws {
  let path = try #require(endingAudio)
  let recording = try portions(of: path)
  let voice = runtime()
  voice.settings = try config(#"app("private.app", {model="apple-dictation", locale="de-DE"})"#)
  let (audio, feed) = AsyncThrowingStream<Data, any Error>.makeStream()
  voice.capture = { _ in (audio, { feed.finish() }) }
  let inserted = Insertions()
  voice.insert = inserted.insert
  try voice.hold(.start)
  defer { try? _ = voice.execute(.cancel) }
  for portion in recording.dropLast() {
    feed.yield(portion)
    try await Task.sleep(for: .milliseconds(95))
  }
  try feed.yield(#require(recording.last))
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(voice.state.failure == nil)
  try #require(inserted.words.count == 1)
  #expect(inserted.words[0].contains("heute noch testen"))
}
