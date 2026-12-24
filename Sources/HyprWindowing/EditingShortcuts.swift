import AppKit

extension NSEvent {
  /// The usual shortcuts of a text field, for apps without an Edit menu. Caps Lock has no effect.
  package var editingAction: Selector? {
    let keys = modifierFlags.intersection([.command, .option, .control, .shift])
    return switch (keys, charactersIgnoringModifiers?.lowercased()) {
    case (.command, "x"): #selector(NSText.cut(_:))
    case (.command, "c"): #selector(NSText.copy(_:))
    case (.command, "v"): #selector(NSText.paste(_:))
    case (.command, "a"): #selector(NSText.selectAll(_:))
    case (.command, "z"): Selector(("undo:"))
    case ([.command, .shift], "z"): Selector(("redo:"))
    default: nil
    }
  }
}
