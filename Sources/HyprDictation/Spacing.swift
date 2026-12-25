import ApplicationServices

extension Target {
  /// Dictations follow each other, so separate this one from the text before the caret.
  package func spaced(_ text: String) -> String {
    guard let first = text.first, first.isLetter || first.isNumber,
      let last = reader.character(before: focus),
      last.isLetter || last.isNumber || ".,;:!?…)]".contains(last)
    else { return text }
    return " " + text
  }
}

extension FieldReader {
  /// A single character decides about the space. It is neither kept nor passed on.
  func character(before focus: Focus) -> Character? {
    guard !focus.secure, let field = focus.field, let selection = focus.selection,
      selection.location > 0, selection.location != NSNotFound,
      AXUIElementSetMessagingTimeout(field, Self.messageTimeout) == .success
    else { return nil }
    defer { AXUIElementSetMessagingTimeout(field, 0) }
    var range = CFRange(location: selection.location - 1, length: 1)
    guard let value = AXValueCreate(.cfRange, &range),
      let text = parameterized(field, kAXStringForRangeParameterizedAttribute, value) as? String,
      text.utf16.count == 1
    else { return nil }
    return text.first
  }
}
