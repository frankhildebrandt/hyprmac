/// Text that dictation may put into another app. Recognizers must stay within the same limit.
package enum DictationText {
  package static let byteLimit = 131_072

  /// A line feed is the only control character that may reach the target app.
  package static func isPlain(_ text: String) -> Bool {
    !text.utf8.contains { ($0 < 32 && $0 != 10) || $0 == 127 }
  }
}
