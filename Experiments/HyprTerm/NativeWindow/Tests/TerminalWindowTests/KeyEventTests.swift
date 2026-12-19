import AppKit
import TerminalWindow
import Testing

extension SessionTests {
  @Test func aProgramCanTellPlainShiftAndControlReturnApart() throws {
    let session = try keyboardSession("\u{1B}[>1u")
    try session.send(key("\r", code: 36))
    try session.send(key("\r", .shift, code: 36))
    try session.send(key("\n", .control, base: "\r", code: 36))
    try session.expect(Data("\r\u{1B}[13;2u\u{1B}[13;5u".utf8))
  }

  @Test func reverseTabWorksForBothAppKitSpellingsAndStaysDistinctFromControlY() throws {
    let session = try keyboardSession("\u{1B}[>1u")
    try session.send(key("\t", code: 48))
    try session.send(key("\u{19}", .shift, base: "\t", code: 48))
    try session.send(key("\t", .shift, code: 48))
    try session.send(key("\u{19}", .control, base: "y", code: 16))
    try session.expect(Data("\t\u{1B}[9;2u\u{1B}[9;2u\u{1B}[121;5u".utf8))
  }

  @Test func selectionAndNavigationKeepTheirModifiersInApplicationCursorMode() throws {
    let session = try keyboardSession("\u{1B}[?1h")
    for (symbol, sequence) in [
      ("\u{F700}", "A"), ("\u{F701}", "B"), ("\u{F702}", "D"), ("\u{F703}", "C"),
      ("\u{F729}", "H"), ("\u{F72B}", "F"),
    ] {
      try session.send(key(symbol))
      try session.send(key(symbol, [.shift, .function]))
      try session.send(key(symbol, [.control, .function]))
      let expected = "\u{1B}O\(sequence)\u{1B}[1;2\(sequence)\u{1B}[1;5\(sequence)"
      try session.expect(Data(expected.utf8))
    }
    try session.send(key("\u{F72C}"))
    try session.send(key("\u{F72D}"))
    try session.expect(Data("\u{1B}[5~\u{1B}[6~".utf8))
  }

  @Test func escapeAndModifiedEditingKeysReachTheActiveKeyboardProtocol() throws {
    let session = try keyboardSession("\u{1B}[>1u")
    try session.send(key("\u{1B}", code: 53))
    try session.send(key("\u{1B}", code: 53))
    try session.send(key("\u{7F}", .control, code: 51))
    try session.send(key("\u{F728}", [.shift, .function], code: 117))
    try session.expect(Data("\u{1B}[27u\u{1B}[27u\u{1B}[127;5u\u{1B}[3;2~".utf8))
  }

  @Test func optionModifiesNonTextKeysButLeavesMacCharactersAlone() throws {
    let session = try keyboardSession("\u{1B}[>1u")
    try session.send(key("π", .option, base: "p", code: 35))
    try session.send(key("@", .option, base: "l", code: 37))
    try session.send(key("\r", .option, code: 36))
    try session.send(key("\u{F702}", [.option, .function], code: 123))
    try session.send(key("\u{7F}", .option, code: 51))
    try session.expect(Data("π@\u{1B}[13;3u\u{1B}[1;3D\u{1B}[127;3u".utf8))
  }

  @Test func controlShiftMinusReportsTheBaseKeyAndTheShiftModifier() throws {
    let session = try keyboardSession("\u{1B}[>1u")
    let undo = try #require(
      TerminalInput(
        characters: "\u{1F}", ignoringModifiers: "_", control: true, command: false,
        shift: true, unshifted: "-"))
    try session.send(undo)
    try session.expect(Data("\u{1B}[45;6u".utf8))
  }

  @Test func xtermReportsModifiedReturnAndTabOnlyWhileTheModeIsEnabled() throws {
    let session = try keyboardSession("\u{1B}[>4;2m")
    let submit = try key("\r", .control, code: 36)
    let reverseTab = try key("\u{19}", .shift, base: "\t", code: 48)
    try session.send(submit)
    try session.send(reverseTab)
    try session.expect(Data("\u{1B}[27;5;13~\u{1B}[27;2;9~".utf8))
    try session.send(TerminalInput("\u{1B}[>4;0m"))
    try session.expect(Data("\u{1B}[>4;0m".utf8))
    try session.send(reverseTab)
    try session.expect(Data("\u{1B}[Z".utf8))
  }

  @Test func aLineFeedOnTheReturnKeyIsNotControlJ() throws {
    let session = try keyboardSession("\u{1B}[>1u")
    try session.send(key("\n", .shift, base: "\r", code: 36))
    try session.send(key("\n", .control, base: "j", code: 38))
    try session.expect(Data("\u{1B}[13;2u\u{1B}[106;5u".utf8))
  }
}
