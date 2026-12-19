import Foundation
import Testing
import VTSession

@Test func keyboardNegotiationIsLocalToOnePTYAndItsActiveScreen() throws {
  let terminal = try Terminal()
  try terminal.enableReplies()
  let other = try Terminal()

  terminal.write(Data("\u{1B}[?u\u{1B}[c".utf8))
  #expect(terminal.takeReplies() == Data("\u{1B}[?0u\u{1B}[?62;22c".utf8))
  terminal.write(Data("\u{1B}[?1049h\u{1B}[>1u\u{1B}[?u".utf8))
  #expect(terminal.takeReplies() == Data("\u{1B}[?1u".utf8))
  #expect(try terminal.usesExtendedKeys)
  #expect(try !other.usesExtendedKeys)
  terminal.write(Data("\u{1B}[?1049l".utf8))
  #expect(try !terminal.usesExtendedKeys)
}
