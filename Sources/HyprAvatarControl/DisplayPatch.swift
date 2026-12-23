import Foundation
import HyprIPC

/// Another slide, another detail of the shown one, or both.
package struct DisplayPatch {
  /// The pictures that the caller copies, for the whole display or for the card.
  package let files: [String]
  private let card: Card?
  package var hasCard: Bool { card != nil }
  var title: String? { card?.title }
  private let shown: Int?
  private let focus: Int?
  private let side: Display.Side?
  private let size: Display.Size?
  private let projection: Display.Projection?
  private let transition: Display.Transition?
  private let loop: Bool?
  private let point: Display.Point?
  private let changesPoint: Bool
  private let numbers: Message

  static let names = ScenePatch.names(in: schema)

  package init(_ json: String) throws { try self.init(AddonFunction.decode(json)) }

  init(_ values: Message) throws {
    var fields = values
    try ObjectFields.expect(values, only: Self.names, in: "display")
    guard !fields.isEmpty else { throw CommandError("Expected a file or a change to the display") }
    let picture = try PictureFile.take(from: &fields)
    card = try fields.removeValue(forKey: "card").map(Card.init)
    guard picture == nil || card == nil else { throw CommandError("Expected either file or card") }
    files = picture.map { [$0] } ?? card?.files ?? []
    shown = try Self.count("shown", from: &fields)
    focus = try Self.count("focus", from: &fields)
    side = try ObjectFields.choice("side", from: &fields)
    size = try ObjectFields.choice("size", from: &fields)
    projection = try ObjectFields.choice("projection", from: &fields)
    transition = try ObjectFields.choice("transition", from: &fields)
    loop = try ObjectFields.flag("loop", from: &fields)
    changesPoint = fields["point"] != nil
    point = try fields.removeValue(forKey: "point").flatMap(Self.point)
    numbers = fields
    _ = try changed(Display(source: "", side: .right))
  }

  /// Without them the patch only changes what is already visible.
  var hasContent: Bool { !files.isEmpty || hasCard }

  /// The sources are the copies of the files. A different slide starts complete and without a detail. Side and size stay until they are named again.
  package func applied(
    to display: Display?, sources: [String], side usual: Display.Side, size: Display.Size? = nil
  ) throws -> Display {
    var card = card
    guard card == nil || sources.allSatisfy({ MovieSource.seconds($0) == nil }) else {
      throw CommandError("A card shows only pictures. Name the movie in file.")
    }
    card?.use(sources)
    guard let source = card?.source ?? sources.first ?? display?.source else {
      throw CommandError(
        "The display shows nothing yet. Name a picture in file or describe a card.")
    }
    var next = Display(source: source, side: display?.side ?? usual)
    next.size = display?.size ?? size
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
    next.size = size ?? next.size
    if hasContent || next.side != display.side || projection != nil { next.projection = projection }
    next.transition = transition
    if let loop { next.loop = loop ? true : nil }
    next.shown = shown ?? next.shown
    if changesPoint { (next.point, next.focus) = (point, nil) }
    if let focus { (next.point, next.focus) = (nil, focus == 0 ? nil : focus) }
    try Display.numbers.write(numbers, to: &next, owner: "display")
    return next
  }

  private static func count(_ name: String, from fields: inout Message) throws -> Int? {
    guard let value = fields.removeValue(forKey: name) else { return nil }
    guard case .number(let number)? = AddonValue(value), let count = Int(exactly: number),
      0...Card.maxEntries ~= count
    else { throw CommandError("Expected \(name) as a whole number from 0") }
    return count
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
