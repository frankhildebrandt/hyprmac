import Foundation
import HyprDictation
import HyprVoice
import Testing

@MainActor @Suite(.timeLimit(.minutes(1))) struct FocusDiagnosticTests {
  @Test func aSelectionChangeDuringLocalConfirmationExplainsTheFailedStart() throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    let field = ContextField()
    log.voice.target = field.target
    try log.voice.execute(.start, remote: true)
    field.selection = nil
    #expect(throws: VoiceFailure.noTarget) { try log.voice.execute(.start) }
    let entry = try log.one()
    #expect(entry["stage"] as? String == "capture")
    #expect((entry["field"] as? [String: Any])?["focus"] as? String == "selectionChanged")
  }

  @Test func aMissingEditorRemainsVisibleWhenRecoveryFails() async throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    let teams = TeamsFixture()
    teams.readableWeb = false
    teams.simulate(log.voice.teams)
    log.voice.target = teams.target
    try log.voice.hold(.start)
    try await waitForVoice { log.voice.state.failure == .noTarget }
    let field = try #require(log.one()["field"] as? [String: Any])
    #expect(field["bundle"] as? String == "com.microsoft.teams2")
    #expect(field["focus"] as? String == "missingField")
  }

  @Test(arguments: [true, false])
  func losingAccessibilityDuringRecordingIsNotAFocusChange(linked: Bool) async throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    let access = DictationAccess()
    access.trusted = { true }
    access.current = { focus() }
    let desk = linked ? try await DesktopLink(access) : nil
    defer { desk?.close() }
    log.voice.link = desk?.link
    try log.voice.hold(.start)
    try await waitForVoice { log.voice.state.dictation.phase == .listening }
    log.voice.trusted = { false }
    access.trusted = { false }
    try await log.finish()
    let entry = try log.one()
    #expect(entry["outcome"] as? String == "copyOffered")
    #expect((entry["field"] as? [String: Any])?["issue"] as? String == "accessibility")
  }

  @Test(arguments: ["typing", "focusNotRestored", "restored"])
  func aBackgroundFieldExplainsWhyItDidOrDidNotGetFocus(_ expected: String) async throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    log.voice.reachable = { _ in true }
    log.voice.insert = { target, _ in
      var front: Focus?
      let loan = FocusLoan(
        original: target.focus, current: { front }, previous: { nil },
        idle: { expected == "typing" ? 0 : 1 },
        raise: { if expected == "restored" { front = $0 } })
      return await loan.paste(diagnostics: target.diagnostics) { true }
    }
    try log.voice.hold(.start)
    log.voice.target = { focus(pid: 128002) }
    try await log.finish()
    let entry = try log.one()
    let details = try #require(entry["field"] as? [String: Any])
    if expected == "restored" {
      #expect(details["focus"] as? String == "restored")
      #expect(entry["outcome"] as? String == "delivered")
    } else {
      #expect(details["issue"] as? String == expected)
      #expect(entry["outcome"] as? String == "copyOffered")
    }
  }

  @Test func aDisconnectedDesktopCannotBecomeAnUnexplainedCopyOffer() async throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    let access = DictationAccess()
    access.trusted = { true }
    access.current = { focus() }
    let desk = try await DesktopLink(access)
    defer { desk.close() }
    log.voice.attach(desk.link, disconnected: {})
    try log.voice.hold(.start)
    try await waitForVoice { log.voice.state.dictation.phase == .listening }
    try log.voice.hold(.stop)
    desk.link.close()
    try await waitForVoice { log.voice.state.dictation.phase == .idle }
    let entry = try log.one()
    #expect(entry["outcome"] as? String == "copyOffered")
    #expect((entry["field"] as? [String: Any])?["issue"] as? String == "disconnected")
  }
}
