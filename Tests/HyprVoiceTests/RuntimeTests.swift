import ApplicationServices
import Foundation
import HyprDictation
import HyprIPC
import HyprVoice
import Observation
import Testing

@MainActor func waitForVoice(_ ready: @escaping @MainActor @Sendable () -> Bool) async throws {
  let changes = Observations { ready() }
  for await reached in changes where reached { return }
  throw CancellationError()
}

@MainActor func focus(secure: Bool = false, pid: pid_t = 128001) -> Target {
  let app = AXUIElementCreateApplication(pid)
  let focus = Focus(pid: pid, window: app, field: app, selection: nil, secure: secure)
  return Target(name: "Private Mail", bundle: "private.app", focus: focus, anchor: nil)
}

/// Records the inserted text instead of writing it into an app.
@MainActor final class Insertions {
  private(set) var words: [String] = []

  func insert(_: Target, _ text: String) async -> Bool {
    words.append(text)
    return true
  }
}

@MainActor func runtime() -> VoiceRuntime {
  let voice = VoiceRuntime()
  voice.trusted = { true }
  voice.target = { focus() }
  voice.reachable = { _ in false }
  voice.capture = { _ in
    let (audio, feed) = AsyncThrowingStream<Data, any Error>.makeStream()
    feed.yield(Data([0, 60]))
    return (audio, { feed.finish() })
  }
  voice.live = { audio, _, publish in
    for try await _ in audio { publish("Noch offen") }
    return "Geheime Nachricht"
  }
  voice.insert = { _, _ in
    Issue.record("Unexpected insertion")
    return false
  }
  return voice
}

@Test(.timeLimit(.minutes(1))) @MainActor
func releasingAHoldInsertsExactlyOnceIntoTheOriginalTarget() async throws {
  let voice = runtime()
  voice.settings = try config("app('private.app',{punctuation='sentence'})")
  let inserted = Insertions()
  voice.insert = inserted.insert
  try voice.execute(.start)
  #expect(voice.state.dictation.phase == .listening)
  #expect(inserted.words.isEmpty)
  try voice.execute(.stop)
  #expect(voice.state.dictation.phase == .transcribing)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(inserted.words == ["Geheime Nachricht."])
  #expect(voice.state.pending == nil)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func aLostReleaseStopsEvenASilentInputWithNoAutomaticDelivery() async throws {
  let voice = runtime()
  let (audio, feed) = AsyncThrowingStream<Data, any Error>.makeStream()
  var stopped = 0
  voice.capture = { _ in
    (
      audio,
      {
        stopped += 1
        feed.finish()
      }
    )
  }
  voice.limit = .milliseconds(50)
  try voice.execute(.start)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(stopped == 1)
  #expect(voice.state.failure == .tooLong)
  try voice.execute(.cancel)
  #expect(stopped == 1)
}

@Test(.timeLimit(.minutes(1))) @MainActor func aMissingAppleModelStopsAppleDictationImmediately()
  async throws
{
  let voice = runtime()
  voice.live = { _, _, _ in throw VoiceFailure.speechUnavailable }
  try voice.execute(.start)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(voice.state.failure == .speechUnavailable)
  try voice.execute(.cancel)
}

@Test @MainActor func overlayOffersOnlyTheNextSafeAction() throws {
  let app = runtime()
  let view = app.state
  #expect(!view.visible)
  try app.execute(.start, remote: true)
  #expect(view.visible)
  #expect(view.action == .start)
  try app.execute(.start)
  #expect(view.action == .stop)
  let id = try #require(view.dictation.id)
  view.dictation.update("Noch offen", for: id)
  #expect(view.words == "Noch offen")
  try app.execute(.stop)
  #expect(view.visible)
  #expect(view.action == nil)
  try app.execute(.cancel)
  view.pending = "Zum Kopieren"
  #expect(view.action == .copy)
  #expect(view.words == "Zum Kopieren")
  try app.execute(.cancel)
  #expect(!view.visible)
  view.failure = .microphone
  #expect(view.visible)
  #expect(view.action == .settings)
}

@Test @MainActor func missingLocalModelsFailBeforeOpeningTheMicrophone() throws {
  for provider in ["whisper", "parakeet", "external"] {
    let voice = runtime()
    let input = voice.capture
    var started = false
    voice.capture = { model in
      started = true
      return try input(model)
    }
    voice.settings = try config("option('model','\(provider)')")
    #expect(throws: VoiceFailure.missingModel) { try voice.execute(.start) }
    #expect(!started)
    try voice.execute(.cancel)
  }
}

@Test @MainActor func releasingAnUnownedHoldNeverFinishesAMenuRecording() throws {
  let voice = runtime()
  try voice.execute(.start)
  try voice.hold(.start)
  try voice.hold(.stop)
  #expect(voice.state.dictation.phase == .listening)
  try voice.execute(.cancel)
  try voice.hold(.start)
  try voice.execute(.cancel)
  try voice.execute(.start)
  try voice.hold(.cancel)
  #expect(voice.state.dictation.phase == .listening)
  try voice.execute(.cancel)
  try voice.hold(.start)
  try voice.hold(.stop)
  #expect(voice.state.dictation.phase == .transcribing)
  try voice.execute(.cancel)
}
