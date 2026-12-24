import Foundation
import Testing
import VTSession

@Test func resumesSplitUnicode() throws {
  let source = try Terminal()
  let bytes = Data("ok界".utf8)
  source.write(bytes.dropLast())
  let restored = try Terminal(snapshot: source.snapshot())
  restored.write(bytes.suffix(1))
  #expect(try restored.text() == "ok界")
}

@Test func retainsRecentHistoryOnly() throws {
  let source = try Terminal()
  source.write(Data((0..<1000).map { "row-\($0)\r\n" }.joined().utf8))
  let restored = try Terminal(snapshot: source.snapshot())
  let text = try restored.text()
  #expect(!text.contains("row-500\n"))
  #expect(text.contains("row-950\n"))
  #expect(text.contains("row-999"))
}

@Test func completesSGRAcrossSnapshot() throws {
  let source = try Terminal()
  source.write(Data("\u{1B}[1".utf8))
  let restored = try Terminal(snapshot: source.snapshot())
  restored.write(Data("mB".utf8))
  #expect(try restored.text() == "B")
  #expect(try restored.state().bold)
}

@Test func endingAStalledUpdatePreservesTheIncompleteEscapeSequence() throws {
  let terminal = try Terminal()
  terminal.write(Data("\u{1B}[?2026h\u{1B}[1".utf8))
  #expect(try terminal.synchronizedOutput)
  try terminal.endSynchronizedOutput()
  #expect(try !terminal.synchronizedOutput)
  terminal.write(Data("mB".utf8))
  #expect(try terminal.text() == "B")
  #expect(try terminal.state().bold)
}

@Test func snapshotKeepsTheRequestedGrid() throws {
  let terminal = try Terminal()
  try terminal.resize(columns: 93, rows: 27, cellWidth: 19, cellHeight: 40)
  let state = try Terminal(snapshot: terminal.snapshot()).state()
  #expect(state.columns == 93)
  #expect(state.rows == 27)
}

@Test func onlyTheOwnerCollectsEachReplyOnce() throws {
  let owner = try Terminal()
  try owner.enableReplies()
  let client = try Terminal(snapshot: owner.snapshot())
  let query = Data("\u{1B}[9;17H\u{1B}[6n".utf8)
  owner.write(query)
  client.write(query)
  #expect(owner.takeReplies() == Data("\u{1B}[9;17R".utf8))
  #expect(owner.takeReplies().isEmpty)
  #expect(client.takeReplies().isEmpty)
}

@Test func cursorKeyModeSurvivesAttachAndCanBeReset() throws {
  let owner = try Terminal()
  owner.write(Data("\u{1B}[?1h".utf8))
  let client = try Terminal(snapshot: owner.snapshot())
  func up() throws -> Data {
    try TerminalKey.up.encode(in: client, shift: false, control: false, option: false)
  }
  #expect(try up() == Data("\u{1B}OA".utf8))
  client.write(Data("\u{1B}[?1l".utf8))
  #expect(try up() == Data("\u{1B}[A".utf8))
}
