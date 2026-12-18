import Foundation
import TerminalWindow
import Testing

@Test func textIsSentAsUnmodifiedUTF8() {
  let bytes = TerminalInput("Frühling 界").bytes()
  #expect(bytes == Data([70, 114, 195, 188, 104, 108, 105, 110, 103, 32, 231, 149, 140]))
}

@Test func editingKeysUseTTYCodes() {
  #expect(TerminalInput("\r").bytes() == Data([13]))
  #expect(TerminalInput("\u{3}").bytes() == Data([13]))
  #expect(TerminalInput("\u{8}").bytes() == Data([127]))
  #expect(TerminalInput("\u{7F}").bytes() == Data([127]))
  #expect(TerminalInput("\u{F728}").bytes() == Data([27, 91, 51, 126]))
  #expect(TerminalInput("\t").bytes() == Data([9]))
  #expect(TerminalInput("\u{1B}").bytes() == Data([27]))
}

@Test func arrowsRespectCursorKeyMode() {
  for (key, code) in [("\u{F700}", 65), ("\u{F701}", 66), ("\u{F702}", 68), ("\u{F703}", 67)] {
    let arrow = TerminalInput(key)
    #expect(arrow.bytes() == Data([27, 91, UInt8(code)]))
    #expect(arrow.bytes(applicationCursor: true) == Data([27, 79, UInt8(code)]))
  }
}

@Test func controlChordsIncludeInterruptEofSuspendAndNul() {
  for (key, byte) in [("c", 3), ("D", 4), ("z", 26), ("[", 27), (" ", 0)] {
    #expect(TerminalInput(key, control: true).bytes() == Data([UInt8(byte)]))
  }
}

@Test func eventTranslationDistinguishesEnterFromControlCAndControlH() {
  func encode(_ actual: String, _ plain: String, control: Bool) -> Data? {
    TerminalInput(
      characters: actual, ignoringModifiers: plain, control: control, command: false)?.bytes()
  }
  #expect(encode("\u{3}", "c", control: true) == Data([3]))
  #expect(encode("\u{8}", "h", control: true) == Data([8]))
  #expect(encode("\u{3}", "\u{3}", control: false) == Data([13]))
  #expect(encode("ä", "a", control: false) == Data([195, 164]))
  #expect(
    TerminalInput(characters: "w", ignoringModifiers: "w", control: false, command: true) == nil)
}
