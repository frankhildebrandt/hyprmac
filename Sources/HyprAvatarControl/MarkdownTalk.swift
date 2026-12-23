import Foundation
import HyprIPC

/// Turns a Markdown document into the fields of avatar.deck.open. A heading or a rule begins a slide.
enum MarkdownTalk {
  static func fields(_ markdown: String) throws -> Message {
    let lines = markdown.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)[...]
    let head = head(lines)
    var talk = Dictionary(head?.fields ?? []) { $1 }
    talk["slides"] = try slides(head?.rest ?? lines)
    return talk
  }

  private static func slides(_ lines: ArraySlice<Substring>) throws -> [Message] {
    let blocks = MarkdownReader(lines).reduce(into: [[MarkdownBlock]]()) { slides, block in
      if slides.isEmpty || block.beginsSlide { slides.append([]) }
      slides[slides.count - 1].append(block)
    }.filter { $0.contains { $0 != .rule && $0 != .blank } }
    return try SlideFaults.map(blocks, title: \.title) { blocks in
      var slide = MarkdownSlide()
      for block in blocks { try slide.add(block) }
      return slide.fields
    }
  }

  /// Many editors keep these facts about a document at its head. A talk does not need them.
  private static let ignored = ["title", "author", "date"]

  /// Lines such as "size: normal" between two rules at the beginning.
  private static func head(
    _ lines: ArraySlice<Substring>
  ) -> (fields: [(String, Any)], rest: ArraySlice<Substring>)? {
    guard lines.first == "---", let end = lines.dropFirst().firstIndex(of: "---") else {
      return nil
    }
    let entries = lines[..<end].dropFirst().filter { !$0.allSatisfy(\.isWhitespace) }
    let fields = entries.compactMap { line in
      line.wholeMatch(of: /(\w+):\s*(.+?)\s*/).map { (String($0.1), value($0.2)) }
    }
    return fields.isEmpty || fields.count < entries.count
      ? nil : (fields.filter { !ignored.contains($0.0) }, lines[end...].dropFirst())
  }

  private static func value(_ text: Substring) -> Any {
    let number = Double(text).flatMap { $0.isFinite ? $0 : nil }
    return Bool(String(text)) as Any? ?? number ?? String(text)
  }
}

extension MarkdownBlock {
  fileprivate var beginsSlide: Bool {
    if case .heading = self { true } else { self == .rule }
  }
}

extension [MarkdownBlock] {
  fileprivate var title: String? {
    lazy.compactMap { if case .heading(let text) = $0 { MarkdownText.plain(text) } else { nil } }
      .first
  }
}
