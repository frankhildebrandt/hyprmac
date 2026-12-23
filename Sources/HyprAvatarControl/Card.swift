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

  static let maxItems = 6
  static let maxValues = 24

  /// A short line above the title.
  package private(set) var label: String?
  package private(set) var title: String?
  package private(set) var text: String?
  package private(set) var items: [String]?
  package private(set) var number: Amount?
  package private(set) var chart: Chart?
  package private(set) var accent: String?

  /// List items or values of a chart. The figure can point at each of them.
  package var entries: Int { items?.count ?? chart?.values.count ?? 0 }

  init(_ value: Any) throws {
    var fields = try CardFields(value, in: "card")
    label = try fields.text("label", limit: 60)
    title = try fields.text("title", limit: 120)
    text = try fields.text("text", limit: 500)
    accent = try fields.text("accent", limit: 7)
    items = try fields.take("items").map(Self.items)
    number = try fields.take("number").map(Self.amount)
    chart = try fields.take("chart").map(Self.chart)
    try fields.finish()
    guard [items != nil, number != nil, chart != nil].count(where: { $0 }) < 2 else {
      throw CommandError("A card holds either items, a number or a chart")
    }
    guard title != nil || text != nil || items != nil || number != nil || chart != nil else {
      throw CommandError("A card needs at least a title, a text, items, a number or a chart")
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
    var fields = try CardFields(value, in: "number")
    let amount = try Amount(value: fields.number("value"), unit: fields.text("unit", limit: 24))
    try fields.finish()
    return amount
  }

  private static func chart(_ value: Any) throws -> Chart {
    var fields = try CardFields(value, in: "chart")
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
    var fields = try CardFields(value, in: "values")
    let entry = try Entry(
      label: fields.text("label", limit: 40) ?? "", value: fields.number("value"))
    try fields.finish()
    return entry
  }
}

/// Reads the fields of one JSON object and names the first fault.
struct CardFields {
  private var fields: Message
  private let owner: String

  init(_ value: Any, in owner: String) throws {
    guard let fields = value as? Message else {
      throw CommandError("Expected \(owner) as an object")
    }
    self.fields = fields
    self.owner = owner
  }

  mutating func take(_ name: String) -> Any? { fields.removeValue(forKey: name) }

  mutating func text(_ name: String, limit: Int) throws -> String? {
    guard let value = take(name) else { return nil }
    guard let text = value as? String, 1...limit ~= text.count else {
      throw CommandError("Expected \(name) of \(owner) as a text of 1 to \(limit) characters")
    }
    return text
  }

  mutating func number(_ name: String) throws -> Double {
    guard case .number(let number)? = AddonValue(take(name)), abs(number) < 1e15 else {
      throw CommandError("Expected \(name) of \(owner) as a number")
    }
    return number
  }

  func finish() throws {
    if let name = fields.keys.min() { throw CommandError("Unknown field \(name) in \(owner)") }
  }
}
