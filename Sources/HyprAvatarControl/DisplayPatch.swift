import Foundation
import HyprIPC

/// Another slide, another detail of the shown one, or both.
package struct DisplayPatch {
  /// The pictures, movies and songs that the caller copies, for the whole display or for the card.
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

  package init(_ json: String) throws { try self.init(ObjectFields.decode(json)) }

  init(_ values: Message) throws {
    guard !values.isEmpty else { throw CommandError("Expected a file or a change to the display") }
    var fields = try ObjectFields(values, in: "display")
    let picture = try fields.path("file", of: "a picture")
    card = try fields.take("card").map(Card.init)
    guard picture == nil || card == nil else { throw CommandError("Expected either file or card") }
    files = picture.map { [$0] } ?? card?.files ?? []
    shown = try fields.whole("shown", in: 0...Card.maxEntries)
    focus = try fields.whole("focus", in: 0...Card.maxEntries)
    side = try fields.choice("side")
    size = try fields.choice("size")
    projection = try fields.choice("projection")
    transition = try fields.choice("transition")
    loop = try fields.optionalFlag("loop")
    changesPoint = values["point"] != nil
    point = try fields.take("point").flatMap(Self.point)
    try fields.finish(others: Display.numbers.map(\.name))
    numbers = fields.rest
    _ = try changed(Display(source: "", side: .right))
  }

  /// Without them the patch only changes what is already visible.
  var hasContent: Bool { !files.isEmpty || hasCard }

  /// The sources are the copies of the files. A different slide starts complete and without a detail. Side and size stay until they are named again.
  package func applied(
    to display: Display?, sources: [String], side usual: Display.Side, size: Display.Size? = nil
  ) throws -> Display {
    var card = card
    guard card != nil || sources.allSatisfy({ TimedSource.song.seconds($0) == nil }) else {
      throw CommandError("The display shows a sound only as song of a card")
    }
    try card?.use(sources)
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
