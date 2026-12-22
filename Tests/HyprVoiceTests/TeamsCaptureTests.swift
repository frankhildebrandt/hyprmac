import Foundation
import HyprDictation
import HyprIPC
import HyprVoice
import Testing

@Test(.timeLimit(.minutes(1))) @MainActor
func standaloneVoiceUsesTheRecoveredTeamsEditorForTheWholeHold() async throws {
  let teams = TeamsFixture()
  let voice = runtime()
  teams.simulate(voice.teams)
  voice.target = teams.target
  var delivered = [String]()
  voice.insert = { target, text in
    #expect(target.focus.matches(teams.target().focus))
    #expect(teams.enhanced && teams.webEnhanced)
    delivered.append(text)
    return true
  }
  try voice.hold(.start)
  try await waitForVoice { voice.state.dictation.phase == .listening || voice.state.failure != nil }
  #expect(voice.state.target?.identified == true)
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(delivered == ["Geheime Nachricht"])
  #expect(voice.state.failure == nil)
  #expect(voice.state.pending == nil)
  #expect(teams.changes == [true, false])
  #expect(!teams.webEnhanced)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func standaloneLosingTheTeamsFieldBeforeLocalConfirmationRestoresAccessibility() async throws {
  let teams = TeamsFixture()
  let voice = runtime()
  teams.simulate(voice.teams)
  voice.target = teams.target
  voice.capture = { _ in
    Issue.record("A different target must not open the microphone")
    throw VoiceFailure.microphone
  }
  try voice.execute(.start, remote: true)
  try await waitForVoice { voice.state.confirmation == .start || voice.state.failure != nil }
  try #require(voice.state.confirmation == .start)
  voice.target = { focus() }
  #expect(throws: VoiceFailure.noTarget) { try voice.execute(.start) }
  #expect(voice.state.dictation.phase == .idle)
  #expect(!teams.enhanced && !teams.webEnhanced)
}

@Test(.timeLimit(.minutes(1)), arguments: [true, false]) @MainActor
func releasingDuringTeamsRecoveryDoesNotRecordOrLeaveAccessibilityOn(linked: Bool) async throws {
  let directory = Endpoint.desktop.directory(session: UUID())
  defer { try? FileManager.default.removeItem(at: directory) }
  let voice = runtime()
  let desktop = DictationAccess()
  let teams = TeamsFixture()
  teams.simulate(linked ? desktop.teams : voice.teams)
  desktop.trusted = { true }
  desktop.current = {
    teams.ready = false
    return teams.target()
  }
  var server: DictationService?
  if linked {
    server = try DictationService(directory: directory, access: desktop, verify: { _ in true })
    voice.link = try await VoiceLink.connect(
      directory: directory, rightOption: false, verify: { _ in true })
    voice.trusted = { false }
  } else {
    voice.target = desktop.current
  }
  defer {
    voice.link?.close()
    server?.stop()
  }
  voice.capture = { _ in
    Issue.record("A released hold must not start a recording")
    throw VoiceFailure.microphone
  }
  try voice.hold(.start)
  try await waitForVoice { teams.enhanced }
  try voice.hold(.stop)
  desktop.current = teams.target
  teams.ready = true
  try await waitForVoice { !teams.enhanced && !teams.webEnhanced }
  #expect(voice.state.failure == nil)
  #expect(voice.state.dictation.phase == .idle)
  #expect(teams.changes == [true, false])
}

@Test(.timeLimit(.minutes(1))) @MainActor
func reloadingWhileWaitingForConfirmationReleasesTheTeamsEditor() async throws {
  let teams = TeamsFixture()
  let voice = runtime()
  teams.simulate(voice.teams)
  voice.target = teams.target
  try voice.execute(.start, remote: true)
  try await waitForVoice { voice.state.confirmation == .start }
  try voice.execute(.reload)
  #expect(voice.state.confirmation == nil)
  #expect(teams.changes == [true, false])
  #expect(!teams.enhanced && !teams.webEnhanced)
}

@Test(.timeLimit(.minutes(1)), arguments: [true, false]) @MainActor
func desktopRechecksTheRecoveredTeamsEditorBeforeCloudTranscription(loseFocus: Bool) async throws {
  let directory = Endpoint.desktop.directory(session: UUID())
  defer { try? FileManager.default.removeItem(at: directory) }
  let desktop = DictationAccess()
  let teams = TeamsFixture()
  teams.simulate(desktop.teams)
  desktop.trusted = { true }
  desktop.current = teams.target
  var delivered: [String] = []
  desktop.insert = { field, words in
    #expect(teams.enhanced && teams.webEnhanced)
    #expect(field.focus.matches(teams.target().focus))
    delivered.append(words)
    return true
  }
  let server = try DictationService(directory: directory, access: desktop, verify: { _ in true })
  defer { server.stop() }
  let voice = runtime()
  voice.trusted = { false }
  voice.link = try await VoiceLink.connect(
    directory: directory, rightOption: false, verify: { _ in true })
  defer { voice.link?.close() }
  voice.settings = try config("app('com.microsoft.teams2', {model='openai', locale='de-DE'})")
  voice.cloudKey = { provider in
    #expect(provider == .openai)
    return "fake-test-key"
  }
  voice.cloudSend = { _ in
    #expect(!loseFocus)
    return (Data(#"{"text":"Guten Morgen"}"#.utf8), 200)
  }
  try voice.hold(.start)
  try await waitForVoice { voice.state.dictation.phase == .listening || voice.state.failure != nil }
  try #require(voice.state.target?.name == "Teams")
  #expect(voice.state.profile?.model == .openai)
  if loseFocus { desktop.current = { focus() } }
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle && !teams.enhanced }
  #expect(delivered == (loseFocus ? [] : ["Guten Morgen"]))
  #expect(voice.state.failure == (loseFocus ? .noTarget : nil))
  #expect(!teams.webEnhanced)
}
