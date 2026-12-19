import Foundation
import Native

public struct TerminalKey: Sendable {
  private let code: GhosttyKey
  private var text = ""
  private var base: Unicode.Scalar?

  public static let enter = Self(code: GHOSTTY_KEY_ENTER)
  public static let tab = Self(code: GHOSTTY_KEY_TAB)
  public static let escape = Self(code: GHOSTTY_KEY_ESCAPE)
  public static let backspace = Self(code: GHOSTTY_KEY_BACKSPACE)
  public static let delete = Self(code: GHOSTTY_KEY_DELETE)
  public static let up = Self(code: GHOSTTY_KEY_ARROW_UP)
  public static let down = Self(code: GHOSTTY_KEY_ARROW_DOWN)
  public static let left = Self(code: GHOSTTY_KEY_ARROW_LEFT)
  public static let right = Self(code: GHOSTTY_KEY_ARROW_RIGHT)
  public static let home = Self(code: GHOSTTY_KEY_HOME)
  public static let end = Self(code: GHOSTTY_KEY_END)
  public static let pageUp = Self(code: GHOSTTY_KEY_PAGE_UP)
  public static let pageDown = Self(code: GHOSTTY_KEY_PAGE_DOWN)

  public static func character(_ scalar: Unicode.Scalar, base: Unicode.Scalar?) -> Self {
    Self(code: GHOSTTY_KEY_UNIDENTIFIED, text: String(scalar), base: base ?? scalar)
  }

  /// Copy the active keyboard mode for every press. Programs can switch modes between two events.
  public func encode(
    in terminal: Terminal?, applicationCursor: Bool = false, shift: Bool, control: Bool,
    option: Bool
  ) throws -> Data {
    var encoder: GhosttyKeyEncoder?
    try check(ghostty_key_encoder_new(nil, &encoder))
    defer { ghostty_key_encoder_free(encoder) }
    if let terminal {
      try terminal.withHandle { try check(ghostty_key_encoder_set_from_terminal(encoder, $0)) }
    } else if applicationCursor {
      var enabled = true
      try check(
        ghostty_key_encoder_set(encoder, GHOSTTY_KEY_ENCODER_OPT_CURSOR_KEY_APPLICATION, &enabled))
    }

    let mods =
      (control ? GHOSTTY_MODS_CTRL : 0) | (shift ? GHOSTTY_MODS_SHIFT : 0)
      | (option ? GHOSTTY_MODS_ALT : 0)
    var value = text
    return try value.withUTF8 { bytes in
      var event: GhosttyKeyEvent?
      try check(ghostty_key_event_new(nil, &event))
      defer { ghostty_key_event_free(event) }
      try check(ghostty_key_event_set_action(event, GHOSTTY_KEY_ACTION_PRESS))
      try check(ghostty_key_event_set_key(event, code))
      try check(ghostty_key_event_set_mods(event, GhosttyMods(mods)))
      if let base {
        try check(ghostty_key_event_set_unshifted_codepoint(event, base.value))
      }
      try check(
        ghostty_key_event_set_utf8(event, GhosttyString(ptr: bytes.baseAddress, len: bytes.count)))
      return try withUnsafeTemporaryAllocation(of: UInt8.self, capacity: 128) { buffer in
        var count = 0
        try check(
          ghostty_key_encoder_encode(encoder, event, buffer.baseAddress, buffer.count, &count))
        return Data(buffer.prefix(count))
      }
    }
  }
}

extension Terminal {
  public var usesExtendedKeys: Bool {
    get throws {
      try withHandle { terminal in
        var kitty: UInt8 = 0
        var xterm = false
        try check(
          ghostty_terminal_get(terminal, GHOSTTY_TERMINAL_DATA_KITTY_KEYBOARD_FLAGS, &kitty))
        try check(
          ghostty_terminal_get(terminal, GHOSTTY_TERMINAL_DATA_MODIFY_OTHER_KEYS_STATE_2, &xterm))
        return kitty != 0 || xterm
      }
    }
  }
}
