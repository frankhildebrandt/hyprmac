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
