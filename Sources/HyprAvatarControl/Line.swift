import Foundation

/// One sentence of the figure and how it is spoken.
package struct Line: Hashable, Sendable {
  /// The words as the subtitles show them.
  package let text: String
  /// The words together with sounds such as <sigh>.
  package let script: String
  /// The manner of speaking, such as whispering. Missing for the usual one.
  package let direction: String?

  package var isDirected: Bool { direction != nil || script != text }

  private static let invisible = "\u{2060}"
  private nonisolated(unsafe) static let sound = /<[A-Za-z][A-Za-z \-]+>/
  /// Brackets with letters, or empty ones. After a letter or in front of a link they belong to the text.
  private nonisolated(unsafe) static let mark =
    /(?<before>^|[^\p{L}\p{N}])\[(?<direction>[^\[\]]*\p{L}[^\[\]]*|\s*)\](?!\()/

  /// All sentences of a text. A direction in square brackets lasts until the next one, and empty brackets end it.
  package static func all(in text: String) -> [Line] {
    var lines: [Line] = []
    var (rest, direction) = (text[...], String?.none)
    while let match = rest.firstMatch(of: mark) {
      lines += passage(rest[..<match.before.endIndex], direction)
      let next = spaced(match.direction)
      direction = next.isEmpty ? nil : next
      rest = rest[match.range.upperBound...]
    }
    return lines + passage(rest, direction)
  }

  /// The sentences between two directions. Unlike a sound in brackets, an invisible mark in its place does not
  /// disturb the search for the end of a sentence.
  private static func passage(_ text: Substring, _ direction: String?) -> [Line] {
    var sounds = text.matches(of: sound).map(\.output)[...]
    let marked = text.replacing(invisible, with: "").replacing(sound, with: invisible)
    var lines: [Line] = []
    marked.enumerateSubstrings(in: marked.startIndex..., options: .bySentences) {
      sentence, _, _, _ in
      let parts = (sentence ?? "").split(separator: invisible, omittingEmptySubsequences: false)
      let text = spaced(parts.joined())
      let script = parts.dropFirst().reduce(String(parts.first ?? "")) {
        $0 + (sounds.popFirst() ?? "") + $1
      }
      if !text.isEmpty {
        lines.append(Line(text: text, script: spaced(script), direction: direction))
      }
    }
    return lines
  }

  /// The words with single spaces between them.
  private static func spaced(_ text: some StringProtocol) -> String {
    text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
  }
}
