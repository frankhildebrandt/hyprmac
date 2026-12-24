import Foundation
import HyprConfig
import HyprIPC
import HyprVoice
import Testing

@Test @MainActor func theVoiceCatalogNeverExposesHeldTextOrLocalBindings() async throws {
  let session = UUID()
  defer { try? FileManager.default.removeItem(at: Endpoint.voice.directory(session: session)) }
  let voice = runtime()
  voice.state.pending = "Pending test transcript"
  let server = try voice.listen(session: session)
  defer { server.stop() }
  let line = #"{"jsonrpc":"2.0","id":9,"method":"tools/catalog"}"#
  let reply = try await Endpoint.voice.exchange(line, session: session)
  let result = try #require(try Wire.decode(reply)["result"] as? Message)
  #expect(result["bundleIdentifier"] as? String == "de.frankhildebrandt.HyprVoice")
  #expect(reply.contains("voice.word.set"))
  #expect(!reply.contains("voice.hold"))
  #expect(!reply.contains("Pending test transcript"))
  #expect(voice.state.confirmation == nil)
}

@Test @MainActor func outsideClientsCanOnlyRequestSensitiveActionsAndStatusExposesNoWords() throws {
  let voice = runtime()
  let input = voice.capture
  var starts = 0
  voice.capture = { model in
    starts += 1
    return try input(model)
  }
  let request = try voice.execute(.start, remote: true)
  #expect(request["confirmationRequired"] as? Bool == true)
  #expect(voice.state.confirmation == .start)
  #expect(voice.state.caption(AppText(.en)).hasPrefix("An external command wants"))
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

@Test @MainActor func aChangedProfileCannotReuseConsentForAnotherModelOrLanguage() throws {
  let voice = runtime()
  try voice.execute(.start, remote: true)
  voice.settings = try config("app('private.app', {locale='fr-CA'})")
  #expect(throws: (any Error).self) { try voice.execute(.start) }
  #expect(voice.state.dictation.phase == .idle)
  try voice.execute(.cancel)
}

@Test @MainActor func decliningAnOutsideCopyRequestPreservesTheLocalTranscript() throws {
  let voice = runtime()
  voice.state.pending = "My draft"
  try voice.execute(.copy, remote: true)
  try voice.execute(.cancel)
  #expect(voice.state.confirmation == nil)
  #expect(voice.state.pending == "My draft")
  #expect(voice.state.action == .copy)
  try voice.execute(.cancel)
  #expect(!voice.state.visible)
}

@MainActor @Test func voiceUpdateStatusIsAvailableWithoutASettingsProposal() async throws {
  let session = UUID()
  defer { try? FileManager.default.removeItem(at: Endpoint.voice.directory(session: session)) }
  let app = runtime()
  let server = try app.listen(session: session)
  defer { server.stop() }
  let line = #"{"jsonrpc":"2.0","id":9,"method":"voice.update.status","params":{}}"#
  let reply = try await Endpoint.voice.exchange(line, session: session)
  let result = try #require(Wire.decode(reply)["result"] as? Message)
  #expect(result["available"] as? Bool == false)
  #expect(!app.state.visible)
}
