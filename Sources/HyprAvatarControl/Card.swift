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

  static let contents = "items, number, chart, table, code and timer"
  static let maxItems = 6
  static let maxLink = 500
  static let maxValues = 24

  /// A short line above the title.
  package private(set) var label: String?
  package private(set) var title: String?
  package private(set) var text: String?
  package private(set) var items: [String]?
  package private(set) var number: Amount?
  package private(set) var chart: Chart?
  package private(set) var table: Table?
  package private(set) var code: String?
  package private(set) var timer: Timer?
  /// Stands beside the other parts. First the path of the file, then the address of the copy.
  package internal(set) var picture: String?
  /// The text of a QR code, beside the other parts or alone.
  package private(set) var qr: String?
  package private(set) var accent: String?

  /// List items, values of a chart, rows of a table or lines of code. The figure can point at each of them.
  package var entries: Int {
    items?.count ?? chart?.values.count ?? table?.rows.count
      ?? code?.split(separator: "\n", omittingEmptySubsequences: false).count ?? 0
  }

  init(_ value: Any) throws {
    var fields = try ObjectFields(value, in: "card")
    label = try fields.text("label", limit: 60)
    title = try fields.text("title", limit: 120)
    text = try fields.text("text", limit: 500)
    accent = try fields.text("accent", limit: 7)
    items = try fields.take("items").map(Self.items)
    number = try fields.take("number").map(Self.amount)
    chart = try fields.take("chart").map(Self.chart)
    table = try fields.take("table").map(Table.init)
    code = try fields.take("code").map(Self.code)
    timer = try fields.take("timer").map(Timer.init)
    picture = try fields.path("picture", of: "a picture")
    qr = try fields.text("qr", limit: Self.maxLink)
    try fields.finish()
    guard picture == nil || qr == nil else {
      throw CommandError("A card shows either picture or qr")
    }
    let contents = [items as Any?, number, chart, table, code, timer].count { $0 != nil }
    guard contents < 2 else { throw CommandError("A card holds only one of " + Self.contents) }
    guard contents == 1 || title != nil || text != nil || qr != nil else {
      throw CommandError("A card needs at least a title, a text or one of " + Self.contents)
    }
    if let accent, !ScenePatch.matches(accent, "^#[0-9A-Fa-f]{6}$") {
      throw CommandError("Expected accent as a colour such as #46d6ff")
    }
  }

  /// The same for all cards that differ only in their values. Live values glide on the same card.
  package var source: String {
    var outline = self
    outline.number?.value = 0
    for index in outline.chart?.values.indices ?? 0..<0 { outline.chart?.values[index].value = 0 }
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    let digest = SHA256.hash(data: (try? encoder.encode(outline)) ?? Data()).prefix(12)
    return "/cards/" + digest.map { String(format: "%02x", $0) }.joined()
  }

  private static func items(_ value: Any) throws -> [String] {
    guard let items = value as? [String], 1...maxItems ~= items.count,
      items.allSatisfy({ 1...160 ~= $0.count })
    else { throw CommandError("Expected items as 1 to \(maxItems) texts of up to 160 characters") }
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
