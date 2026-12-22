import AppKit
import HyprDictation
import HyprVoice
import Testing

@Test @MainActor func postingPasteWithoutAnEditorChangeDoesNotCountAsDelivery() async throws {
  let board = NSPasteboard.withUniqueName()
  defer { board.releaseGlobally() }
  try #require(board.setString("Before", forType: .string))
  var sent = 0
  let inserted = await Paste.deliver(
    "Words", on: board, confirm: { false },
    send: {
      sent += 1
      return true
    })
  #expect(!inserted)
  #expect(sent == 1)
  #expect(board.string(forType: .string) == "Before")
}

@Test @MainActor func aSlowEditorCanConfirmBeforeClipboardRestorationWithoutASecondPaste()
  async throws
{
  let board = NSPasteboard.withUniqueName()
  defer { board.releaseGlobally() }
  try #require(board.setString("Before", forType: .string))
  var sent = 0
  var observations = 0
  let inserted = await Paste.deliver(
    "Words", on: board,
    confirm: {
      observations += 1
      return observations == 2 && board.string(forType: .string) == "Words"
    },
    send: {
      sent += 1
      return true
    })
  #expect(inserted)
  #expect(sent == 1)
  #expect(board.string(forType: .string) == "Before")
}

@Test func onlyTheExpectedUTF16CaretInTheOriginalFieldConfirmsAPaste() {
  let app = AXUIElementCreateApplication(41001)
  let editor = AXUIElementCreateApplication(41002)
  let other = AXUIElementCreateApplication(41003)
  func focus(_ start: Int, length: Int = 0, field: AXUIElement = editor, secure: Bool = false)
    -> Focus
  {
    Focus(
      pid: 41, window: app, field: field, selection: NSRange(location: start, length: length),
      secure: secure)
  }
  let original = focus(10, length: 7)
  let text = "Ö👋"
  #expect(original.confirmsPaste(text, in: focus(13)))
  #expect(!original.confirmsPaste(text, in: original))
  #expect(!original.confirmsPaste(text, in: focus(12)))
  #expect(!original.confirmsPaste(text, in: focus(13, length: 1)))
  #expect(!original.confirmsPaste(text, in: focus(13, field: other)))
  #expect(!original.confirmsPaste(text, in: focus(13, secure: true)))
  #expect(!original.confirmsPaste(text, in: nil))
  #expect(!focus(NSNotFound).confirmsPaste(text, in: focus(13)))
}

@Test @MainActor func onlyTheEnabledCommandVItemIsEligibleForEditorPaste() {
  for key in ["V", "v"] {
    #expect(Paste.isPasteItem(key: key, modifiers: 0, enabled: true))
  }
  for modifiers in [1, 2, 4, 8, 3, 5, nil] {
    #expect(!Paste.isPasteItem(key: "V", modifiers: modifiers, enabled: true))
  }
  #expect(!Paste.isPasteItem(key: "V", modifiers: 0, enabled: false))
  #expect(!Paste.isPasteItem(key: "S", modifiers: 0, enabled: true))
  #expect(!Paste.isPasteItem(key: nil, modifiers: 0, enabled: true))
}

@Test @MainActor func theEditorGetsItsOwnPasteActionAndReportsTheNewCaret() async throws {
  let board = NSPasteboard.withUniqueName()
  defer { board.releaseGlobally() }
  try #require(board.setString("Before", forType: .string))
  let original = editorFocus(3)
  var current = original
  var presses = 0
  var keys = 0
  let inserted = await Paste.intoEditor(
    "Hallo", on: board, original: original, current: { current },
    press: {
      #expect(board.string(forType: .string) == "Hallo")
      presses += 1
      current = editorFocus(8)
      return .success
    },
    shortcut: {
      keys += 1
      return true
    })
  #expect(inserted)
  #expect(presses == 1)
  #expect(keys == 0)
  #expect(board.string(forType: .string) == "Before")
}

private func editorFocus(_ position: Int) -> Focus {
  Focus(
    pid: 41, window: AXUIElementCreateApplication(41001),
    field: AXUIElementCreateApplication(41002), selection: NSRange(location: position, length: 0),
    secure: false)
}

@Test(.timeLimit(.minutes(1)), arguments: [true, false]) @MainActor
func anUnconsumedEditorPasteLeavesTheTranscriptReadyToCopy(hasMenu: Bool) async throws {
  let board = NSPasteboard.withUniqueName()
  defer { board.releaseGlobally() }
  let voice = runtime()
  let field = editorFocus(0)
  var presses = 0
  var keys = 0
  let press: () -> AXError = {
    presses += 1
    return .success
  }
  voice.insert = { _, words in
    await Paste.intoEditor(
      words, on: board, original: field, current: { field },
      press: hasMenu ? press : nil,
      shortcut: {
        keys += 1
        return true
      })
  }
  try voice.hold(.start)
  try voice.hold(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(voice.state.pending == "Geheime Nachricht")
  #expect(voice.state.action == .copy)
  #expect(presses == (hasMenu ? 1 : 0))
  #expect(keys == (hasMenu ? 0 : 1))
}

@Test @MainActor func theEditorMustStillBeSelectedAfterStagingTheClipboard() async throws {
  let board = NSPasteboard.withUniqueName()
  defer { board.releaseGlobally() }
  try #require(board.setString("Before", forType: .string))
  let original = editorFocus(3)
  var calls = 0
  let inserted = await Paste.intoEditor(
    "Hallo", on: board, original: original,
    current: {
      board.string(forType: .string) == "Before" ? original : editorFocus(10)
    },
    press: {
      calls += 1
      return .success
    },
    shortcut: {
      calls += 1
      return true
    })
  #expect(!inserted)
  #expect(calls == 0)
  #expect(board.string(forType: .string) == "Before")
}

@Test @MainActor func aMenuTimeoutCanStillBeConfirmedWithoutRepeatingThePaste() async throws {
  let board = NSPasteboard.withUniqueName()
  defer { board.releaseGlobally() }
  try #require(board.setString("Before", forType: .string))
  let original = editorFocus(0)
  var pressed = false
  let inserted = await Paste.intoEditor(
    "Test", on: board, original: original,
    current: {
      if pressed && board.string(forType: .string) == "Test" { return editorFocus(4) }
      return original
    },
    press: {
      pressed = true
      return .cannotComplete
    },
    shortcut: {
      Issue.record("The timed-out menu command might still be in progress")
      return true
    })
  #expect(inserted)
  #expect(board.string(forType: .string) == "Before")
}
