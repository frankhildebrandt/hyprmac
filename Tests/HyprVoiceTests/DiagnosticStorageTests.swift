import Foundation
import HyprVoice
import Observation
import Testing

@MainActor struct DiagnosticStorageTests {
  @Test func aLogWriteDoesNotReloadTheDictionaryOrContextRules() async throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    let setup = VoiceSetup(dictionaryFile: log.directory.appending(path: "dictionary.json"))
    let dictionary = try setup.watchDictionary()
    let contexts = try setup.watchContexts()
    defer {
      dictionary.stop()
      contexts.stop()
    }
    withObservationTracking {
      _ = setup.dictionary.words
      _ = setup.contexts.modes
    } onChange: {
      Issue.record("Writing diagnostics refreshed unrelated settings")
    }
    try log.voice.hold(.start)
    try log.voice.hold(.cancel)
    _ = try log.one()
    try await Task.sleep(for: .milliseconds(500))
  }

  @Test func anUnsafeRuleFileInTheSameDirectoryStillTriggersValidation() async throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    let file = log.directory.appending(path: "dictionary.json")
    let setup = VoiceSetup(dictionaryFile: file)
    let watch = try setup.watchDictionary()
    defer { watch.stop() }
    try FileManager.default.createSymbolicLink(at: file, withDestinationURL: log.file)
    for _ in 0..<80 where !setup.dictionary.invalid {
      try await Task.sleep(for: .milliseconds(25))
    }
    #expect(setup.dictionary.invalid)
  }

  @Test(arguments: ["", "[{", "null"])
  func aTruncatedPrivateFileCanStartOver(_ initial: String) throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    try Data(initial.utf8).write(to: log.file)
    try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: log.file.path)
    try log.voice.hold(.start)
    try log.voice.hold(.cancel)
    #expect(try log.one()["outcome"] as? String == "cancelled")
  }

  @Test func oldEntriesCannotIntroduceFreeTextThroughTheBundleOrUnknownKeys() throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    try log.voice.hold(.start)
    try log.voice.hold(.cancel)
    var entry = try log.one()
    var field = try #require(entry["field"] as? [String: Any])
    field["bundle"] = "Private message"
    field["text"] = "Private context"
    entry["field"] = field
    try JSONSerialization.data(withJSONObject: [entry]).write(to: log.file)
    try log.voice.hold(.start)
    try log.voice.hold(.cancel)
    #expect(try log.one()["outcome"] as? String == "cancelled")
    #expect(try !String(contentsOf: log.file, encoding: .utf8).contains("Private"))
  }

  @Test(arguments: [true, false])
  func aSharedDirectoryOrFileDisablesWritesButNeverBlocksDelivery(directory: Bool) async throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    try Data("unchanged".utf8).write(to: log.file)
    let files = FileManager.default
    try files.setAttributes(
      [.posixPermissions: directory ? 0o600 : 0o644], ofItemAtPath: log.file.path)
    if directory {
      try files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: log.directory.path)
    }
    let inserted = Insertions()
    log.voice.insert = inserted.insert
    try log.voice.hold(.start)
    try await log.finish()
    log.voice.diagnostics?.flush()
    #expect(try String(contentsOf: log.file, encoding: .utf8) == "unchanged")
    #expect(inserted.words.count == 1)
  }
}
