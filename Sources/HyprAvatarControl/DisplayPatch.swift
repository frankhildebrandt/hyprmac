import Foundation
import HyprIPC

/// Another slide, another detail of the shown one, or both.
package struct DisplayPatch {
  package let file: String?
  private let card: Card?
  private let shown: Int?
  private let focus: Int?
  private let side: Display.Side?
  private let transition: Display.Transition?
  private let point: Display.Point?
  private let changesPoint: Bool
  private let numbers: Message

  package init(_ json: String) throws {
    var fields = try AddonFunction.decode(json)
    guard !fields.isEmpty else { throw CommandError("Expected a file or a change to the display") }
    file = try PictureFile.take(from: &fields)
    card = try fields.removeValue(forKey: "card").map(Card.init)
    guard file == nil || card == nil else { throw CommandError("Expected either file or card") }
    shown = try Self.count("shown", from: &fields)
    focus = try Self.count("focus", from: &fields)
    side = try Self.choice("side", from: &fields)
    transition = try Self.choice("transition", from: &fields)
    changesPoint = fields["point"] != nil
    point = try fields.removeValue(forKey: "point").flatMap(Self.point)
    numbers = fields
    _ = try changed(Display(source: "", side: .right))
  }

  /// A different slide starts complete and without a detail. The side stays until it is named again.
  package func applied(
    to display: Display?, source: String?, side usual: Display.Side
  ) throws -> Display {
    guard let source = card?.source ?? source ?? display?.source else {
      throw CommandError(
        "The display shows nothing yet. Name a picture in file or describe a card.")
    }
    var next = Display(source: source, side: display?.side ?? usual)
    if let display, display.source == source { next = display }
    next.card = card ?? next.card
    let entries = next.card?.entries ?? 0
    for (name, value) in [("shown", shown), ("focus", focus)] {
      guard value ?? 0 <= entries else {
        throw CommandError("Expected \(name) from 0 to \(entries), the entries of the card")
      }
    }
    return try changed(next)
  }

  private func changed(_ display: Display) throws -> Display {
    var next = display
    next.side = side ?? next.side
    next.transition = transition
    next.shown = shown ?? next.shown
    if changesPoint { (next.point, next.focus) = (point, nil) }
    if let focus { (next.point, next.focus) = (nil, focus == 0 ? nil : focus) }
    try Display.numbers.write(numbers, to: &next, owner: "display")
    return next
  }

  private static func count(_ name: String, from fields: inout Message) throws -> Int? {
    guard let value = fields.removeValue(forKey: name) else { return nil }
    guard case .number(let number)? = AddonValue(value), let count = Int(exactly: number),
      0...Card.maxValues ~= count
    else { throw CommandError("Expected \(name) as a whole number from 0") }
    return count
  }

  private static func choice<Value: RawRepresentable & CaseIterable>(
    _ name: String, from fields: inout Message
  ) throws -> Value? where Value.RawValue == String {
    guard let value = fields.removeValue(forKey: name) else { return nil }
    guard let choice = (value as? String).flatMap(Value.init(rawValue:)) else {
      let known = Value.allCases.map(\.rawValue).joined(separator: ", ")
      throw CommandError("Expected \(name) as one of \(known)")
    }
    return choice
  }

  /// null takes the detail away.
  private static func point(_ value: Any) throws -> Display.Point? {
    if value is NSNull { return nil }
    guard let fields = value as? Message, fields["x"] != nil, fields["y"] != nil,
      (fields["width"] == nil) == (fields["height"] == nil)
    else { throw CommandError("Expected point with x and y, or also with width and height") }
    var point = Display.Point()
    try Display.Point.numbers.write(fields, to: &point, owner: "point")
    return point
  }
}
