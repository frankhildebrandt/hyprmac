import AppKit
import Carbon.HIToolbox

extension TerminalInput {
  /// Translate a local AppKit keystroke after text composition and menu shortcuts have been handled.
  public init?(event: NSEvent, hasMarkedText: Bool = false) {
    let flags = event.modifierFlags
    let isReturn = event.keyCode == kVK_Return || event.keyCode == kVK_ANSI_KeypadEnter
    let unshifted =
      flags.contains([.control, .shift]) ? event.characters(byApplyingModifiers: []) : nil
    self.init(
      characters: isReturn ? "\r" : event.characters,
      ignoringModifiers: isReturn ? "\r" : event.charactersIgnoringModifiers,
      control: flags.contains(.control), command: flags.contains(.command),
      hasMarkedText: hasMarkedText, shift: flags.contains(.shift),
      option: flags.contains(.option), unshifted: unshifted)
  }
}
