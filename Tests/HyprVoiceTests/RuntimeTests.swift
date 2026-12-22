import ApplicationServices
import Foundation
import HyprIPC
import HyprVoice
import Testing

@MainActor private func focus(secure: Bool = false, pid: pid_t = 128001) -> Target {
  let app = AXUIElementCreateApplication(pid)
  let focus = Focus(pid: pid, window: app, field: app, selection: nil, secure: secure)
  return Target(name: "Private Mail", bundle: "private.app", focus: focus, anchor: nil)
}

@MainActor func runtime() -> VoiceRuntime {
  let voice = VoiceRuntime()
  voice.target = { focus() }
  voice.capture = {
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

@Test @MainActor func releasingAHoldInsertsExactlyOnceIntoTheOriginalTarget() async throws {
  let voice = runtime()
  voice.settings = try config("app('private.app',{punctuation='sentence'})")
  var inserted = [String]()
  voice.insert = { _, words in
    inserted.append(words)
    return true
  }
  try voice.execute(.start)
  #expect(voice.state.dictation.phase == .listening)
  #expect(inserted.isEmpty)
  try voice.execute(.stop)
  #expect(voice.state.dictation.phase == .transcribing)
  let deadline = ContinuousClock.now.advanced(by: .seconds(2))
  while voice.state.dictation.phase != .idle, .now < deadline {
    try await Task.sleep(for: .milliseconds(5))
  }
  #expect(inserted == ["Geheime Nachricht."])
  #expect(voice.state.dictation.phase == .idle)
  #expect(voice.state.pending == nil)
}

@Test @MainActor func confidentialTargetsBlockCaptureAndMovedFocusOffersLocalCopyOnly() async throws
{
  let secure = runtime()
  let input = secure.capture
  var starts = 0
  secure.capture = {
    starts += 1
    return try input()
  }
  secure.target = { focus(secure: true) }
  #expect(throws: (any Error).self) { try secure.execute(.start) }
  #expect(starts == 0)
  try secure.execute(.cancel)
  let voice = runtime()
  try voice.execute(.start)
  voice.target = { focus(pid: 128002) }
  try voice.execute(.stop)
  let deadline = ContinuousClock.now.advanced(by: .seconds(2))
  while voice.state.dictation.phase != .idle, .now < deadline {
    try await Task.sleep(for: .milliseconds(5))
  }
  #expect(voice.state.pending == "Geheime Nachricht")
  var clipboard = ""
  voice.copy = {
    clipboard = $0
    return true
  }
  #expect(throws: (any Error).self) { try voice.execute(.start) }
  #expect(clipboard.isEmpty)
  try voice.execute(.copy)
  #expect(clipboard == "Geheime Nachricht")
  #expect(voice.state.pending == nil)
}

@Test @MainActor func outsideClientsCanOnlyRequestSensitiveActionsAndStatusExposesNoWords() throws {
  let voice = runtime()
  let input = voice.capture
  var starts = 0
  voice.capture = {
    starts += 1
    return try input()
  }
  let request = try voice.execute(.start, remote: true)
  #expect(request["confirmationRequired"] as? Bool == true)
  #expect(voice.state.confirmation == .start)
  #expect(starts == 0)
  try voice.execute(.start)
  #expect(starts == 1)
  try voice.execute(.stop, remote: true)
  #expect(voice.state.dictation.phase == .listening)
  #expect(voice.state.confirmation == .stop)
  try voice.execute(.cancel)
  voice.state.pending = "Geheime Nachricht"
  var copied = false
  voice.copy = { _ in
    copied = true
    return true
  }
  try voice.execute(.copy, remote: true)
  #expect(!copied)
  #expect(voice.state.confirmation == .copy)
  let status = try voice.execute(.status, remote: true)
  #expect(status["phase"] as? String == "idle")
  let json = try Wire.encode(status)
  #expect(!json.contains("Geheime"))
  #expect(!json.contains("private.app"))
  #expect(!json.contains("Private Mail"))
  try voice.execute(.cancel)
  #expect(voice.state.confirmation == nil)
}

@Test @MainActor func aLostReleaseStopsEvenASilentInputWithNoAutomaticDelivery() async throws {
  let voice = runtime()
  let (audio, feed) = AsyncThrowingStream<Data, any Error>.makeStream()
  var stopped = 0
  voice.capture = {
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
  let deadline = ContinuousClock.now.advanced(by: .seconds(1))
  while stopped == 0, .now < deadline { try await Task.sleep(for: .milliseconds(10)) }
  #expect(stopped == 1)
  #expect(voice.state.failure == .tooLong)
  #expect(voice.state.dictation.phase == .idle)
  try voice.execute(.cancel)
  #expect(stopped == 1)
}

@Test @MainActor func aMissingAppleModelStopsAppleDictationImmediately() async throws {
  let voice = runtime()
  voice.live = { _, _, _ in throw VoiceFailure.speechUnavailable }
  try voice.execute(.start)
  let deadline = ContinuousClock.now.advanced(by: .seconds(1))
  while voice.state.dictation.phase != .idle, .now < deadline {
    try await Task.sleep(for: .milliseconds(5))
  }
  #expect(voice.state.failure == .speechUnavailable)
  #expect(voice.state.dictation.phase == .idle)
  try voice.execute(.cancel)
}

@Test @MainActor func theVoiceSocketRoutesActionsWithoutExposingTheLiveText() async throws {
  let session = UUID()
  defer { try? FileManager.default.removeItem(at: Endpoint.voice.directory(session: session)) }
  let app = runtime()
  let server = try app.listen(session: session)
  defer { server.stop() }
  func request(_ action: String) async throws -> Message {
    let line = try Wire.encode([
      "jsonrpc": "2.0", "id": 8, "method": "voice." + action, "params": [:],
    ])
    let reply = try await Endpoint.voice.exchange(line, session: session)
    #expect(!reply.contains("Noch offen"))
    #expect(!reply.contains("Geheime Nachricht"))
    return try #require(Wire.decode(reply)["result"] as? Message)
  }
  let response = try await request("start")
  #expect(response["confirmationRequired"] as? Bool == true)
  #expect(app.state.confirmation == .start)
  try app.execute(.start)
  let status = try await request("status")
  #expect(status["phase"] as? String == "listening")
  _ = try await request("cancel")
  #expect(app.state.dictation.phase == .idle)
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
    voice.capture = {
      started = true
      return try input()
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
