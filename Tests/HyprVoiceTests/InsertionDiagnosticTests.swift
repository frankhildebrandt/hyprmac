import AppKit
import HyprDictation
import HyprVoice
import Testing

@MainActor @Suite(.timeLimit(.minutes(1))) struct InsertionDiagnosticTests {
  @Test(arguments: ["confirmed", "unchanged", "noCaret", "unexpectedCaret", "focusChanged"])
  func theLastCaretCheckExplainsAnEditorPasteWithoutLoggingText(_ expected: String) async throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    let field = ContextField()
    let original = field.target().focus
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    try #require(board.setString("Private clipboard", forType: .string))
    var sent = 0
    log.voice.target = field.target
    log.voice.insert = { target, words in
      await Paste.intoEditor(
        words, on: board, original: original, current: { field.target().focus },
        diagnostics: target.diagnostics,
        press: {
          sent += 1
          switch expected {
          case "confirmed": field.selection?.location += words.utf16.count
          case "noCaret": field.selection = nil
          case "unexpectedCaret": field.selection?.location += 1
          case "focusChanged": field.field = nil
          default: break
          }
          return .success
        },
        shortcut: {
          Issue.record("Unexpected second paste")
          return false
        })
    }
    try log.voice.hold(.start)
    try await log.finish()
    let entry = try log.one()
    let details = try #require(entry["field"] as? [String: Any])
    #expect(entry["outcome"] as? String == (expected == "confirmed" ? "delivered" : "copyOffered"))
    #expect(details["method"] as? String == "menu")
    #expect(details["confirmation"] as? String == expected)
    #expect(details["checks"] as? Int == (expected == "confirmed" ? 1 : 6))
    #expect(sent == 1)
    #expect(board.string(forType: .string) == "Private clipboard")
    let json = try String(contentsOf: log.file, encoding: .utf8)
    #expect(!json.contains("Private clipboard") && !json.contains("Geheime Nachricht"))
  }

  @Test func aNewClipboardOwnerStopsConfirmationAndKeepsTheirCopy() async throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    let original = ContextField().target().focus
    log.voice.insert = { target, words in
      await Paste.intoEditor(
        words, on: board, original: original, current: { original },
        diagnostics: target.diagnostics, press: nil,
        shortcut: {
          board.clearContents()
          return board.setString("New copy", forType: .string)
        })
    }
    try log.voice.hold(.start)
    try await log.finish()
    let details = try #require(log.one()["field"] as? [String: Any])
    #expect(details["method"] as? String == "shortcut")
    #expect(details["issue"] as? String == "clipboardChanged")
    #expect(board.string(forType: .string) == "New copy")
  }

  @Test func anUnwritableWebGroupRecordsWhyItNeverPasted() async throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    log.voice.insert = { target, _ in
      let method = target.insertion(
        role: "AXGroup", editable: nil, writableSelection: false, webEditor: true,
        insertionPoint: false)
      #expect(method == .manual)
      return false
    }
    try log.voice.hold(.start)
    try await log.finish()
    let details = try #require(log.one()["field"] as? [String: Any])
    #expect(details["role"] as? String == "AXGroup")
    #expect(details["method"] as? String == "manual")
    #expect(details["webEditor"] as? Bool == true)
    #expect(details["editable"] == nil)
    #expect(details["writableSelection"] as? Bool == false)
    #expect(details["insertionPoint"] as? Bool == false)
    #expect(details["issue"] as? String == "noInsertionMethod")
  }

  @Test func aDirectWriteTimeoutIsNeverRetried() async throws {
    let log = try DiagnosticLog()
    defer { log.close() }
    log.voice.insert = { target, _ in
      await Insertion.direct.deliver(diagnostics: target.diagnostics) {
        .cannotComplete
      } paste: {
        Issue.record("An ambiguous AX write must not trigger a paste")
        return true
      }
    }
    try log.voice.hold(.start)
    try await log.finish()
    let details = try #require(log.one()["field"] as? [String: Any])
    #expect(details["method"] as? String == "direct")
    #expect(details["issue"] as? String == "directWriteFailed")
    #expect(details["axError"] as? Int32 == AXError.cannotComplete.rawValue)
  }
}
