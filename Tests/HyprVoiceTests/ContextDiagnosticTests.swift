import ApplicationServices
import Foundation
import HyprDictation
import HyprVoice
import Testing

@MainActor @Suite(.timeLimit(.minutes(1))) struct ContextDiagnosticTests {
  @Test(arguments: ["read", "timeout", "selection", "notRequested", "ineligible"])
  func fieldContextNeverEntersTheHistoryOrBlocksDelivery(expected: String) async throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    let voice = log.voice
    let policy = expected == "notRequested" ? "local" : "cloud"
    voice.settings = try config("app('private.app', {model='openai', context='\(policy)'})")
    let field = contextField(voice, "Confidential context")
    if expected == "timeout" { field.onRead = { [unowned field] in field.elapsed += .seconds(1) } }
    if expected == "selection" { field.selection?.length = 1 }
    if expected == "ineligible" { field.attributes[kAXRoleAttribute] = "Private role" as CFString }
    voice.cloudKey = { _ in "secret-credential" }
    voice.cloudSend = { _ in (Data(#"{"text":"Private transcript"}"#.utf8), 200) }
    voice.insert = Insertions().insert
    try voice.execute(.start, remote: true)
    try voice.execute(.start)
    try voice.execute(.stop)
    try await waitForVoice { voice.state.dictation.phase == .idle }
    let entry = try log.one()
    #expect(entry["outcome"] as? String == "delivered")
    let details = try #require(entry["field"] as? [String: Any])
    #expect(details["context"] as? String == expected)
    #expect(field.queries.count == (["read", "timeout"].contains(expected) ? 1 : 0))
    if expected == "read" { #expect(details["role"] as? String == "AXTextArea") }
    let json = try String(contentsOf: log.file, encoding: .utf8)
    for secret in [
      "Confidential context", "Private role", "secret-credential", "Private transcript",
    ] {
      #expect(!json.contains(secret))
    }
  }

  @Test func aLostTargetBeforeUploadIsNotAnInsertionFailure() async throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    log.voice.settings = try config("option('model', 'openai')")
    log.voice.cloudKey = { _ in "test" }
    log.voice.cloudSend = { _ in
      Issue.record("Audio must stay on the Mac")
      return (Data(), 403)
    }
    try log.voice.hold(.start)
    log.voice.target = { focus(pid: 128002) }
    try await log.finish()
    let entry = try log.one()
    #expect(entry["failure"] as? String == "noTarget")
    #expect(entry["stage"] as? String == "processing")
    #expect(entry["insertionMs"] == nil)
    #expect((entry["field"] as? [String: Any])?["focus"] as? String == "appChanged")
  }

  @Test(arguments: [
    "metadataUnavailable", "notEditable", "disabled", "invalidLength", "selectionChanged",
    "protectedField", "timeout",
  ])
  func theReportExplainsWhyAnEditorProvidedNoContext(_ expected: String) async throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    let voice = log.voice
    voice.settings = try config("app('private.app', {model='openai', context='cloud'})")
    let field = contextField(voice, "Private context")
    switch expected {
    case "metadataUnavailable": field.attributes[kAXRoleAttribute] = nil
    case "notEditable": field.attributes["AXEditable"] = kCFBooleanFalse
    case "disabled": field.attributes[kAXEnabledAttribute] = kCFBooleanFalse
    case "invalidLength": field.attributes[kAXNumberOfCharactersAttribute] = nil
    case "selectionChanged": field.attributes[kAXSelectedTextRangeAttribute] = kCFBooleanTrue
    case "protectedField": field.attributes["AXContainsProtectedContent"] = kCFBooleanTrue
    default:
      field.result = nil
      field.onRead = { [unowned field] in field.elapsed += .seconds(1) }
    }
    voice.cloudKey = { _ in "test" }
    voice.cloudSend = { _ in (Data(#"{"text":"Done"}"#.utf8), 200) }
    voice.insert = Insertions().insert
    try voice.hold(.start)
    try await log.finish()
    let entry = try log.one()
    #expect((entry["field"] as? [String: Any])?["context"] as? String == expected)
    #expect(field.queries.count == (expected == "timeout" ? 1 : 0))
    #expect(entry["outcome"] as? String == "delivered")
  }

  @Test func neitherAnInvalidBundleNorAnArbitraryFailureDescriptionIsRecorded() throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    let field = ContextField()
    field.bundle = "Invalid bundle\nwith secret data"
    log.voice.target = field.target
    log.voice.capture = { _ in
      throw NSError(
        domain: "private.error", code: 123,
        userInfo: [
          NSLocalizedDescriptionKey: "Leaked error text"
        ])
    }
    #expect(throws: (any Error).self) { try log.voice.hold(.start) }
    let record = try log.one()
    #expect(record["outcome"] as? String == "failed")
    #expect((record["field"] as? [String: Any])?["bundle"] == nil)
    let json = try String(contentsOf: log.file, encoding: .utf8)
    #expect(!json.contains("secret data") && !json.contains("private.error"))
    #expect(!json.contains("Leaked error text"))
  }
}
