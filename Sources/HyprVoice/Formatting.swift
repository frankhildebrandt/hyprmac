import Foundation

extension VoiceProfile {
  enum Punctuation: String { case keep, trim, sentence }

  package func format(_ text: String) -> String {
    var result = text.trimmingCharacters(in: .whitespacesAndNewlines)
    for (phrase, spelling) in vocabulary.sorted(by: { $0.key.count > $1.key.count }) {
      let word = NSRegularExpression.escapedPattern(for: phrase)
      result = result.replacingOccurrences(
        of: #"(?i)(?<![\p{L}\p{N}_])"# + word + #"(?![\p{L}\p{N}_])"#,
        with: NSRegularExpression.escapedTemplate(for: spelling), options: .regularExpression)
      if result.utf8.count > 131_072 { return text }
    }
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
