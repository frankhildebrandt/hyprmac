import AppKit

/// A hidden text that can be edited although the menu of the app has no shortcuts of its own.
final class KeyField: NSSecureTextField {
  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    event.edit(from: self) || super.performKeyEquivalent(with: event)
  }
}
