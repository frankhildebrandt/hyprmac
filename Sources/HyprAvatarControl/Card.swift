import CryptoKit
import Foundation
import HyprIPC

/// A slide that HyprAvatar draws itself from text and values. Every part is optional.
package struct Card: Codable, Equatable, Sendable {
  package struct Amount: Codable, Equatable, Sendable {
    package var value: Double
    package var unit: String?
  }

  static let contents =
    "items, number, chart, tiles, steps, decisions, board, matrix, changes, song, columns, table, flow, sequence, timeline, code, timer and pictures"
  static let maxItems = 8
  static let itemLimit = 160
  static let maxTitle = 160
  static let maxLink = 500
  /// A long line has the most entries of all contents.
  static let maxEntries = Chart.Kind.line.limit

  /// A short line above the title.
  package private(set) var label: String?
  package private(set) var title: String?
  package private(set) var text: String?
  /// A sentence between the title and the content.
  package private(set) var lead: String?
  package private(set) var items: [String]?
  /// The items have equal rank and therefore no numbers.
  package private(set) var bullets: Bool?
  package private(set) var number: Amount?
  package private(set) var chart: Chart?
  package private(set) var tiles: [Tile]?
  package private(set) var steps: [Step]?
  package private(set) var decisions: [Decision]?
  package private(set) var board: Board?
  package private(set) var matrix: Matrix?
  package private(set) var changes: [Change]?
  package internal(set) var song: Song?
  package private(set) var columns: [Column]?
  package private(set) var table: Table?
  package private(set) var flow: Flow?
  package private(set) var sequence: Sequence?
  package private(set) var timeline: Timeline?
  package private(set) var code: String?
  package private(set) var timer: Timer?
  package internal(set) var pictures: [Picture]?
  /// Stands beside the other parts. First the path of the file, then the address of the copy.
  package internal(set) var picture: String?
  /// The text of a QR code, beside the other parts or alone.
  package private(set) var qr: String?
  package private(set) var accent: String?

  /// List items, values, tiles, steps, decisions, tasks of a board, changes, sections of a song, columns, rows of a matrix or table, boxes of a flow, messages of a sequence, entries of a timeline, lines of code or pictures. The figure can point at each of them.
  package var entries: Int {
    let lines = code?.split(separator: "\n", omittingEmptySubsequences: false)
    let counts: [Int?] = [
      items?.count, chart?.values.count, tiles?.count, steps?.count, decisions?.count,
      board?.entries.count, matrix?.rows.count, changes?.count, song?.sections.count,
      columns?.count, table?.rows.count, flow?.nodes.count, sequence?.messages.count,
      timeline?.entries.count, lines?.count, pictures?.count,
    ]
    return counts.compactMap(\.self).first ?? 0
  }

  init(_ value: Any) throws {
    var fields = try ObjectFields(value, in: "card")
    label = try fields.text("label", limit: 60)
    title = try fields.text("title", limit: Self.maxTitle)
    text = try fields.text("text", limit: 500)
    accent = try fields.text("accent", limit: 7)
    lead = try fields.text("lead", limit: 500)
    items = try fields.take("items").map(Self.items)
    bullets = try fields.flag("bullets") ? true : nil
    number = try fields.take("number").map(Self.amount)
    chart = try fields.take("chart").map(Chart.init)
    tiles = try fields.take("tiles").map { try Self.list("tiles", 1...Tile.limit, $0, Tile.init) }
    steps = try fields.take("steps").map { try Self.list("steps", 1...Step.limit, $0, Step.init) }
    decisions = try fields.take("decisions").map {
      try Self.list("decisions", 1...Decision.limit, $0, Decision.init)
    }
    board = try fields.take("board").map(Board.init)
    matrix = try fields.take("matrix").map(Matrix.init)
    changes = try fields.take("changes").map {
      try Self.list("changes", 1...Change.limit, $0, Change.init)
    }
    song = try fields.take("song").map(Song.init)
    columns = try fields.take("columns").map {
      try Self.list("columns", Column.range, $0, Column.init)
    }
    table = try fields.take("table").map(Table.init)
    flow = try fields.take("flow").map(Flow.init)
    sequence = try fields.take("sequence").map(Sequence.init)
    timeline = try fields.take("timeline").map(Timeline.init)
    code = try fields.take("code").map(Self.code)
    timer = try fields.take("timer").map(Timer.init)
    pictures = try fields.take("pictures").map {
      try Self.list("pictures", Picture.range, $0, Picture.init)
    }
    picture = try fields.path("picture", of: "a picture")
    qr = try fields.text("qr", limit: Self.maxLink)
    try fields.finish()
    guard picture == nil || qr == nil else {
      throw CommandError("A card shows either picture or qr")
    }
    guard (pictures == nil && song == nil) || (picture == nil && qr == nil) else {
      throw CommandError("A card with pictures or a song has no room for picture or qr")
    }
    let contents = [
      items as Any?, number, chart, tiles, steps, decisions, board, matrix, changes, song,
      columns, table, flow, sequence, timeline, code, timer, pictures,
    ].count {
      $0 != nil
    }
    guard contents < 2 else { throw CommandError("A card holds only one of " + Self.contents) }
    guard bullets == nil || items != nil else { throw CommandError("bullets needs items") }
    guard lead == nil || contents == 1 else {
      throw CommandError("lead introduces one of " + Self.contents + ". Use text without them.")
    }
    guard contents == 1 || title != nil || text != nil || qr != nil else {
      throw CommandError("A card needs at least a title, a text or one of " + Self.contents)
    }
    if let accent, !ScenePatch.matches(accent, "^#[0-9A-Fa-f]{6}$") {
      throw CommandError("Expected accent as a colour such as #46d6ff")
    }
  }

  /// The same for all cards that differ only in their live parts. They glide on the same card.
  package var source: String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    let digest = SHA256.hash(data: (try? encoder.encode(withoutLiveParts)) ?? Data()).prefix(12)
    return "/cards/" + digest.map { String(format: "%02x", $0) }.joined()
  }

  /// Values, states and the caption below them change while a card is visible.
  private var withoutLiveParts: Self {
    var card = self
    card.number?.value = 0
    card.chart = chart?.withoutLiveParts
    for index in card.tiles?.indices ?? 0..<0 {
      card.tiles?[index].value = 0
      card.tiles?[index].trend = nil
      card.tiles?[index].rating = nil
      card.tiles?[index].history = nil
    }
    for index in card.steps?.indices ?? 0..<0 {
      card.steps?[index].state = .open
      card.steps?[index].note = nil
    }
    for index in card.decisions?.indices ?? 0..<0 { card.decisions?[index].answer = nil }
    card.board = board?.withoutLiveParts
    card.matrix = matrix?.withoutLiveParts
    card.changes = changes?.map(\.withoutLiveParts)
    card.song = song?.withoutLiveParts
    card.flow = flow?.withoutLiveParts
    card.sequence = sequence?.withoutLiveParts
    card.timeline = timeline?.withoutLiveParts
    if entries > 0 || number != nil || timer != nil { card.text = text.map { _ in "" } }
    return card
  }

  private static func items(_ value: Any) throws -> [String] {
    let expected = "Expected items as 1 to \(maxItems) texts of up to \(itemLimit) characters"
    guard let items = value as? [String] else { throw CommandError(expected) }
    guard 1...maxItems ~= items.count else { throw CommandError(expected + ", not \(items.count)") }
    guard items.allSatisfy({ 1...itemLimit ~= $0.count }) else { throw CommandError(expected) }
    return items
  }

  private static func amount(_ value: Any) throws -> Amount {
    var fields = try ObjectFields(value, in: "number")
    let amount = try Amount(value: fields.number("value"), unit: fields.text("unit", limit: 24))
    try fields.finish()
    return amount
  }
}
