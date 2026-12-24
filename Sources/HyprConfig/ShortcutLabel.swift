extension Shortcut {
  /// Spell a Lua shortcut the way macOS menus do. Letters keep their names from the Lua file.
  package static func label(_ value: String) -> String {
    let parts = value.lowercased().split(separator: "+")
    let modifiers = [("ctrl", "⌃"), ("alt", "⌥"), ("option", "⌥"), ("shift", "⇧"), ("cmd", "⌘")]
      .filter { modifier, _ in parts.contains { $0 == modifier } }
    let keys = [
      "return": "↩", "tab": "⇥", "space": "␣", "left": "←", "right": "→", "down": "↓", "up": "↑",
      "pageup": "⇞", "pagedown": "⇟",
    ]
    let key = parts.last.map(String.init) ?? ""
    return modifiers.map(\.1).joined() + (keys[key] ?? key.uppercased())
  }
}
