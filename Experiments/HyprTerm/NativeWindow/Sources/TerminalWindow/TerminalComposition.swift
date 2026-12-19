import AppKit

/// Keep AppKit's dead-key state local. Only committed text reaches the PTY.
extension TerminalInputView: @MainActor NSTextInputClient {
  public func insertText(_ value: Any, replacementRange: NSRange) {
    let text = TerminalInput(
      committed: value, replacing: replacementRange, markedRange: markedRange())
    unmarkText()
    if let text { editor?.send(text) }
  }

  public func setMarkedText(_ value: Any, selectedRange: NSRange, replacementRange: NSRange) {
    marked = value as? NSAttributedString ?? NSAttributedString(string: value as? String ?? "")
  }

  public func unmarkText() { marked = NSAttributedString(string: "") }
  public func hasMarkedText() -> Bool { marked.length > 0 }
  public func selectedRange() -> NSRange { NSRange(location: marked.length, length: 0) }
  public func markedRange() -> NSRange {
    NSRange(location: hasMarkedText() ? 0 : NSNotFound, length: marked.length)
  }

  public func attributedSubstring(
    forProposedRange range: NSRange, actualRange: NSRangePointer?
  ) -> NSAttributedString? {
    guard hasMarkedText(), range.location != NSNotFound else { return nil }
    let part = NSIntersectionRange(range, markedRange())
    guard part.length > 0 else { return nil }
    actualRange?.pointee = part
    return marked.attributedSubstring(from: part)
  }

  public func validAttributesForMarkedText() -> [NSAttributedString.Key] { [] }
  public func characterIndex(for point: NSPoint) -> Int { NSNotFound }
  public func firstRect(forCharacterRange range: NSRange, actualRange: NSRangePointer?) -> NSRect {
    guard let window else { return .zero }
    let origin = NSRect(x: 12, y: bounds.maxY - 30, width: 0, height: 20)
    return window.convertToScreen(convert(origin, to: nil))
  }
}
