import Foundation
import HyprIPC

extension Card {
  /// Events along a line. As soon as one of them has an end, a plan with a bar for every period.
  package struct Timeline: Codable, Equatable, Sendable {
    static let limit = 10

    package struct Entry: Codable, Equatable, Sendable {
      static let textLimit = 60
      static let noteLimit = 24

      package let text: String
      package fileprivate(set) var from: String
      /// The last day, month or year of a period.
      package fileprivate(set) var to: String?
      package fileprivate(set) var state: Step.State?
      package fileprivate(set) var note: String?

      init(_ value: Any) throws {
        var fields = try ObjectFields(value, in: "entries")
        text = try fields.required("text", limit: Self.textLimit)
        from = try Timeline.date(fields.required("from", limit: 10), "from")
        to = try fields.text("to", limit: 10).map { try Timeline.date($0, "to") }
        state = try fields.choice("state")
        note = try fields.text("note", limit: Self.noteLimit)
        try fields.finish()
        // A date may be less exact than the other, so only their common parts count.
        if let to, to < from.prefix(to.count) {
          throw CommandError("\(text) ends before it begins")
        }
      }
    }

    package private(set) var entries: [Entry]
    package private(set) var today: String?

    init(_ value: Any) throws {
      var fields = try ObjectFields(value, in: "timeline")
      entries = try Card.list("entries", 1...Self.limit, fields.take("entries") ?? [], Entry.init)
      today = try fields.text("today", limit: 10).map { try Self.date($0, "today") }
      try fields.finish()
    }

    static let datePattern = "^[1-9][0-9]{3}(-[0-9]{2}(-[0-9]{2})?)?$"

    /// A year, a month or a day that the calendar knows.
    private static func date(_ text: String, _ name: String) throws -> String {
      let parts = text.split(separator: "-").compactMap { Int($0) }
      let day = DateComponents(
        calendar: Calendar(identifier: .gregorian), year: parts.first,
        month: parts.dropFirst().first ?? 1, day: parts.dropFirst(2).first ?? 1)
      guard ScenePatch.matches(text, datePattern), day.isValidDate else {
        throw CommandError(
          "Expected \(name) as a date such as 2026, 2026-03 or 2026-03-14, not \(text)")
      }
      return text
    }

    /// Dates, states and notes change while the timeline is visible.
    var withoutLiveParts: Self {
      var timeline = self
      timeline.today = today.map { _ in "" }
      for index in entries.indices {
        timeline.entries[index].from = ""
        timeline.entries[index].to = entries[index].to.map { _ in "" }
        timeline.entries[index].state = nil
        timeline.entries[index].note = nil
      }
      return timeline
    }
  }
}
