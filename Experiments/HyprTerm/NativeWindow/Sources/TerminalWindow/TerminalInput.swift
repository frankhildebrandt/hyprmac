import Foundation

public struct TerminalInput: Sendable {
  private static let functionKeys: ClosedRange<UInt32> = 0xF700...0xF7FF
  private let characters: String
  private let control: Bool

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

  public init?(committed value: Any) {
    guard let text = (value as? NSAttributedString)?.string ?? value as? String,
      !text.isEmpty, Self.needsComposition(text, control: false)
    else { return nil }
    self.init(text)
  }

  /// AppKit can already have translated Control-C and Control-H to ETX and BS.
  public init?(characters: String?, ignoringModifiers: String?, control: Bool, command: Bool) {
    guard !command, let text = control ? ignoringModifiers : characters, !text.isEmpty
    else { return nil }
    self.init(text, control: control)
  }

  public func bytes(applicationCursor: Bool = false) -> Data {
    if control, characters.utf8.count == 1, let byte = characters.utf8.first,
      byte == 32 || (64...95).contains(byte) || (97...122).contains(byte)
    {
      return Data([byte & 31])
    }
    let prefix = applicationCursor ? "\u{1B}O" : "\u{1B}["
    return switch characters {
    case "\u{F700}": Data((prefix + "A").utf8)
    case "\u{F701}": Data((prefix + "B").utf8)
    case "\u{F702}": Data((prefix + "D").utf8)
    case "\u{F703}": Data((prefix + "C").utf8)
    case "\u{3}": Data([13])
    case "\u{8}": Data([127])
    case "\u{F728}": Data("\u{1B}[3~".utf8)
    default:
      characters.unicodeScalars.contains { Self.functionKeys.contains($0.value) }
        ? Data() : Data(characters.utf8)
    }
  }
}
