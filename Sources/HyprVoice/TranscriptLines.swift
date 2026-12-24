import AppKit
import CoreText

/// Keep one outgoing line above the three readable rows.
package struct TranscriptLines {
  static var font: NSFont { .systemFont(ofSize: 17, weight: .medium) }
  static let inset: CGFloat = 19
  static let rowHeight: CGFloat = 24
  private static let padding: CGFloat = 15
  package struct Row: Identifiable {
    package let id: Int
    package let text: String
    package let y: CGFloat
  }

  package let rows: [Row]
  package let height: CGFloat
  package var overflows: Bool { rows.count > 3 }

  /// The card height for up to three rows.
  static func height(rows: Int) -> CGFloat { 2 * padding + CGFloat(min(3, rows)) * rowHeight }

  /// Always catch up with a long recognition update within ten frames.
  package static func steps(from previous: String, to next: String, reduced: Bool) -> [Substring] {
    var steps = [next[...]]
    guard !reduced, next.hasPrefix(previous) else { return steps }
    var prefix = next.dropLast()
    while steps.count < 10, prefix.utf8.count > previous.utf8.count {
      steps.append(prefix)
      prefix = prefix.dropLast()
    }
    return steps.reversed()
  }

  package init(_ words: String, width: CGFloat) {
    let lines = Self.wrap(words, width: max(1, width - 2 * Self.inset))
    let first = max(0, lines.count - 3)
    rows = lines.indices.suffix(4).map { index in
      Row(id: index, text: lines[index], y: Self.padding + CGFloat(index - first) * Self.rowHeight)
    }
    height = Self.height(rows: lines.count)
  }

  private static func wrap(_ words: String, width: CGFloat) -> [String] {
    let text = NSAttributedString(string: words, attributes: [.font: font])
    let typesetter = CTTypesetterCreateWithAttributedString(text)
    let source = words as NSString
    var lines: [String] = []
    var start = 0
    while start < text.length {
      let length = CTTypesetterSuggestLineBreak(typesetter, start, width)
      guard length > 0 else { break }
      let range = NSRange(location: start, length: length)
      let line = source.substring(with: range)
        .trimmingCharacters(in: .whitespacesAndNewlines)
      if !line.isEmpty { lines.append(line) }
      start += length
    }
    return lines
  }
}
