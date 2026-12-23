import HyprIPC

/// Contents that compare or that change while they are visible.
extension Card {
  package enum Rating: String, CaseIterable, Codable, Sendable { case good, warning, bad }

  /// One value of a dashboard.
  package struct Tile: Codable, Equatable, Sendable {
    static let limit = 6
    static let historyLimit = 24

    package let label: String
    package internal(set) var value: Double
    package let unit: String?
    /// The change since the last time, drawn with an arrow.
    package internal(set) var trend: Double?
    package internal(set) var rating: Rating?
    /// Earlier values as a small line, the oldest first.
    package internal(set) var history: [Double]?

    init(_ value: Any) throws {
      var fields = try ObjectFields(value, in: "tiles")
      label = try fields.required("label", limit: 40)
      self.value = try fields.number("value")
      unit = try fields.text("unit", limit: 24)
      trend = try fields.optionalNumber("trend", in: -1e15...1e15)
      rating = try fields.choice("rating")
      history = try fields.take("history").map(Self.history)
      try fields.finish()
    }

    private static func history(_ value: Any) throws -> [Double] {
      let list = (value as? [Any])?.compactMap { item -> Double? in
        guard case .number(let number)? = AddonValue(item), abs(number) < 1e15 else { return nil }
        return number
      }
      guard let list, 2...historyLimit ~= list.count, list.count == (value as? [Any])?.count else {
        throw CommandError("Expected history as 2 to \(historyLimit) numbers")
      }
      return list
    }
  }

  /// One part of a job whose progress the audience follows.
  package struct Step: Codable, Equatable, Sendable {
    package enum State: String, CaseIterable, Codable, Sendable { case open, active, done, failed }
    static let textLimit = 100
    static let limit = 8

    package let text: String
    package internal(set) var state: State
    /// Stands at the end of the line, for example a duration.
    package internal(set) var note: String?

    init(_ value: Any) throws {
      var fields = try ObjectFields(value, in: "steps")
      text = try fields.required("text", limit: Self.textLimit)
      state = try fields.choice("state") ?? .open
      note = try fields.text("note", limit: 24)
      try fields.finish()
    }
  }

  /// One side of a comparison.
  package struct Column: Codable, Equatable, Sendable {
    static let range = 2...3
    static let titleLimit = 60
    static let maxItems = 6

    package struct Point: Codable, Equatable, Sendable {
      static let limit = 100

      package let text: String
      package let rating: Rating?

      /// Text alone takes the rating of its column.
      init(_ value: Any, of column: Rating?) throws {
        var fields = try ObjectFields(value is String ? ["text": value] : value, in: "items")
        text = try fields.required("text", limit: Self.limit)
        rating = try fields.choice("rating") ?? column
        try fields.finish()
      }

      private enum CodingKeys: String, CodingKey { case text, rating }

      /// Files from before the ratings hold only the text.
      package init(from decoder: any Decoder) throws {
        if let text = try? decoder.singleValueContainer().decode(String.self) {
          (self.text, rating) = (text, nil)
          return
        }
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        text = try fields.decode(String.self, forKey: .text)
        rating = try fields.decodeIfPresent(Rating.self, forKey: .rating)
      }
    }

    package let title: String?
    package let items: [Point]
    package let rating: Rating?

    init(_ value: Any) throws {
      var fields = try ObjectFields(value, in: "columns")
      title = try fields.text("title", limit: Self.titleLimit)
      let rating: Rating? = try fields.choice("rating")
      guard let items = fields.take("items") else {
        throw CommandError("Expected items of columns")
      }
      self.rating = rating
      self.items = try Card.list("items", 1...Self.maxItems, items) { try Point($0, of: rating) }
      try fields.finish()
    }
  }

  /// Read a list whose length lies in a range.
  static func list<Part>(
    _ name: String, _ range: ClosedRange<Int>, _ value: Any, _ part: (Any) throws -> Part
  ) throws -> [Part] {
    guard let list = value as? [Any], range ~= list.count else {
      throw CommandError(
        "Expected \(name) as a list of \(range.lowerBound) to \(range.upperBound) entries")
    }
    return try list.map(part)
  }
}
