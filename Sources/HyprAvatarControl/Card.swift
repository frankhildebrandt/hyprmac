import CryptoKit
import Foundation
import HyprIPC

/// A slide that HyprAvatar draws itself from text and values. Every part is optional.
package struct Card: Codable, Equatable, Sendable {
  package struct Amount: Codable, Equatable, Sendable {
    package var value: Double
    package var unit: String?
  }

  package struct Entry: Codable, Equatable, Sendable {
    package let label: String
    package var value: Double
  }

  package struct Chart: Codable, Equatable, Sendable {
    package enum Kind: String, CaseIterable, Codable, Sendable { case bars, line, ring }
    package let kind: Kind
    package var values: [Entry]
    package let unit: String?
  }

  static let contents =
    "items, number, chart, tiles, steps, columns, table, flow, code, timer and pictures"
  static let maxItems = 8
  static let itemLimit = 160
  static let maxTitle = 160
  static let maxLink = 500
  static let maxValues = 31

  /// A short line above the title.
  package private(set) var label: String?
  package private(set) var title: String?
  package private(set) var text: String?
  /// A sentence between the title and the content.
  package private(set) var lead: String?
  package private(set) var items: [String]?
  /// The items have equal rank and therefore no numbers.
  package private(set) var bullets: Bool?
  package private(set) var number: Amount?
  package private(set) var chart: Chart?
  package private(set) var tiles: [Tile]?
  package private(set) var steps: [Step]?
  package private(set) var columns: [Column]?
  package private(set) var table: Table?
  package private(set) var flow: Flow?
  package private(set) var code: String?
  package private(set) var timer: Timer?
  package internal(set) var pictures: [Picture]?
  /// Stands beside the other parts. First the path of the file, then the address of the copy.
  package internal(set) var picture: String?
  /// The text of a QR code, beside the other parts or alone.
  package private(set) var qr: String?
  package private(set) var accent: String?

  /// List items, values, tiles, steps, columns, rows of a table, boxes of a flow, lines of code or pictures. The figure can point at each of them.
  package var entries: Int {
    let lines = code?.split(separator: "\n", omittingEmptySubsequences: false)
    return [
      items?.count, chart?.values.count, tiles?.count, steps?.count, columns?.count,
      table?.rows.count, flow?.nodes.count, lines?.count, pictures?.count,
    ].compactMap(\.self).first ?? 0
  }

  init(_ value: Any) throws {
    var fields = try ObjectFields(value, in: "card")
    label = try fields.text("label", limit: 60)
    title = try fields.text("title", limit: Self.maxTitle)
    text = try fields.text("text", limit: 500)
    accent = try fields.text("accent", limit: 7)
    lead = try fields.text("lead", limit: 500)
    items = try fields.take("items").map(Self.items)
    bullets = try fields.flag("bullets") ? true : nil
    number = try fields.take("number").map(Self.amount)
    chart = try fields.take("chart").map(Self.chart)
    tiles = try fields.take("tiles").map { try Self.list("tiles", 1...Tile.limit, $0, Tile.init) }
    steps = try fields.take("steps").map { try Self.list("steps", 1...Step.limit, $0, Step.init) }
    columns = try fields.take("columns").map {
      try Self.list("columns", Column.range, $0, Column.init)
    }
    table = try fields.take("table").map(Table.init)
    flow = try fields.take("flow").map(Flow.init)
    code = try fields.take("code").map(Self.code)
    timer = try fields.take("timer").map(Timer.init)
    pictures = try fields.take("pictures").map {
      try Self.list("pictures", Picture.range, $0, Picture.init)
    }
    picture = try fields.path("picture", of: "a picture")
    qr = try fields.text("qr", limit: Self.maxLink)
    try fields.finish()
    guard picture == nil || qr == nil else {
      throw CommandError("A card shows either picture or qr")
    }
    guard pictures == nil || (picture == nil && qr == nil) else {
      throw CommandError("A card with pictures has no room for picture or qr")
    }
    let contents = [
      items as Any?, number, chart, tiles, steps, columns, table, flow, code, timer, pictures,
    ].count {
      $0 != nil
    }
    guard contents < 2 else { throw CommandError("A card holds only one of " + Self.contents) }
    guard bullets == nil || items != nil else { throw CommandError("bullets needs items") }
    guard lead == nil || contents == 1 else {
      throw CommandError("lead introduces one of " + Self.contents + ". Use text without them.")
    }
    guard contents == 1 || title != nil || text != nil || qr != nil else {
      throw CommandError("A card needs at least a title, a text or one of " + Self.contents)
    }
    if let accent, !ScenePatch.matches(accent, "^#[0-9A-Fa-f]{6}$") {
      throw CommandError("Expected accent as a colour such as #46d6ff")
    }
  }

  /// The same for all cards that differ only in their live parts. They glide on the same card.
  package var source: String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    let digest = SHA256.hash(data: (try? encoder.encode(withoutLiveParts)) ?? Data()).prefix(12)
    return "/cards/" + digest.map { String(format: "%02x", $0) }.joined()
  }

  /// Values, states and the caption below them change while a card is visible.
  private var withoutLiveParts: Self {
    var card = self
    card.number?.value = 0
    for index in card.chart?.values.indices ?? 0..<0 { card.chart?.values[index].value = 0 }
    for index in card.tiles?.indices ?? 0..<0 {
      card.tiles?[index].value = 0
      card.tiles?[index].trend = nil
      card.tiles?[index].rating = nil
      card.tiles?[index].history = nil
    }
    for index in card.steps?.indices ?? 0..<0 {
      card.steps?[index].state = .open
      card.steps?[index].note = nil
    }
    card.flow = flow?.withoutLiveParts
    if entries > 0 || number != nil || timer != nil { card.text = text.map { _ in "" } }
    return card
  }

  private static func items(_ value: Any) throws -> [String] {
    let expected = "Expected items as 1 to \(maxItems) texts of up to \(itemLimit) characters"
    guard let items = value as? [String] else { throw CommandError(expected) }
    guard 1...maxItems ~= items.count else { throw CommandError(expected + ", not \(items.count)") }
    guard items.allSatisfy({ 1...itemLimit ~= $0.count }) else { throw CommandError(expected) }
    return items
  }

  private static func amount(_ value: Any) throws -> Amount {
    var fields = try ObjectFields(value, in: "number")
    let amount = try Amount(value: fields.number("value"), unit: fields.text("unit", limit: 24))
    try fields.finish()
    return amount
  }

  private static func chart(_ value: Any) throws -> Chart {
    var fields = try ObjectFields(value, in: "chart")
    let name = try fields.text("kind", limit: 10) ?? ""
    guard let kind = Chart.Kind(rawValue: name) else {
      let known = Chart.Kind.allCases.map(\.rawValue).joined(separator: ", ")
      throw CommandError("Expected kind of the chart as one of \(known)")
    }
    let limit = kind == .line ? maxValues : kind == .bars ? 12 : 8
    guard let list = fields.take("values") as? [Any], (kind == .line ? 2 : 1)...limit ~= list.count
    else { throw CommandError("Expected values as a list of up to \(limit) entries") }
    let values = try list.map(entry)
    guard kind != .ring || values.allSatisfy({ $0.value >= 0 }) else {
      throw CommandError("A ring shows only values from 0")
    }
    let chart = try Chart(kind: kind, values: values, unit: fields.text("unit", limit: 24))
    try fields.finish()
    return chart
  }

  private static func entry(_ value: Any) throws -> Entry {
    var fields = try ObjectFields(value, in: "values")
    let entry = try Entry(
      label: fields.text("label", limit: 40) ?? "", value: fields.number("value"))
    try fields.finish()
    return entry
  }
}
