import Foundation
import VTSession

public struct TerminalInput: Sendable {
  private static let functionKeys: ClosedRange<UInt32> = 0xF700...0xF7FF
  private let characters: String
  private let control: Bool
  private var shift = false
  private var option = false
  private var base: Unicode.Scalar?

  /// A dead key may have no characters yet. Keep C0, C1 and function keys out of composition.
  public static func needsComposition(_ text: String?, control: Bool) -> Bool {
    !control
      && (text ?? "").unicodeScalars.allSatisfy {
        $0.value >= 32 && !(127...159).contains($0.value) && !functionKeys.contains($0.value)
      }
  }

  public init(_ characters: String, control: Bool = false) {
    self.characters = characters
    self.control = control
  }

  /// The PTY can only accept new text. A replacement must target pending composition.
  public init?(
    committed value: Any, replacing range: NSRange = NSRange(), markedRange: NSRange = NSRange()
  ) {
    guard range.length == 0 || range == markedRange,
      let text = (value as? NSAttributedString)?.string ?? value as? String,
      !text.isEmpty, Self.needsComposition(text, control: false)
    else { return nil }
    self.init(text)
  }

  /// AppKit can already have translated Control-C and Control-H to ETX and BS.
  public init?(
    characters: String?, ignoringModifiers: String?, control: Bool, command: Bool,
    hasMarkedText: Bool = false, shift: Bool = false, option: Bool = false, unshifted: String? = nil
  ) {
    guard !command, let text = control ? ignoringModifiers : characters, !text.isEmpty
    else { return nil }
    if hasMarkedText, !control, ["\u{7F}", "\u{8}", "\u{1B}"].contains(text) { return nil }
    self.init(text, control: control)
    self.shift = shift
    self.option = option
    self.base = unshifted?.unicodeScalars.first
  }

  private var key: TerminalKey? {
    switch characters {
    case "\r", "\u{3}": .enter
    case "\t", "\u{19}": .tab
    case "\u{1B}": .escape
    case "\u{7F}", "\u{8}": .backspace
    case "\u{F728}": .delete
    case "\u{F700}": .up
    case "\u{F701}": .down
    case "\u{F702}": .left
    case "\u{F703}": .right
    case "\u{F729}": .home
    case "\u{F72B}": .end
    case "\u{F72C}": .pageUp
    case "\u{F72D}": .pageDown
    default:
      if control, characters.utf8.count == 1, let character = characters.unicodeScalars.first,
        (32...126).contains(character.value)
      {
        .character(character, base: base)
      } else {
        nil
      }
    }
  }

  private var controlByte: UInt8? {
    guard control, characters.utf8.count == 1, let byte = characters.utf8.first,
      byte == 32 || (64...95).contains(byte) || (97...122).contains(byte)
    else { return nil }
    return byte & 31
  }

  /// Preserve classic control bytes (including Ctrl+I, Ctrl+M and Ctrl+[) outside extended modes.
  func bytes(in terminal: Terminal?, applicationCursor: Bool = false) throws -> Data {
    if !shift, !option, let byte = controlByte, try terminal?.usesExtendedKeys != true {
      return Data([byte])
    }
    guard let key else {
      return characters.unicodeScalars.contains { Self.functionKeys.contains($0.value) }
        ? Data() : Data(characters.utf8)
    }
    return try key.encode(
      in: terminal, applicationCursor: applicationCursor, shift: shift || characters == "\u{19}",
      control: control, option: option)
  }

  /// Encode without a live program, using the default terminal modes.
  public func bytes(applicationCursor: Bool = false) -> Data {
    (try? bytes(in: nil, applicationCursor: applicationCursor)) ?? Data()
  }
}
