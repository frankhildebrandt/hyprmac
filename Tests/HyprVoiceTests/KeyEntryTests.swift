import AppKit
import HyprVoice
import Testing

@Test func theOpenKeySheetHandlesCommandVWithoutCapturingCopyTypingOrOtherCommands() {
  #expect(VoiceKey.isPaste("v", flags: .command))
  #expect(VoiceKey.isPaste("V", flags: [.command, .capsLock]))
  #expect(!VoiceKey.isPaste("c", flags: .command))
  #expect(!VoiceKey.isPaste("v", flags: []))
  #expect(!VoiceKey.isPaste("v", flags: [.command, .shift]))
  #expect(!VoiceKey.isPaste("v", flags: [.command, .option]))
}

@Test @MainActor func pasteInTheKeySheetUsesJustTheTrimmedPlainTextWithoutChangingTheBoard()
  throws
{
  let board = NSPasteboard.withUniqueName()
  defer { board.releaseGlobally() }
  try #require(board.setString(" \n test-only-value\n", forType: .string))
  let count = board.changeCount
  #expect(try VoiceKey.pasted(from: board) == "test-only-value")
  #expect(board.changeCount == count)
  board.clearContents()
  #expect(throws: VoiceFailure.key) { try VoiceKey.pasted(from: board) }
  board.setString("multiple\nlines", forType: .string)
  #expect(throws: VoiceFailure.key) { try VoiceKey.pasted(from: board) }
}
