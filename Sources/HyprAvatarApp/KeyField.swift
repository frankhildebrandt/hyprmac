import AppKit

/// A hidden text that takes a paste although the menu of the app has no shortcuts of its own.
final class KeyField: NSSecureTextField {
  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    let keys = event.modifierFlags.intersection([.command, .option, .control, .shift])
    guard keys == .command, event.charactersIgnoringModifiers == "v" else {
      return super.performKeyEquivalent(with: event)
    }
    return NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: self)
  }
}
