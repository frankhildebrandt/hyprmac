import Foundation

extension VoiceProfile {
  package enum Punctuation: String, CaseIterable, Sendable { case keep, trim, sentence }

  static func vocabularyKey(_ phrase: String) -> String {
    phrase.folding(options: .caseInsensitive, locale: nil).precomposedStringWithCanonicalMapping
  }

  /// Match the longest phrase at each position in the original speech, keeping replacements literal.
  private func applyVocabulary(to text: String) -> String {
    guard !vocabulary.isEmpty else { return text }
    let text = text.precomposedStringWithCanonicalMapping
    let phrases = vocabulary.keys.sorted { $0.count > $1.count }
      .map(NSRegularExpression.escapedPattern(for:)).joined(separator: "|")
    let pattern = #"(?<![\p{L}\p{M}\p{N}_])(?:"# + phrases + #")(?![\p{L}\p{M}\p{N}_])"#
    guard let words = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else {
      return text
    }
    let source = text as NSString
    var end = 0
    var result = ""
    for match in words.matches(in: text, range: NSRange(location: 0, length: source.length)) {
      let word = source.substring(with: match.range)
      result += source.substring(with: NSRange(location: end, length: match.range.location - end))
      result += vocabulary[Self.vocabularyKey(word)] ?? word
      if result.utf8.count > 131_072 { return text }
      end = NSMaxRange(match.range)
    }
    result += source.substring(from: end)
    return result.utf8.count <= 131_072 ? result : text
  }

  package func format(_ text: String) -> String {
    var result = text.trimmingCharacters(in: .whitespacesAndNewlines)
    result = applyVocabulary(to: result)
    if let newline {
      let word = NSRegularExpression.escapedPattern(for: newline)
      result = result.replacingOccurrences(
        of: #"(?i)\h*(?<![\p{L}\p{N}_])"# + word + #"(?![\p{L}\p{N}_])\h*"#,
        with: "\n", options: .regularExpression)
    }
    guard let last = result.last else { return result }
    switch punctuation {
    case .trim where last == "." && !result.hasSuffix(".."): result.removeLast()
    case .sentence where last.isLetter || last.isNumber: result += "."
    default: break
    }
    return result
  }
}
