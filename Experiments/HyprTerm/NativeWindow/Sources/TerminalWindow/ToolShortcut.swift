import AppKit
import Carbon
import HyprConfig

/// Use the same chord grammar as HyprMac and supply the matching AppKit menu equivalent.
struct ToolShortcut: Equatable, Sendable {
  let key: String
  let modifiers: NSEvent.ModifierFlags

  init?(_ value: String) {
    guard let shortcut = try? Shortcut(value),
      let last = value.lowercased().split(separator: "+").last
    else { return nil }
    switch last {
    case "return": key = "\r"
    case "space": key = " "
    case "tab": key = "\t"
    case "left": key = "\u{f702}"
    case "right": key = "\u{f703}"
    case "up": key = "\u{f700}"
    case "down": key = "\u{f701}"
    case "pageup": key = "\u{f72c}"
    case "pagedown": key = "\u{f72d}"
    default: key = String(last)
    }
    var flags: NSEvent.ModifierFlags = []
    if shortcut.modifiers & UInt32(cmdKey) != 0 { flags.insert(.command) }
    if shortcut.modifiers & UInt32(optionKey) != 0 { flags.insert(.option) }
    if shortcut.modifiers & UInt32(controlKey) != 0 { flags.insert(.control) }
    if shortcut.modifiers & UInt32(shiftKey) != 0 { flags.insert(.shift) }
    modifiers = flags
  }
}
