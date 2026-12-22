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
  #expect(try VoiceKey.openai.pasted(from: board) == "test-only-value")
  #expect(try VoiceKey.groq.pasted(from: board) == "test-only-value")
  #expect(board.changeCount == count)
  board.clearContents()
  #expect(throws: VoiceFailure.key) { try VoiceKey.openai.pasted(from: board) }
  board.setString("multiple\nlines", forType: .string)
  #expect(throws: VoiceFailure.key) { try VoiceKey.groq.pasted(from: board) }
}

@Test func obviousProviderMixUpsCannotSendCredentialsToTheOtherHost() async throws {
  for (model, key) in [
    ("groq-whisper-large-v3", "sk-proj-placeholder"),
    ("groq-whisper-large-v3-turbo", "sk-placeholder"),
    ("openai", "gsk_placeholder"),
  ] {
    let profile = try config("option('model','\(model)')").profile(for: "test")
    await #expect(throws: VoiceFailure.key) {
      try await CloudSpeech.transcribe(Data(), for: profile, key: key) { _ in
        Issue.record("A key with another provider's prefix reached the transport")
        return (Data(), 403)
      }
    }
  }
}
