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
  /// The seconds between two sentences.
  package static let pause = 0.45
  /// The seconds between two parts of a long sentence.
  private static let breath = 0.12

  /// A new number starts another speech.
  package let serial: Int
  package let phrases: [Phrase]

  package var seconds: Double { phrases.last?.end ?? 0 }

  /// A recorded sentence takes its real length, the others the usual pace.
  package init(_ text: String, after last: Speech?, lengths: [String: Double] = [:]) {
    serial = (last?.serial ?? 0) + 1
    var time = 0.0
    phrases = Self.sentences(text).flatMap { sentence in
      let phrases = Self.phrases(of: sentence, from: time, lasting: lengths[sentence])
      time = (phrases.last?.end ?? time) + Self.pause
      return phrases
    }
  }

  private static func phrases(of sentence: String, from start: Double, lasting length: Double?)
    -> [Phrase]
  {
    let parts = parts(sentence)
    let usual = parts.map { max(0.7, Double($0.count) * pace) }
    let total = usual.reduce(0, +) + Double(parts.count - 1) * breath
    let stretch = length.map { $0 / total } ?? 1
    var time = start
    return zip(parts, usual).map { part, seconds in
      let phrase = Phrase(text: part, start: time, end: time + seconds * stretch)
      time = phrase.end + breath * stretch
      return phrase
    }
  }

  /// The sentences with single spaces between their words.
  package static func sentences(_ text: String) -> [String] {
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
