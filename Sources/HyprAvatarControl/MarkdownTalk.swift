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
    var slides = [MarkdownSlide()]
    for block in MarkdownReader(lines) {
      if block.beginsSlide, slides.last?.isEmpty == false { slides.append(MarkdownSlide()) }
      if block == .rule { continue }
      do { try slides[slides.count - 1].add(block) } catch let error as CommandError {
        throw CommandError("In slide \(slides.count): " + error.message)
      }
    }
    return slides.filter { !$0.isEmpty }.map(\.fields)
  }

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
      ? nil : (fields, lines[end...].dropFirst())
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
