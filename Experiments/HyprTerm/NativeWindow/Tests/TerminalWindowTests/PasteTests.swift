import Foundation
import TerminalWindow
import Testing

extension SessionTests {
  @Test func pasteWritesPlainUTF8ToThePTYOnceInKeyboardOrder() throws {
    let session = try start()
    _ = try session.attach()
    try session.send(TerminalInput(">"))
    #expect(try session.paste("Grüße 界") == .sent)
    try session.send(TerminalInput("!\r"))
    try session.expect(Data("\r\n\u{1B}[38;2;117;209;180m>Grüße 界!\u{1B}[0m".utf8))
  }

  @Test func pasteUsesTheProgramsCurrentBracketedModeAndNeutralizesEmbeddedEscapes() throws {
    let session = try start()
    _ = try session.attach()
    try session.send(TerminalInput("y", control: true))
    try session.send(TerminalInput("\u{1B}[?2004h"))
    try session.expect(Data("\u{1B}[?2004h".utf8))
    #expect(try session.paste("a\r\nb\u{1B}[201~\u{0}\u{7F}") == .sent)
    try session.expect(Data("\u{1B}[200~a\nb [201~  \u{1B}[201~".utf8))
    try session.send(TerminalInput("\u{1B}[?2004l"))
    try session.expect(Data("\u{1B}[?2004l".utf8))
    #expect(try session.paste("x\u{1B}y") == .sent)
    try session.expect(Data("x y".utf8))
  }

  @Test func unbracketedLineBreaksNeedPermissionBeforeAnyByteIsSent() throws {
    let session = try start()
    _ = try session.attach()
    try session.send(TerminalInput("y", control: true))
    for input in ["one\ntwo", "three\r", "four\r\n"] {
      #expect(try session.paste(input) == .confirmationRequired)
    }
    try session.send(TerminalInput("still empty"))
    try session.expect(Data("still empty".utf8))
    #expect(try session.paste("one\r\ntwo\nthree\r", confirmed: true) == .sent)
    try session.expect(Data("one\rtwo\rthree\r".utf8))
  }

  @Test func largePasteAndFollowingKeysShareOneOrderedQueue() throws {
    let session = try start()
    _ = try session.attach()
    try session.send(TerminalInput("y", control: true))
    let source = String(repeating: "1234567890", count: 12000)
    #expect(try session.paste(source) == .sent)
    try session.send(TerminalInput("!"))
    try session.expect(Data((source + "!").utf8))
  }

  @Test func anOversizedPasteLeavesTheSessionAndPreviousInputIntact() throws {
    let session = try start()
    _ = try session.attach()
    try session.send(TerminalInput("ok"))
    let source = String(repeating: "ä", count: 524289)
    #expect(try session.paste(source) == .tooLarge)
    try session.send(TerminalInput("\r"))
    try session.expect(Data("\r\n\u{1B}[38;2;117;209;180mok\u{1B}[0m".utf8))
  }
}
