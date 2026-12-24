import Foundation
import TerminalWindow
import Testing
import VTSession

extension TerminalInput {
  /// The bytes for a program that has only sent `modes`.
  fileprivate func bytes(after modes: String = "") throws -> Data {
    let terminal = try Terminal()
    terminal.write(Data(modes.utf8))
    return try bytes(in: terminal)
  }
}

@Test func textIsSentAsUnmodifiedUTF8() throws {
  let bytes = try TerminalInput("Frühling 界").bytes()
  #expect(bytes == Data([70, 114, 195, 188, 104, 108, 105, 110, 103, 32, 231, 149, 140]))
}

@Test func editingKeysUseTTYCodes() throws {
  #expect(try TerminalInput("\r").bytes() == Data([13]))
  #expect(try TerminalInput("\u{3}").bytes() == Data([13]))
  #expect(try TerminalInput("\u{8}").bytes() == Data([127]))
  #expect(try TerminalInput("\u{7F}").bytes() == Data([127]))
  #expect(try TerminalInput("\u{F728}").bytes() == Data([27, 91, 51, 126]))
  #expect(try TerminalInput("\t").bytes() == Data([9]))
  #expect(try TerminalInput("\u{1B}").bytes() == Data([27]))
}

@Test func arrowsRespectCursorKeyMode() throws {
  for (key, code) in [("\u{F700}", 65), ("\u{F701}", 66), ("\u{F702}", 68), ("\u{F703}", 67)] {
    let arrow = TerminalInput(key)
    #expect(try arrow.bytes() == Data([27, 91, UInt8(code)]))
    #expect(try arrow.bytes(after: "\u{1B}[?1h") == Data([27, 79, UInt8(code)]))
  }
}

@Test func controlChordsIncludeInterruptEofSuspendAndNul() throws {
  for (key, byte) in [("c", 3), ("D", 4), ("z", 26), ("[", 27), (" ", 0)] {
    #expect(try TerminalInput(key, control: true).bytes() == Data([UInt8(byte)]))
  }
}

@Test func eventTranslationDistinguishesEnterFromControlCAndControlH() throws {
  func encode(_ actual: String, _ plain: String, control: Bool) throws -> Data? {
    try TerminalInput(
      characters: actual, ignoringModifiers: plain, control: control, command: false)?.bytes()
  }
  #expect(try encode("\u{3}", "c", control: true) == Data([3]))
  #expect(try encode("\u{8}", "h", control: true) == Data([8]))
  #expect(try encode("\u{3}", "\u{3}", control: false) == Data([13]))
  #expect(try encode("ä", "a", control: false) == Data([195, 164]))
  #expect(
    TerminalInput(characters: "w", ignoringModifiers: "w", control: false, command: true) == nil)
}

@Test func unsupportedFunctionKeysNeverWritePrivateUseBytes() throws {
  for key in ["\u{F704}", "\u{F710}", "\u{F7FF}"] {
    #expect(try TerminalInput(key).bytes().isEmpty)
  }
}

@Test func composingTextAndDeadKeysUseAppKitWhileTTYKeysBypassIt() {
  for text: String? in [nil, "", " ", "e", "ä", "👩‍💻"] {
    #expect(TerminalInput.needsComposition(text, control: false))
  }
  for key in ["\r", "\u{8}", "\u{7F}", "\u{F700}", "\u{F727}", "\t", "\u{1B}"] {
    #expect(!TerminalInput.needsComposition(key, control: false))
  }
  #expect(!TerminalInput.needsComposition("c", control: true))
}

@Test func onlyCommittedPrintableTextIsForwardedAsUTF8() throws {
  let accent = NSAttributedString(string: "é")
  #expect(try TerminalInput(committed: "~")?.bytes() == Data([126]))
  #expect(try TerminalInput(committed: accent)?.bytes() == Data([195, 169]))
  #expect(try TerminalInput(committed: "e\u{301}")?.bytes() == Data([101, 204, 129]))
  for text in ["", "\u{3}", "\r", "\u{1B}X", "\u{F700}"] {
    #expect(TerminalInput(committed: text) == nil)
  }
}

@Test func cancellingADeadKeyDoesNotEditTheShellLine() throws {
  func encode(_ key: String, marked: Bool, control: Bool = false) throws -> Data? {
    try TerminalInput(
      characters: key, ignoringModifiers: key, control: control, command: false,
      hasMarkedText: marked)?.bytes()
  }
  for key in ["\u{7F}", "\u{8}", "\u{1B}"] {
    #expect(try encode(key, marked: true) == nil)
    #expect(try encode(key, marked: false) != nil)
  }
  #expect(try encode("c", marked: true, control: true) == Data([3]))
  #expect(try encode("h", marked: true, control: true) == Data([8]))
}

@Test func textCanReplaceAnUncommittedAccentButNeverBytesAlreadySent() throws {
  let accent = NSRange(location: 0, length: 1)
  let insertion = NSRange(location: NSNotFound, length: 0)
  #expect(TerminalInput(committed: "é", replacing: accent) == nil)
  #expect(try TerminalInput(committed: "é", replacing: insertion)?.bytes() == Data("é".utf8))
  let composed = TerminalInput(committed: "é", replacing: accent, markedRange: accent)
  #expect(try composed?.bytes() == Data("é".utf8))
  let beyond = NSRange(location: 0, length: 2)
  #expect(TerminalInput(committed: "é", replacing: beyond, markedRange: accent) == nil)
}
