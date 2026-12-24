import AppKit

/// The usual shortcuts of a text field, which other apps have in their menu.
extension NSEvent {
  var editingAction: Selector? {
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

  /// The answer tells whether somebody took the action.
  @MainActor func edit(from sender: Any) -> Bool {
    editingAction.map { NSApp.sendAction($0, to: nil, from: sender) } ?? false
  }
}
