import Foundation

/// What a person says in a recording and when.
package struct Transcript: Codable, Equatable, Sendable {
  package struct Word: Codable, Equatable, Sendable {
    package let text: String
    package let start: Double
    package let end: Double

    package init(_ text: String, from start: Double, to end: Double) {
      (self.text, self.start, self.end) = (text, start, end)
    }

    /// Only letters and digits count, because nobody remembers the punctuation.
    fileprivate var plain: String { Transcript.plain(text) }
  }

  package let language: String
  /// The length of the whole recording.
  package let seconds: Double
  /// Empty if macOS has no speech model for the language.
  package let words: [Word]

  package init(language: String, seconds: Double, words: [Word]) {
    (self.language, self.seconds, self.words) = (language, seconds, words)
  }

  /// A new sentence begins after a full stop or a long silence.
  package var sentences: [[Word]] {
    words.reduce(into: [[Word]]()) { sentences, word in
      if let last = sentences.last?.last, !last.endsSentence, word.start - last.end < 1.5 {
        sentences[sentences.count - 1].append(word)
      } else {
        sentences.append([word])
      }
    }
  }

  /// The time of the first word of a quote that begins after this time. A quote holds whole words.
  func start(of quote: String, after last: Double) -> Double? {
    let wanted = Self.plain(quote)
    guard !wanted.isEmpty else { return nil }
    let index = words.indices.first { index in
      guard words[index].start > last, !words[index].plain.isEmpty else { return false }
      var heard = ""
      for word in words[index...] where heard.count < wanted.count { heard += word.plain }
      return heard == wanted
    }
    return index.map { words[$0].start }
  }

  private static func plain(_ text: String) -> String {
    text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
      .filter { $0.isLetter || $0.isNumber }
  }
}

extension Transcript.Word {
  fileprivate var endsSentence: Bool { text.last.map(".!?…".contains) ?? false }
}
