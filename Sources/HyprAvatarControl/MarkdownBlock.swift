import Foundation

/// The parts of a Markdown document that matter for a slide.
enum MarkdownBlock: Equatable {
  case rule
  case heading(String)
  /// One line of a paragraph or a quotation.
  case text(String)
  case item(String, marker: Character, isDone: Bool?)
  /// The text continues the previous list item.
  case continuation(String)
  case row([String])
  case picture(String)
  case code(String, language: String)
  case comment(String)
}

/// Reads a document line by line without the empty ones. Only source code and comments span several lines.
struct MarkdownReader: Sequence, IteratorProtocol {
  private var lines: ArraySlice<Substring>
  private var isInList = false

  init(_ lines: ArraySlice<Substring>) { self.lines = lines }

  mutating func next() -> MarkdownBlock? {
    lines = lines.drop { $0.allSatisfy(\.isWhitespace) }
    guard let line = lines.popFirst() else { return nil }
    let text = line.trimmingCharacters(in: .whitespaces)
    if isInList, line.first?.isWhitespace == true, Self.item(text) == nil {
      return .continuation(text)
    }
    let block = fence(text) ?? comment(text) ?? Self.block(text)
    if case .item = block { isInList = true } else { isInList = false }
    return block
  }

  private static func block(_ text: String) -> MarkdownBlock {
    if text.wholeMatch(of: /-{3,}|\*{3,}|_{3,}/) != nil { return .rule }
    if let match = text.wholeMatch(of: /#{1,6}\s+(.+?)(\s+#+)?/) {
      return .heading(String(match.1))
    }
    if let match = text.wholeMatch(of: /!\[.*?\]\(<?(.+?)>?(\s+".*")?\)/) {
      return .picture(String(match.1))
    }
    if text.hasPrefix("|") { return .row(cells(text)) }
    if text.hasPrefix(">") { return block(text.dropFirst().trimmingCharacters(in: .whitespaces)) }
    return item(text) ?? .text(text)
  }

  private static func item(_ text: String) -> MarkdownBlock? {
    guard let match = text.wholeMatch(of: /([-*+]|[0-9]+[.)])\s+(?:\[([ xX])\]\s+)?(.+)/),
      let marker = match.1.last
    else { return nil }
    return .item(String(match.3), marker: marker, isDone: match.2.map { $0 != " " })
  }

  /// A cell can hold an escaped bar.
  private static func cells(_ text: String) -> [String] {
    let bar = "\u{0}"
    return text.replacing(#"\|"#, with: bar).split(separator: "|", omittingEmptySubsequences: false)
      .dropFirst().dropLast(text.hasSuffix("|") ? 1 : 0)
      .map { $0.replacing(bar, with: "|").trimmingCharacters(in: .whitespaces) }
  }

  private mutating func fence(_ text: String) -> MarkdownBlock? {
    guard let match = text.wholeMatch(of: /(`{3,}|~{3,})\s*([^`]*)/) else { return nil }
    let code = lines.prefix { !$0.trimmingCharacters(in: .whitespaces).hasPrefix(match.1) }
    lines = lines.dropFirst(code.count + 1)
    return .code(code.joined(separator: "\n"), language: String(match.2))
  }

  private mutating func comment(_ text: String) -> MarkdownBlock? {
    guard text.hasPrefix("<!--") else { return nil }
    var comment = String(text.dropFirst(4))
    while !comment.contains("-->"), let line = lines.popFirst() { comment += "\n" + line }
    let content = comment.prefix(
      upTo: comment.firstRange(of: "-->")?.lowerBound ?? comment.endIndex)
    return .comment(content.trimmingCharacters(in: .whitespacesAndNewlines))
  }
}
