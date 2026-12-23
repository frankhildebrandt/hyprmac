import HyprIPC

/// The description of a new talk: the pages of a PDF document or a list of slides.
package struct DeckPlan {
  package let document: String?
  private struct Entry {
    let patch: DisplayPatch
    let notes: String?
    let gesture: Gesture?
    let effect: Effect?
  }

  private let slides: [Entry]
  private let size: Display.Size
  private let side: Display.Side?
  private let transition: Display.Transition?

  package init(_ json: String) throws {
    var fields = try ObjectFields(AddonFunction.decode(json, kibibytes: 256), in: "deck")
    document = try fields.path("file", of: "a PDF document")
    size = try fields.choice("size") ?? .large
    side = try fields.choice("side")
    transition = try fields.choice("transition")
    slides = try fields.take("slides").map(Self.slides) ?? []
    try fields.finish()
    guard document == nil || slides.isEmpty else {
      throw CommandError("Expected either file or slides")
    }
    guard document != nil || !slides.isEmpty else { throw CommandError("Expected file or slides") }
    _ = try deck(pages: [""], side: .right) { $0 }
  }

  /// A slide without a file or card continues the previous one, for example with a detail.
  package func deck(
    pages: [String], side usual: Display.Side, picture: (String) throws -> String
  ) throws -> Deck {
    let side = side ?? usual
    if document != nil {
      return Deck(
        pages.map { Deck.Slide(display: display($0, side), notes: nil, gesture: nil, effect: nil) })
    }
    var previous: Display?
    return Deck(
      try slides.enumerated().map { index, slide in
        try Self.named(index) {
          let source = try slide.patch.file.map(picture)
          var display = try slide.patch.applied(
            to: previous, source: source, side: side, size: size)
          display.transition = display.transition ?? transition
          previous = display
          return Deck.Slide(
            display: display, notes: slide.notes, gesture: slide.gesture, effect: slide.effect)
        }
      })
  }

  private func display(_ page: String, _ side: Display.Side) -> Display {
    var display = Display(source: page, side: side)
    (display.size, display.transition) = (size, transition)
    return display
  }

  private static func slides(_ value: Any) throws -> [Entry] {
    guard let list = value as? [Any], 1...Deck.limit ~= list.count else {
      throw CommandError("Expected slides as a list of 1 to \(Deck.limit) slides")
    }
    return try list.enumerated().map { index, value in
      try named(index) {
        var fields = try ObjectFields(value, in: "slides")
        let notes = try fields.text("notes", limit: 4000)
        let (gesture, effect): (Gesture?, Effect?) =
          (try fields.choice("gesture"), try fields.choice("effect"))
        return Entry(
          patch: try DisplayPatch(fields.rest), notes: notes, gesture: gesture, effect: effect)
      }
    }
  }

  private static func named<Value>(_ index: Int, _ work: () throws -> Value) throws -> Value {
    do { return try work() } catch let error as CommandError {
      throw CommandError("In slide \(index + 1): " + error.message)
    }
  }
}

extension DeckPlan {
  /// The fields of a slide stay in the schema of avatar.display.set, so that the list of tools remains short.
  static var schema: Message {
    var fields = ScenePatch.object([
      "file": [
        "type": "string", "pattern": "^/",
        "description": "Absolute path of a PDF document. Every page becomes a slide.",
      ],
      "slides": [
        "type": "array", "items": ["type": "object"], "minItems": 1, "maxItems": Deck.limit,
        "description":
          "Each slide has the fields of display in avatar_display_set and optionally notes, the text "
          + "you want to say, and a gesture or effect that plays when it appears. A card with shown reveals its other entries one by one. A slide without "
          + "file and card continues the previous one, for example with a detail.",
      ],
      "size": [
        "type": "string", "enum": Display.Size.allCases.map(\.rawValue),
        "description": "large by default",
      ],
      "side": ["type": "string", "enum": Display.Side.allCases.map(\.rawValue)],
      "transition": [
        "type": "string", "enum": Display.Transition.allCases.map(\.rawValue),
        "description": "For every slide without its own",
      ],
    ])
    fields["description"] = "Use either file or slides."
    return fields
  }
}
