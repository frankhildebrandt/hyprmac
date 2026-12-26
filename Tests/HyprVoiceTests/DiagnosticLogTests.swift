import Foundation
import HyprDictation
import HyprVoice
import Testing

@MainActor @Suite(.timeLimit(.minutes(1))) struct DiagnosticLogTests {
  @Test func aSuccessfulHoldLeavesOneContentFreeRecordAndNoNewPublicStatus() async throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    let voice = log.voice
    voice.insert = Insertions().insert
    try voice.hold(.start)
    try await log.finish()
    let entry = try log.one()
    #expect(entry["outcome"] as? String == "delivered")
    #expect(entry["access"] as? String == "local")
    #expect(entry["stage"] as? String == "insertion")
    let date = try #require(entry["startedAt"] as? String)
    #expect(ISO8601DateFormatter().date(from: date) != nil)
    for key in ["durationMs", "processingMs", "insertionMs"] {
      #expect(try #require(entry[key] as? Int) >= 0)
    }
    let field = try #require(entry["field"] as? [String: Any])
    #expect(field["bundle"] as? String == "private.app")
    #expect(field["focus"] as? String == "matched")
    let json = try String(contentsOf: log.file, encoding: .utf8)
    for secret in ["Private Mail", "Geheime Nachricht", "Noch offen", "128001"] {
      #expect(!json.contains(secret))
    }
    let status = try voice.execute(.status, remote: true)
    #expect(Set(status.keys) == ["phase", "pendingCopy", "confirmationRequired"])
  }

  @Test func refusalsBeforeRecordingAndCancellationAreDistinct() throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    let voice = log.voice
    voice.trusted = { false }
    #expect(throws: VoiceFailure.accessibility) { try voice.hold(.start) }
    voice.trusted = { true }
    voice.target = { nil }
    #expect(throws: VoiceFailure.noTarget) { try voice.hold(.start) }
    voice.target = { focus(secure: true) }
    #expect(throws: VoiceFailure.protectedField) { try voice.hold(.start) }
    voice.target = { focus() }
    try voice.hold(.start)
    try voice.hold(.cancel)
    let entries = try log.entries()
    #expect(
      entries.compactMap { $0["failure"] as? String } == [
        "accessibility", "noTarget", "protectedField",
      ])
    #expect(
      entries.compactMap { $0["outcome"] as? String } == [
        "failed", "failed", "failed", "cancelled",
      ])
    #expect(
      entries.compactMap { $0["stage"] as? String } == [
        "capture", "capture", "capture", "recording",
      ])
    #expect((entries[2]["field"] as? [String: Any])?["bundle"] == nil)
  }

  @Test func oneAttemptSurvivesManualCopyAfterTheSelectionChanges() async throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    let field = ContextField()
    log.voice.target = field.target
    try log.voice.hold(.start)
    field.selection = NSRange(location: 98765, length: 1)
    try await log.finish()
    #expect(log.voice.state.pending != nil)
    log.voice.copy = { _ in true }
    try log.voice.execute(.copy)
    let entry = try log.one()
    #expect(entry["outcome"] as? String == "copyOffered")
    #expect((entry["field"] as? [String: Any])?["focus"] as? String == "selectionChanged")
    #expect(try !String(contentsOf: log.file, encoding: .utf8).contains("98765"))
  }

  @Test func silenceAndATimeLimitAreNotPasteFailures() async throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    let voice = log.voice
    voice.live = { audio, _, _ in
      for try await _ in audio {}
      return ""
    }
    try voice.hold(.start)
    try await log.finish()
    voice.limit = .milliseconds(30)
    try voice.hold(.start)
    try await waitForVoice { voice.state.dictation.phase == .idle }
    try voice.execute(.cancel)
    let entries = try log.entries()
    #expect(entries.compactMap { $0["outcome"] as? String } == ["empty", "failed"])
    #expect(entries.compactMap { $0["stage"] as? String } == ["processing", "recording"])
    #expect(entries.compactMap { $0["failure"] as? String } == ["tooLong"])
    #expect(entries.allSatisfy { $0["insertionMs"] == nil })
  }

  @Test func onlyTheLastHundredAttemptsSurviveARestartInAnOwnerOnlyFile() throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    let field = ContextField()
    log.voice.target = field.target
    for index in 0...101 {
      if index == 92 {
        log.voice.diagnostics?.flush()
        log.voice.diagnostics = VoiceDiagnostics(directory: log.directory)
      }
      field.bundle = "example.app\(index)"
      try log.voice.hold(.start)
      try log.voice.hold(.cancel)
    }
    let names = try log.entries().compactMap {
      ($0["field"] as? [String: Any])?["bundle"] as? String
    }
    #expect(names == (2...101).map { "example.app\($0)" })
    let attributes = try FileManager.default.attributesOfItem(atPath: log.file.path)
    #expect(attributes[.posixPermissions] as? Int == 0o600)
  }

  @Test func aSymlinkCannotRedirectTheLogOrPreventInsertion() async throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    let other = log.directory.appending(path: "other")
    try Data("unchanged".utf8).write(to: other)
    try FileManager.default.createSymbolicLink(at: log.file, withDestinationURL: other)
    let inserted = Insertions()
    log.voice.insert = inserted.insert
    try log.voice.hold(.start)
    try await log.finish()
    log.voice.diagnostics?.flush()
    #expect(try String(contentsOf: other, encoding: .utf8) == "unchanged")
    #expect(try log.file.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink == true)
    #expect(inserted.words.count == 1)
  }
}
