import Foundation
import HyprIPC

/// Reads a flowchart of Mermaid as the nodes and links of a flow. The stage has its own colours, groups and directions.
struct Mermaid {
  private var order: [String] = []
  private var boxes: [String: Box] = [:]
  private var links: [Message] = []
  /// Links can lead to a whole group. The flow then has a box with its name.
  private var groups: [String: String] = [:]

  private struct Box {
    var text: String?
    var shape: Card.Flow.Node.Shape?
  }

  static func isFlowchart(_ source: String) -> Bool {
    lines(source).first?.text.prefixMatch(of: header) != nil
  }

  static func fields(_ source: String) throws -> Message {
    guard isFlowchart(source) else {
      throw CommandError("Expected a flowchart of Mermaid. It begins with flowchart LR")
    }
    var chart = Mermaid()
    for (index, (number, text)) in lines(source).enumerated() {
      let rest = index == 0 ? text.trimmingPrefix(header) : text[...]
      for statement in statements(rest) {
        if statement.prefixMatch(of: look) != nil {
          chart.name(statement)
          continue
        }
        guard chart.read(statement) else {
          throw CommandError("Cannot read line \(number) of the flowchart: \(statement)")
        }
      }
    }
    return chart.fields
  }

  private var fields: Message {
    let nodes = order.map { id -> Message in
      var node: Message = ["id": id, "text": boxes[id]?.text ?? groups[id] ?? id]
      node["shape"] = boxes[id]?.shape?.rawValue
      return node
    }
    return ["nodes": nodes, "links": links]
  }

  private mutating func name(_ statement: Substring) {
    guard let group = statement.wholeMatch(of: /subgraph\s+([\p{L}\p{N}_\-.]+)\s*\[(.+)\]\s*/)
    else { return }
    groups[String(group.1)] = Self.plain(group.2)
  }

  /// Boxes, or several of them with links between them. Returns false if something is left over.
  private mutating func read(_ statement: Substring) -> Bool {
    var rest = statement
    guard var sources = group(&rest) else { return false }
    while let label = Self.link(&rest) {
      guard let targets = group(&rest) else { return false }
      for source in sources {
        for target in targets {
          var link: Message = ["from": source, "to": target]
          link["text"] = Self.plain(label)
          links.append(link)
        }
      }
      sources = targets
    }
    return rest.isEmpty
  }

  /// Names between & share their links.
  private mutating func group(_ rest: inout Substring) -> [String]? {
    var names: [String] = []
    repeat {
      guard let name = box(&rest) else { return nil }
      names.append(name)
    } while Self.take(/\s*&\s*/, from: &rest) != nil
    return names
  }

  private mutating func box(_ rest: inout Substring) -> String? {
    guard let name = Self.take(/\s*[\p{L}\p{N}_]+(?:[\-.][\p{L}\p{N}_]+)*/, from: &rest) else {
      return nil
    }
    let id = name.trimmingPrefix(while: { $0.isWhitespace })
    if boxes[String(id)] == nil {
      order.append(String(id))
      boxes[String(id)] = Box()
    }
    if let frame = Self.frames.first(where: { rest.hasPrefix($0.open) }) {
      guard let text = Self.text(in: frame, &rest) else { return nil }
      if boxes[String(id)]?.text == nil {
        boxes[String(id)] = Box(text: Self.plain(text), shape: frame.shape)
      }
    }
    _ = Self.take(/:::\w+(?:-\w+)*/, from: &rest)
    _ = Self.take(/\s+/, from: &rest)
    return String(id)
  }

  private typealias Frame = (open: String, close: String, shape: Card.Flow.Node.Shape?)

  /// The longer signs come first.
  private static var frames: [Frame] {
    [
      ("(((", ")))", .round), ("((", "))", .round), ("([", "])", .round), ("[(", ")]", .store),
      ("[[", "]]", nil), ("[/", "]", nil), ("[\\", "]", nil), ("{{", "}}", nil),
      ("{", "}", .decision), ("[", "]", nil), ("(", ")", nil), (">", "]", nil),
    ]
  }

  /// Quoted text can hold the sign that ends the frame.
  private static func text(in frame: Frame, _ rest: inout Substring) -> Substring? {
    let inner = rest.dropFirst(frame.open.count)
    let start = inner.first == "\"" ? inner.dropFirst().firstIndex(of: "\"") : inner.startIndex
    guard let start, let end = inner[start...].firstRange(of: frame.close) else { return nil }
    rest = inner[end.upperBound...]
    let text = inner[..<end.lowerBound]
    guard frame.open == "[/" || frame.open == "[\\" else { return text }
    // Without a slant at the end the first sign belongs to the text, such as in the path of an address.
    return text.last == "/" || text.last == "\\" ? text.dropLast() : frame.open.suffix(1) + text
  }

  /// The text of the next link, which is empty for a plain one.
  private static func link(_ rest: inout Substring) -> Substring? {
    let plain =
      /<?(?:-{2,}>|-{2,}[xo](?=[\s|])|-{3,}|={2,}>|={2,}[xo](?=[\s|])|={3,}|-\.+-(?:>|[xo](?=[\s|]))?)/
    let labelled =
      /<?(?:--|==|-\.)\s*(.+?)\s*(?:-{2,}>|-{2,}[xo](?=\s)|-{3,}|={2,}>|={2,}[xo](?=\s)|={3,}|\.+-(?:>|[xo](?=\s))?)/
    if take(plain, from: &rest) != nil {
      return take(/\s*\|(".*?"|[^|]*)\|/, from: &rest)?.1 ?? ""
    }
    return take(labelled, from: &rest)?.1
  }

  private static func take<Output>(
    _ regex: Regex<Output>, from rest: inout Substring
  ) -> Output? {
    guard let match = rest.prefixMatch(of: regex) else { return nil }
    rest = rest[match.range.upperBound...]
    return match.output
  }

  /// One line without quotation marks and emphasis.
  private static func plain(_ text: Substring) -> String? {
    let words = text.trimmingCharacters(in: .whitespaces.union(["\"", "`"]))
    let plain = MarkdownText.plain(words.replacing("\\n", with: " ")).replacing("\n", with: " ")
    return plain.isEmpty ? nil : plain
  }

  private static var header: Regex<Substring> {
    /(?:flowchart|graph)\b(?:\s+(?:TB|TD|BT|RL|LR)\b)?/
  }

  /// Statements about groups, colours and clicks.
  private static var look: Regex<(Substring, Substring)> {
    /(subgraph|end|direction|classDef|class|style|linkStyle|click|accTitle|accDescr)(?=\s|:|$)/
  }

  /// Everything except comments and the facts at the head, with the numbers of the lines. Several blanks count as one.
  private static func lines(_ source: String) -> [(number: Int, text: String)] {
    var lines = source.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
      .enumerated().map {
        (number: $0 + 1, text: $1.trimmingCharacters(in: .whitespaces).replacing(/\s+/, with: " "))
      }
      .filter { !$0.text.isEmpty && !$0.text.hasPrefix("%%") }
    if lines.first?.text == "---",
      let end = lines.dropFirst().firstIndex(where: { $0.text == "---" })
    {
      lines.removeSubrange(...end)
    }
    return lines
  }

  /// A semicolon ends a statement, except between quotation marks.
  private static func statements(_ line: Substring) -> [Substring] {
    var isQuoted = false
    return line.split { character in
      if character == "\"" { isQuoted.toggle() }
      return character == ";" && !isQuoted
    }.map { $0.trimmingPrefix(while: { $0.isWhitespace }) }.filter { !$0.isEmpty }
  }
}
