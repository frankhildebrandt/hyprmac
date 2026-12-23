import AppKit
import Carbon

/// Finds the command for a key press inside the app's own window. The settings have checked the keys.
package struct FocusedKeys {
  private let bindings: [Shortcut: [String]]

  package init(_ shortcuts: [String: [String]]) throws {
    var keys: [Shortcut: [String]] = [:]
    for (key, args) in shortcuts { keys[try Shortcut(key, allowsBareKey: true)] = args }
    bindings = keys
  }

  package func match(_ code: UInt16, flags: NSEvent.ModifierFlags) -> [String]? {
    var mask: UInt32 = 0
    if flags.contains(.control) { mask |= UInt32(controlKey) }
    if flags.contains(.option) { mask |= UInt32(optionKey) }
    if flags.contains(.command) { mask |= UInt32(cmdKey) }
    if flags.contains(.shift) { mask |= UInt32(shiftKey) }
    return bindings.first { $0.key.key == code && $0.key.modifiers == mask }?.value
  }
}
