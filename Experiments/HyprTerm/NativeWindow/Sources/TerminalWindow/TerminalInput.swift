import Foundation

public struct TerminalInput: Sendable {
  private let characters: String
  private let control: Bool

  public init(_ characters: String, control: Bool = false) {
    self.characters = characters
    self.control = control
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
    default: Data(characters.utf8)
    }
  }
}
