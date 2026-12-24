import Foundation
import HyprIPC

/// Reads a sequence diagram of Mermaid as the actors and messages of a card.
struct MermaidSequence {
  private var order: [String] = []
  private var names: [String: String] = [:]
  private var messages: [(from: String, to: String, text: String, isReply: Bool)] = []

  static func isDiagram(_ source: String) -> Bool {
    Mermaid.lines(source).first?.text.prefixMatch(of: /sequenceDiagram\b/) != nil
  }

  /// Others stay source code in a talk, as every sequence diagram once did.
  static func fitsCard(_ source: String) -> Bool {
    isDiagram(source) && (try? Card.Sequence(source)) != nil
  }

  static func fields(_ source: String) throws -> Message {
    guard isDiagram(source) else {
      throw CommandError("Expected a diagram of Mermaid that begins with sequenceDiagram")
    }
    var diagram = MermaidSequence()
    for (number, line) in Mermaid.lines(source).dropFirst() {
      let isRead = diagram.introduce(line) || diagram.send(line)
      guard isRead || line.prefixMatch(of: frame) != nil else {
        throw CommandError("Cannot read line \(number) of the sequence diagram: \(line)")
      }
    }
    return diagram.fields
  }

  private var fields: Message {
    func name(_ id: String) -> String { names[id] ?? id }
    let messages = messages.map { message -> Message in
      [
        "from": name(message.from), "to": name(message.to), "text": message.text,
        "reply": message.isReply,
      ]
    }
    return ["actors": order.map(name), "messages": messages]
  }

  private mutating func introduce(_ line: String) -> Bool {
    let actor = /(?:create )?(?:participant|actor) ([^:]+?)(?: as (.+))?/
    guard let match = line.wholeMatch(of: actor) else { return false }
    let id = String(match.1)
    add(id)
    names[id] = match.2.flatMap(Mermaid.plain)
    return true
  }

  private mutating func send(_ line: String) -> Bool {
    let arrow = /([^:]+?) ?(?:<<)?(--?)>>? ?[+\-]? ?([^:]+?) ?: ?(.+)/
    let crossed = /([^:]+?) ?(--?)[x)] ?[+\-]? ?([^:]+?) ?: ?(.+)/
    guard let match = line.wholeMatch(of: arrow) ?? line.wholeMatch(of: crossed),
      let text = Mermaid.plain(match.4)
    else { return false }
    let (from, to) = (String(match.1), String(match.3))
    add(from)
    add(to)
    messages.append((from, to, text, match.2.count == 2))
    return true
  }

  private mutating func add(_ id: String) { if !order.contains(id) { order.append(id) } }

  /// Statements about notes, groups and times of activity. Actors may have the same names.
  private static var frame: Regex<(Substring, Substring)> {
    /(?i)(autonumber|note|loop|alt|else|opt|par|and|critical|option|break|rect|box|end|activate|deactivate|destroy|title|accTitle|accDescr|links?)(?=\s|:|$)/
  }
}
