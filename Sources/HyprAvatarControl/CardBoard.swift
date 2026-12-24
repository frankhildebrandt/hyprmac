import HyprIPC

extension Card {
  /// Tasks in lanes, for example one for everybody who has to act. They move from lane to lane.
  package struct Board: Codable, Equatable, Sendable {
    static let limit = 12
    static let lanesRange = 2...5
    static let laneLimit = 24

    package struct Entry: Codable, Equatable, Sendable {
      static let textLimit = 60
      static let noteLimit = 40

      package let text: String
      package fileprivate(set) var lane: String
      package fileprivate(set) var note: String?
      package fileprivate(set) var rating: Rating?

      init(_ value: Any) throws {
        var fields = try ObjectFields(value, in: "entries")
        text = try fields.required("text", limit: Self.textLimit)
        lane = try fields.required("lane", limit: Board.laneLimit)
        note = try fields.text("note", limit: Self.noteLimit)
        rating = try fields.choice("rating")
        try fields.finish()
      }
    }

    package let lanes: [String]
    package private(set) var entries: [Entry]

    init(_ value: Any) throws {
      var fields = try ObjectFields(value, in: "board")
      lanes = try Card.list("lanes", Self.lanesRange, fields.take("lanes") ?? [], Self.lane)
      entries = try Card.list("entries", 1...Self.limit, fields.take("entries") ?? [], Entry.init)
      try fields.finish()
      try check()
      for index in entries.indices {
        entries[index].lane = lanes.first { $0 == entries[index].lane } ?? entries[index].lane
      }
    }

    private static func lane(_ value: Any) throws -> String {
      guard let name = value as? String, 1...laneLimit ~= name.count else {
        throw CommandError("Expected lanes as texts of 1 to \(laneLimit) characters")
      }
      return name
    }

    private func check() throws {
      var known: Set<String> = []
      for lane in lanes where !known.insert(lane).inserted {
        throw CommandError("On the board two lanes are called \(lane)")
      }
      for entry in entries where !known.contains(entry.lane) {
        throw CommandError(
          "Unknown lane \(entry.lane). Expected one of " + lanes.joined(separator: ", "))
      }
    }

    /// Lanes, notes and ratings of the tasks change while the board is visible.
    var withoutLiveParts: Self {
      var board = self
      for index in entries.indices {
        board.entries[index].lane = ""
        board.entries[index].note = nil
        board.entries[index].rating = nil
      }
      return board
    }

    static var schema: Message {
      let entry = object(
        [
          "text": Card.text(Entry.textLimit, "A short name, such as #564 Quantisation"),
          "lane": Card.text(laneLimit, "One of lanes"),
          "note": Card.text(
            Entry.noteLimit, "What it waits for. More than 8 tasks in one lane have no room for it."
          ),
          "rating": rating,
        ], ["text", "lane"])
      return object(
        [
          "lanes": list(
            lanesRange, Card.text(laneLimit), "From left to right, such as You, CI, Review"),
          "entries": list(1...limit, entry),
        ], ["lanes", "entries"],
        "Parallel tasks or pull requests in lanes that say who has to act next. Send the card again with another lane, and the task glides there. Up to 3 lanes stay large."
      )
    }
  }
}
