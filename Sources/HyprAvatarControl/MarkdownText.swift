import Foundation

/// The lines of paragraphs and quotations. A paragraph and a hard break begin a new line, other breaks are blanks.
struct MarkdownText {
  private var source = ""

  var isEmpty: Bool { source.isEmpty }
  /// Nothing on a card is empty.
  var text: String? {
    let text = Self.plain(source)
    return text.isEmpty ? nil : text
  }

  mutating func add(_ line: String) {
    source += (source.isEmpty || source.hasSuffix("\n") ? "" : " ") + line
  }

  mutating func endParagraph() {
    if !source.isEmpty, !source.hasSuffix("\n") { source += "\n" }
  }

  /// The text without the marks of emphasis, links, code and HTML. Other words in angle brackets stay.
  static func plain(_ text: String) -> String {
    let options = AttributedString.MarkdownParsingOptions(
      interpretedSyntax: .inlineOnlyPreservingWhitespace)
    guard let styled = try? AttributedString(markdown: text, options: options) else { return text }
    let plain = styled.runs.reduce(into: "") { plain, run in
      let part = String(styled[run.range].characters)
      let isHTML = run.inlinePresentationIntent?.contains(.inlineHTML) == true
      plain += isHTML ? part.replacing(/(?s)<!--.*?-->|<[^>]*>/) { visible(String($0.0)) } : part
    }
    return plain.replacing(/\s*\n\s*/, with: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// What remains of a tag. The end of a block begins a new line.
  private static func visible(_ tag: String) -> String {
    if tag.wholeMatch(of: /(?i)<(br\s*\/?|\/(p|div|li|summary|h[1-6]))\s*>/) != nil { return "\n" }
    let names =
      /(?i)<\/?(a|b|big|center|code|del|details|div|em|font|h[1-6]|hr|i|ins|kbd|li|mark|ol|p|s|small|span|strong|sub|summary|sup|u|ul)(\s+[\w\-]+=.*|\s+open)?\s*\/?>/
    return tag.hasPrefix("<!--") || tag.wholeMatch(of: names) != nil ? "" : tag
  }
}
