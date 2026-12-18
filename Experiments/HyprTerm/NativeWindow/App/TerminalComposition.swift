import AppKit
import TerminalWindow

/// Keep AppKit's dead-key state local. Only committed text reaches the PTY.
extension TerminalView: @MainActor NSTextInputClient {
  func insertText(_ value: Any, replacementRange: NSRange) {
    let text = TerminalInput(
      committed: value, replacing: replacementRange, markedRange: markedRange())
    unmarkText()
    if let text { input?(text) }
  }

  func setMarkedText(_ value: Any, selectedRange: NSRange, replacementRange: NSRange) {
    marked = value as? NSAttributedString ?? NSAttributedString(string: value as? String ?? "")
  }

  func unmarkText() { marked = NSAttributedString(string: "") }
  func hasMarkedText() -> Bool { marked.length > 0 }
  func selectedRange() -> NSRange { NSRange(location: marked.length, length: 0) }
  func markedRange() -> NSRange {
    NSRange(location: hasMarkedText() ? 0 : NSNotFound, length: marked.length)
  }

  func attributedSubstring(
    forProposedRange range: NSRange, actualRange: NSRangePointer?
  ) -> NSAttributedString? {
    guard hasMarkedText(), range.location != NSNotFound else { return nil }
    let part = NSIntersectionRange(range, markedRange())
    guard part.length > 0 else { return nil }
    actualRange?.pointee = part
    return marked.attributedSubstring(from: part)
  }

  func validAttributesForMarkedText() -> [NSAttributedString.Key] { [] }
  func characterIndex(for point: NSPoint) -> Int { NSNotFound }
  func firstRect(forCharacterRange range: NSRange, actualRange: NSRangePointer?) -> NSRect {
    guard let window else { return .zero }
    let origin = NSRect(x: 12, y: bounds.maxY - 30, width: 0, height: 20)
    return window.convertToScreen(convert(origin, to: nil))
  }
}
