import Foundation
import HyprVoice
import Synchronization
import Testing

@Test @MainActor func onlyTheFinalLocalResultIsFormattedAfterRelease() async throws {
  let prefs = try config(
    """
    replace("*", "hyper voice", "HyprVoice")
    app("editor", {punctuation="trim", locale="de-DE"})
    """)
  let previews = Mutex<[String]>([])
  let take = SpeechTake(
    profile: prefs.profile(for: "editor"),
    live: { audio, locale, publish in
      #expect(locale == "de-DE")
      for await _ in audio { publish("vorläufig") }
      return "Hyper Voice."
    }, partial: { text in previews.withLock { $0.append(text) } },
    unavailable: { _ in
      Issue.record("Local preview failed")
    })
  let level = try take.append(Data([0, 60]))
  #expect(level > 0)
  let result = try await take.finish { _, _ in
    Issue.record("Apple must never invoke another provider")
    return "Wrong provider"
  }
  #expect(previews.withLock { $0 } == ["vorläufig"])
  #expect(result == "HyprVoice")
}

@Test @MainActor func theChosenFinalProviderCanWorkWithoutAppleAssetsAndRunsOnlyOnce() async throws
{
  let prefs = try config("app('mail',{model='parakeet',punctuation='sentence'})")
  let calls = Mutex(0)
  let take = SpeechTake(
    profile: prefs.profile(for: "mail"),
    live: { _, _, _ in
      throw VoiceFailure.speechUnavailable
    }, partial: { _ in }, unavailable: { _ in })
  _ = try take.append(Data([0, 60]))
  let result = try await take.finish { wave, profile in
    calls.withLock { $0 += 1 }
    #expect(wave.prefix(4) == Data("RIFF".utf8))
    #expect(profile.model == .parakeet)
    return "Erledigt"
  }
  #expect(result == "Erledigt.")
  await #expect(throws: CancellationError.self) {
    try await take.finish { _, _ in
      calls.withLock { $0 += 1 }
      return ""
    }
  }
  #expect(calls.withLock { $0 } == 1)
}

@Test @MainActor func cancellationAndSilenceNeverInvokeTheCloudAdapter() async throws {
  let prefs = try config("option('model','openai')")
  for cancel in [true, false] {
    let take = SpeechTake(
      profile: prefs.profile(for: "any"),
      live: { _, _, _ in
        return "No speech"
      }, partial: { _ in }, unavailable: { _ in })
    _ = try take.append(cancel ? Data([0, 60]) : Data(count: 320))
    let unexpected: @Sendable (Data, VoiceProfile) async throws -> String = { _, _ in
      Issue.record("No audio should be sent")
      return ""
    }
    if cancel {
      take.cancel()
      await #expect(throws: CancellationError.self) { try await take.finish(using: unexpected) }
    } else {
      let text = try await take.finish(using: unexpected)
      #expect(text.isEmpty)
    }
    #expect(throws: CancellationError.self) { try take.append(Data([0, 50])) }
  }
}

private var streamingProfile: VoiceProfile {
  var profile = VoiceSettings().profile(for: "")
  profile.model = .openaiLive
  return profile
}

@Test @MainActor func theRealtimeTakePermitsFiveMinutesAtTheHigherSampleRate() async throws {
  let take = SpeechTake(
    profile: streamingProfile, live: { _, _, _ in "" }, partial: { _ in }, unavailable: { _ in })
  defer { take.cancel() }
  let twoSeconds = Data(count: 2 * 24_000 * 2)
  for _ in 0..<150 {
    _ = try take.append(twoSeconds)
    await Task.yield()
  }
  #expect(throws: VoiceFailure.tooLong) { try take.append(Data([0, 60])) }
}

@Test @MainActor func theRealtimeTranscriptUsesTheSameStreamForPreviewAndFinalText() async throws {
  let take = SpeechTake(
    profile: streamingProfile,
    live: { audio, _, _ in
      var bytes = Data()
      for await frame in audio { bytes.append(frame) }
      #expect(bytes == Data([0, 60]))
      return "Live"
    }, partial: { _ in }, unavailable: { _ in })
  _ = try take.append(Data([0, 60]))
  let result = try await take.finish { _, _ in
    Issue.record("Streaming must not upload a file after release")
    return "File"
  }
  #expect(result == "Live")
}

@Test @MainActor func theRealtimeQueueStopsInsteadOfDroppingAudioWhenTheNetworkStalls() throws {
  let take = SpeechTake(
    profile: streamingProfile, live: { _, _, _ in "" }, partial: { _ in }, unavailable: { _ in })
  defer { take.cancel() }
  let frame = Data(repeating: 3, count: 320)
  for _ in 0..<256 { _ = try take.append(frame) }
  #expect(throws: VoiceFailure.service) { try take.append(frame) }
}
