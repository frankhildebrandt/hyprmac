import Foundation

/// What the figure says. Every phrase is short enough for a subtitle and has its own time.
package struct Speech: Codable, Equatable, Sendable {
  package struct Phrase: Codable, Equatable, Sendable {
    package let text: String
    package let start: Double
    package let end: Double
  }

  package static let limit = 4000
  private static let phraseLimit = 88
  /// The usual pace of a presenter, in seconds per character.
  private static let pace = 0.066

  /// A new number starts another speech.
  package let serial: Int
  package let phrases: [Phrase]

  package var seconds: Double { phrases.last?.end ?? 0 }

  package init(_ text: String, after last: Speech?) {
    serial = (last?.serial ?? 0) + 1
    var time = 0.0
    phrases = Self.sentences(text).flatMap { sentence in
      let parts = Self.parts(sentence)
      return parts.enumerated().map { index, part in
        let phrase = Phrase(
          text: part, start: time, end: time + max(0.7, Double(part.count) * Self.pace))
        time = phrase.end + (index == parts.count - 1 ? 0.45 : 0.12)
        return phrase
      }
    }
  }

  private static func sentences(_ text: String) -> [String] {
    var list: [String] = []
    text.enumerateSubstrings(in: text.startIndex..., options: .bySentences) { sentence, _, _, _ in
      let words = sentence?.split(whereSeparator: \.isWhitespace).joined(separator: " ") ?? ""
      if !words.isEmpty { list.append(words) }
    }
    return list
  }

  /// Break a long sentence after a comma if one is near the end, otherwise between two words.
  private static func parts(_ sentence: String) -> [String] {
    var parts: [String] = []
    var line: [Substring] = []
    var length = 0
    func close(_ count: Int) {
      parts.append(line.prefix(count).joined(separator: " "))
      line.removeFirst(count)
      length = line.reduce(0) { $0 + $1.count + 1 }
    }
    for word in sentence.split(separator: " ") {
      if !line.isEmpty, length + word.count > phraseLimit {
        let comma = line.lastIndex { $0.last.map(",;:–".contains) ?? false }
        close(comma.map { $0 + 1 }.flatMap { $0 * 2 > line.count ? $0 : nil } ?? line.count)
      }
      line.append(word)
      length += word.count + 1
    }
    if !line.isEmpty { close(line.count) }
    return parts
  }
}
