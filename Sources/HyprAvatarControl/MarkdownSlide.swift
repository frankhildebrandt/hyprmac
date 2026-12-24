import Foundation
import HyprIPC

/// Collects the blocks of one slide and describes it with the fields of avatar.deck.open.
struct MarkdownSlide {
  private var title: String?
  private var opening = MarkdownText()
  private var closing = MarkdownText()
  private var list = MarkdownList()
  private var rows: [[String]] = []
  private var code: String?
  /// A flowchart of Mermaid.
  private var flow: String?
  /// A sequence diagram of Mermaid.
  private var sequence: String?
  private var pictures: [Message] = []
  private var notes: [String] = []
  private var words: [String] = []
  private var extras: Message = [:]

  mutating func add(_ block: MarkdownBlock) throws {
    switch block {
    case .rule: break
    case .blank:
      opening.endParagraph()
      closing.endParagraph()
    case .heading(let text): title = MarkdownText.plain(text)
    case .text(let line): if content.isEmpty { opening.add(line) } else { closing.add(line) }
    case .item(let text, let marker, let isDone, let isDetail):
      guard list.isEmpty || closing.isEmpty else {
        throw CommandError(
          "A card has no place for text between two lists. Indent the points below a point of their own, or begin a new slide."
        )
      }
      list.add(text, marker: marker, isDone: isDone, isDetail: isDetail)
    case .continuation(let text): list.extend(text)
    case .row(let cells):
      if !cells.allSatisfy({ $0.wholeMatch(of: /:?-+:?/) != nil }) {
        rows.append(cells.map(MarkdownText.plain))
      }
    case .picture(let file, _) where file.contains("://"):
      throw CommandError("Save the picture on this Mac first and name the file: " + file)
    case .picture(let file, let label):
      var picture: Message = ["file": file]
      picture["label"] = label.isEmpty ? nil : MarkdownText.plain(label)
      pictures.append(picture)
    case .code(let text, language: "slide"):
      extras.merge(try Self.decoded(text)) { $1 }
    case .code(let text, language: "mermaid") where Mermaid.isFlowchart(text):
      try Self.set(&flow, text, "flowchart")
    case .code(let text, language: "mermaid") where MermaidSequence.isDiagram(text):
      try Self.set(&sequence, text, "sequence diagram")
    case .code(let text, _): try Self.set(&code, text, "block of source code")
    case .comment(let text): note(text)
    }
  }

  /// The points, the table, the source code, the diagrams and several pictures. A card accepts only one of them.
  private var content: Message {
    var content = list.fields
    if let columns = rows.first {
      content["table"] = ["columns": columns, "rows": Array(rows.dropFirst())]
    }
    content["code"] = code
    content["flow"] = flow
    content["sequence"] = sequence
    content["pictures"] = pictures.count > 1 ? pictures : nil
    return content
  }

  /// A picture alone fills the slide. Otherwise it stands on the card.
  var fields: Message {
    var card = content
    card[card.isEmpty ? "text" : "lead"] = opening.text
    card["text"] = card["text"] ?? closing.text
    card["title"] = title
    card.merge(extras["card"] as? Message ?? [:]) { $1 }

    var slide: Message = [:]
    slide["notes"] = notes.isEmpty ? nil : notes.joined(separator: "\n")
    slide["say"] = words.isEmpty ? nil : words.joined(separator: " ")
    slide["shown"] = list.revealsPoints ? 1 : nil
    slide.merge(extras) { $1 }
    let picture = pictures.count == 1 ? pictures[0]["file"] : nil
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
}
