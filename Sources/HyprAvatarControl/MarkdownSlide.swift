import Foundation
import HyprIPC

/// Collects the blocks of one slide and describes it with the fields of avatar.deck.open.
struct MarkdownSlide {
  private var title: String?
  private var lines: [String] = []
  private var items: [(text: String, isDone: Bool?)] = []
  private var revealsItems = false
  private var rows: [[String]] = []
  private var code: String?
  private var picture: String?
  private var notes: [String] = []
  private var words: [String] = []
  private var extras: Message = [:]
  private(set) var isEmpty = true

  mutating func add(_ block: MarkdownBlock) throws {
    isEmpty = false
    switch block {
    case .rule: break
    case .heading(let text): title = Self.plain(text)
    case .text(let line): lines.append(line)
    case .item(let text, let marker, let isDone):
      items.append((text, isDone))
      revealsItems = revealsItems || marker == "*"
    case .continuation(let text): items[items.count - 1].text += " " + text
    case .row(let cells):
      if !cells.allSatisfy({ $0.wholeMatch(of: /:?-+:?/) != nil }) {
        rows.append(cells.map(Self.plain))
      }
    case .picture(let file): try Self.set(&picture, file, "picture")
    case .code(let text, language: "slide"):
      extras.merge(try Self.decoded(text)) { $1 }
    case .code(let text, _): try Self.set(&code, text, "block of source code")
    case .comment(let text): note(text)
    }
  }

  /// A picture alone fills the slide. Otherwise it stands on the card.
  var fields: Message {
    var card: Message = [:]
    card["title"] = title
    card["text"] = lines.isEmpty ? nil : Self.plain(lines.joined(separator: " "))
    if items.contains(where: { $0.isDone != nil }) {
      card["steps"] = items.map {
        ["text": Self.plain($0.text), "state": $0.isDone == true ? "done" : "open"]
      }
    } else if !items.isEmpty {
      card["items"] = items.map { Self.plain($0.text) }
    }
    if let columns = rows.first {
      card["table"] = ["columns": columns, "rows": Array(rows.dropFirst())]
    }
    card["code"] = code
    card.merge(extras["card"] as? Message ?? [:]) { $1 }

    var slide: Message = [:]
    slide["notes"] = notes.isEmpty ? nil : notes.joined(separator: "\n")
    slide["say"] = words.isEmpty ? nil : words.joined(separator: " ")
    slide["shown"] = revealsItems ? 1 : nil
    slide.merge(extras) { $1 }
    if !card.isEmpty {
      card["picture"] = card["picture"] ?? picture
      slide["card"] = card
    } else if let picture {
      slide["file"] = picture
    }
    return slide
  }

  /// A comment that begins with say: holds the words of the figure.
  private mutating func note(_ text: String) {
    if let match = text.wholeMatch(of: /(?s)say:\s*(.+)/) {
      words.append(String(match.1))
    } else if !text.isEmpty {
      notes.append(text)
    }
  }

  private static func set(_ part: inout String?, _ value: String, _ name: String) throws {
    guard part == nil else { throw CommandError("A slide has only one \(name)") }
    part = value
  }

  private static func decoded(_ json: String) throws -> Message {
    guard let fields = try? Wire.decode(json) else {
      throw CommandError("Expected a JSON object in the slide block")
    }
    return fields
  }

  /// The text without the marks of emphasis, links and code.
  private static func plain(_ text: String) -> String {
    let options = AttributedString.MarkdownParsingOptions(
      interpretedSyntax: .inlineOnlyPreservingWhitespace)
    return (try? AttributedString(markdown: text, options: options)).map { String($0.characters) }
      ?? text
  }
}
