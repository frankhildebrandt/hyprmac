import AppKit
import TerminalWindow
import Testing

extension SessionTests {
  func keyboardSession(_ mode: String = "") throws -> PTYSession {
    let session = try start()
    _ = try session.attach()
    try session.send(TerminalInput("y", control: true))
    if !mode.isEmpty {
      try session.send(TerminalInput(mode))
      try session.expect(Data(mode.utf8))
    }
    return session
  }

  func key(
    _ text: String, _ flags: NSEvent.ModifierFlags = [], base: String? = nil, code: UInt16 = 0
  ) throws -> TerminalInput {
    let event = try #require(
      NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0,
        context: nil, characters: text, charactersIgnoringModifiers: base ?? text, isARepeat: false,
        keyCode: code))
    return try #require(TerminalInput(event: event))
  }

  @Test func backTabReachesTheProgramAsReverseTabInsteadOfControlY() throws {
    let session = try keyboardSession()
    let backTab = try #require(
      TerminalInput(
        characters: "\u{19}", ignoringModifiers: "\t", control: false, command: false))
    try session.send(backTab)
    try session.send(TerminalInput("!"))
    try session.expect(Data("\u{1B}[Z!".utf8))
  }

  @Test func controlOUsesTheApplicationsNegotiatedKeyboardProtocol() throws {
    let session = try keyboardSession()
    let key = try #require(
      TerminalInput(
        characters: "\u{0F}", ignoringModifiers: "o", control: true, command: false))
    try session.send(key)
    try session.expect(Data([15]))
    try session.send(TerminalInput("\u{1B}[>1u"))
    try session.expect(Data("\u{1B}[>1u".utf8))
    try session.send(key)
    try session.expect(Data("\u{1B}[111;5u".utf8))
    try session.send(TerminalInput("\u{1B}[<u"))
    try session.expect(Data("\u{1B}[<u".utf8))
    try session.send(key)
    try session.expect(Data([15]))
  }

  @Test func aClassicShellStillReceivesEveryControlLetterAsOneByte() throws {
    let session = try keyboardSession("\u{1B}[>1u\u{1B}[<u")
    for (index, letter) in "abcdefghijklmnopqrstuvwxyz".enumerated() {
      let control = UInt8(index + 1)
      try session.send(key(String(Unicode.Scalar(control)), .control, base: String(letter)))
    }
    try session.send(key("\u{1B}", .control, base: "["))
    try session.send(key("\u{0}", .control, base: " "))
    try session.expect(Data(Array(1...27) + [0]))
  }

  @Test func aShortcutSequenceStaysInOrderOnTheAlternateScreen() throws {
    let session = try keyboardSession("\u{1B}[?1049h\u{1B}[>1u")
    for (index, letter) in "abcdefghijklmnopqrstuvwxyz".enumerated() {
      let control = UInt8(index + 1)
      try session.send(key(String(Unicode.Scalar(control)), .control, base: String(letter)))
    }
    let sequence = (97...122).map { "\u{1B}[\($0);5u" }.joined()
    try session.expect(Data(sequence.utf8))
  }
}
