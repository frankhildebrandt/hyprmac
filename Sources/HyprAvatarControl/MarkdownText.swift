import Foundation

/// The lines of paragraphs and quotations. A paragraph and a hard break begin a new line, other breaks are blanks.
struct MarkdownText {
  private var source = ""

  var isEmpty: Bool { source.isEmpty }
  /// Nothing on a card is empty.
  var text: String? {
    let text = Self.plain(source).trimmingCharacters(in: .whitespacesAndNewlines)
    return text.isEmpty ? nil : text
  }

  mutating func add(_ line: String) {
    source += (source.isEmpty || source.hasSuffix("\n") ? "" : " ") + line
  }

  mutating func endParagraph() {
    if !source.isEmpty, !source.hasSuffix("\n") { source += "\n" }
  }

  /// The text without the marks of emphasis, links, code and HTML.
  static func plain(_ text: String) -> String {
    let options = AttributedString.MarkdownParsingOptions(
      interpretedSyntax: .inlineOnlyPreservingWhitespace)
    guard let styled = try? AttributedString(markdown: text, options: options) else { return text }
    return styled.runs.reduce(into: "") { plain, run in
      let part = String(styled[run.range].characters)
      let isTag = run.inlinePresentationIntent?.contains(.inlineHTML) == true
      plain += !isTag ? part : endsLine(part) ? "\n" : ""
    }.replacing(/\n\s+/, with: "\n")
  }

  private static func endsLine(_ tag: String) -> Bool {
    tag.prefixMatch(of: /(?i)<(br|\/(p|div|li|summary|h[1-6]))\b/) != nil
  }
}
