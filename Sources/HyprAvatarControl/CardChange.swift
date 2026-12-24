import HyprIPC

extension Card {
  /// One measurement before and after a change.
  package struct Change: Codable, Equatable, Sendable {
    package enum Direction: String, CaseIterable, Codable, Sendable { case lower, higher }

    static let limit = 6
    static let textLimit = 60
    static let unitLimit = 24
    static let amounts = 0...1e12

    package let text: String
    package internal(set) var before: Double
    package internal(set) var after: Double
    package let unit: String?
    package internal(set) var goal: Double?
    /// What counts as an improvement. Without it a change is neither good nor bad.
    package let better: Direction?

    init(_ value: Any) throws {
      var fields = try ObjectFields(value, in: "changes")
      text = try fields.required("text", limit: Self.textLimit)
      before = try Self.amount("before", &fields)
      after = try Self.amount("after", &fields)
      unit = try fields.text("unit", limit: Self.unitLimit)
      goal = try fields.optionalNumber("goal", in: Self.amounts)
      better = try fields.choice("better")
      try fields.finish()
    }

    private static func amount(_ name: String, _ fields: inout ObjectFields) throws -> Double {
      guard let amount = try fields.optionalNumber(name, in: amounts) else {
        throw CommandError("Expected \(name) of changes as a number")
      }
      return amount
    }

    /// The amounts glide while the card is visible. A goal stays, only its amount may change.
    var withoutLiveParts: Self {
      var change = self
      change.before = 0
      change.after = 0
      change.goal = goal.map { _ in 0 }
      return change
    }

    static var schema: Message {
      let amount: Message = ["type": "number", "minimum": 0]
      let change = object(
        [
          "text": Card.text(textLimit, "What was measured, such as Opening the list"),
          "before": amount, "after": amount, "unit": Card.text(unitLimit, "Such as ms or MB"),
          "goal": amount.merging(["description": "A mark on the scale"]) { $1 },
          "better": [
            "type": "string", "enum": Direction.allCases.map(\.rawValue),
            "description": "What counts as an improvement. It colours the result.",
          ],
        ], ["text", "before", "after"])
      return list(
        1...limit, change,
        "Measurements before and after a change. Every one has its own scale and may have its own unit. The stage works out the result: a factor such as 7.6× from twice as much or half on, otherwise a percentage. Two amounts in % that are closer together get their difference in points, without a unit. Only use numbers that were measured."
      )
    }
  }
}
