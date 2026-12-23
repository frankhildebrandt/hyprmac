import HyprIPC

extension Card {
  /// One or several values for each label.
  package struct Chart: Codable, Equatable, Sendable {
    package enum Kind: String, CaseIterable, Codable, Sendable {
      case bars, line, ring, waterfall

      var limit: Int {
        switch self {
        case .bars, .waterfall: 12
        case .line: 31
        case .ring: 8
        }
      }
    }

    package struct Entry: Codable, Equatable, Sendable {
      static let labelLimit = 40

      package let label: String
      /// With several series the sum of their values.
      package fileprivate(set) var value: Double
      package fileprivate(set) var values: [Double]?
      /// The sum of all changes before this entry of a waterfall.
      package let total: Bool?

      fileprivate init(_ value: Any, series: Int?) throws {
        var fields = try ObjectFields(value, in: "values")
        label = try fields.text("label", limit: Self.labelLimit) ?? ""
        let list = fields.take("values")
        total = try fields.flag("total") ? true : nil
        if total != nil {
          guard fields.take("value") == nil, list == nil else {
            throw CommandError("total adds up the entries before it, so \(label) takes no value")
          }
          self.value = 0
        } else if let series {
          values = try Self.numbers(list, count: series, of: label)
          self.value = values?.reduce(0, +) ?? 0
        } else {
          guard list == nil else {
            throw CommandError("values of \(label) needs series with the names of its numbers")
          }
          self.value = try fields.number("value")
        }
        try fields.finish()
      }

      private static func numbers(_ value: Any?, count: Int, of label: String) throws -> [Double] {
        let list = (value as? [Any])?.compactMap { item -> Double? in
          guard case .number(let number)? = AddonValue(item), abs(number) < 1e15 else { return nil }
          return number
        }
        guard let list, list.count == count, list.count == (value as? [Any])?.count else {
          throw CommandError("Expected values of \(label) as \(count) numbers, one for each series")
        }
        return list
      }
    }

    static let maxSeries = 5
    static let seriesLimit = 40

    package let kind: Kind
    package private(set) var values: [Entry]
    package let unit: String?
    package let series: [String]?
    /// The parts of an entry add up.
    package let stacked: Bool?
    /// The bars come out of the display as blocks.
    package let solid: Bool?

    init(_ value: Any) throws {
      var fields = try ObjectFields(value, in: "chart")
      guard let name = fields.take("kind") as? String, let kind = Kind(rawValue: name) else {
        let known = Kind.allCases.map(\.rawValue).joined(separator: ", ")
        throw CommandError("Expected kind of the chart as one of \(known)")
      }
      let series = try fields.take("series").map(Self.names)
      let stacked = try fields.flag("stacked")
      guard let list = fields.take("values") as? [Any],
        (kind == .line ? 2 : 1)...kind.limit ~= list.count
      else { throw CommandError("Expected values as a list of up to \(kind.limit) entries") }
      self.kind = kind
      values = try list.map { try Entry($0, series: series?.count) }
      unit = try fields.text("unit", limit: 24)
      self.series = series
      self.stacked = stacked ? true : nil
      solid = try fields.flag("solid") ? true : nil
      try fields.finish()
      try check()
      addUpTotals()
    }

    private mutating func addUpTotals() {
      var sum = 0.0
      for index in values.indices {
        if values[index].total == true {
          values[index].value = sum
        } else {
          sum += values[index].value
        }
      }
    }

    private static func names(_ value: Any) throws -> [String] {
      guard let names = value as? [String], 2...maxSeries ~= names.count,
        names.allSatisfy({ 1...seriesLimit ~= $0.count })
      else {
        throw CommandError(
          "Expected series as 2 to \(maxSeries) names of up to \(seriesLimit) characters")
      }
      return names
    }

    private func check() throws {
      guard solid == nil || [.bars, .waterfall].contains(kind) else {
        throw CommandError("Only bars and a waterfall can be solid")
      }
      guard series == nil || [.bars, .line].contains(kind) else {
        throw CommandError("A \(kind.rawValue) shows only one series")
      }
      try checkTotals()
      if kind == .ring {
        guard values.allSatisfy({ $0.value >= 0 }) else {
          throw CommandError("A ring shows only values from 0")
        }
      }
      guard stacked == nil || series != nil else { throw CommandError("stacked needs series") }
      guard stacked == nil || values.allSatisfy({ $0.values?.allSatisfy { $0 >= 0 } ?? true })
      else { throw CommandError("Only values from 0 can be stacked") }
    }

    private func checkTotals() throws {
      guard kind == .waterfall else {
        guard values.allSatisfy({ $0.total == nil }) else {
          throw CommandError("Only a waterfall has a total")
        }
        return
      }
      guard values.first?.total == nil else {
        throw CommandError("A waterfall begins with a value, not with a total")
      }
    }

    /// All numbers change while the chart is visible.
    var withoutLiveParts: Self {
      var chart = self
      for index in values.indices {
        chart.values[index].value = 0
        chart.values[index].values = nil
      }
      return chart
    }
  }
}
