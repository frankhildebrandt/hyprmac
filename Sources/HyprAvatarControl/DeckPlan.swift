import HyprIPC

/// The description of a new talk: the pages of a PDF document or a list of slides. TalkFile has already opened other files.
package struct DeckPlan {
  package let document: String?
  /// The slide that appears first, for example after a correction.
  package let start: Int
  private struct Entry {
    let patch: DisplayPatch
    let notes: String?
    let gesture: Gesture?
    let effect: Effect?
    let say: String?
    let seconds: Double?
    let commands: [[String]]
  }

  private let slides: [Entry]
  private let size: Display.Size
  private let side: Display.Side?
  private let transition: Display.Transition?
  private let seconds: Double?
  private let isPlaying: Bool
  private let loop: Bool
  /// The ID of a design for the whole talk.
  package let design: String?

  private static let seconds = 0.5...600

  package init(_ json: String) throws {
    var fields = try ObjectFields(AddonFunction.decode(json, kibibytes: 256), in: "deck")
    document = try fields.path("file", of: "a document")
    size = try fields.choice("size") ?? .large
    side = try fields.choice("side")
    transition = try fields.choice("transition")
    seconds = try fields.optionalNumber("seconds", in: Self.seconds)
    isPlaying = try fields.flag("autoplay")
    loop = try fields.flag("loop")
    design = try fields.text("design", limit: 48)
    start = try fields.take("slide").map(Self.start) ?? 1
    slides = try fields.take("slides").map(Self.slides) ?? []
    try fields.finish()
    if let design, !ScenePatch.matches(design, AddonManifest.idPattern) {
      throw CommandError("Expected design as the ID of an installed design")
    }
    guard document == nil || slides.isEmpty else {
      throw CommandError("Expected either file or slides")
    }
    guard document != nil || !slides.isEmpty else { throw CommandError("Expected file or slides") }
    _ = try deck(pages: [""], side: .right) { $0 }
  }

  /// Everything the figure says.
  var words: [String] { slides.compactMap(\.say) }

  /// The pictures and movies of all slides.
  var files: [String] { slides.flatMap(\.patch.files) }

  /// A slide without a file or card continues the previous one, for example with a detail. Others start
  /// with the size and the side of the talk.
  package func deck(
    pages: [String], side usual: Display.Side, picture: (String) throws -> String
  ) throws -> Deck {
    let side = side ?? usual
    if document != nil {
      return Deck(
        dressed(
          pages.map {
            Deck.Slide(
              display: display($0, side), notes: nil, gesture: nil, effect: nil, say: nil,
              seconds: seconds, commands: nil)
          }),
        isPlaying: isPlaying, loop: loop)
    }
    var previous: Display?
    /// Slides that continue a faulty one cannot be judged.
    var isUnclear = false
    return Deck(
      dressed(
        try SlideFaults.map(slides, title: \.patch.title) { slide -> Deck.Slide? in
          if slide.patch.hasContent { isUnclear = true } else if isUnclear { return nil }
          guard previous != nil || slide.patch.hasContent else {
            throw CommandError(
              "The first slide needs a file or a card. In Markdown, begin with a heading, a text or a picture."
            )
          }
          let sources = try slide.patch.files.map(picture)
          var display = try slide.patch.applied(
            to: slide.patch.hasContent ? nil : previous, sources: sources, side: side, size: size)
          display.transition = display.transition ?? transition
          previous = display
          previous?.shown = nil
          isUnclear = false
          return Deck.Slide(
            display: display, notes: slide.notes, gesture: slide.gesture, effect: slide.effect,
            say: slide.say,
            seconds: slide.seconds ?? (slide.say == nil && !display.takesItsTime ? seconds : nil),
            commands: slide.commands.isEmpty ? nil : slide.commands)
        }.compactMap(\.self)), isPlaying: isPlaying, loop: loop)
  }

  /// The first slide also puts on the design, so that it belongs to the talk like all other commands.
  private func dressed(_ slides: [Deck.Slide]) -> [Deck.Slide] {
    guard let design, var first = slides.first else { return slides }
    first.commands = [[AvatarCommand.use.rawValue, design]] + (first.commands ?? [])
    return [first] + slides.dropFirst()
  }

  private func display(_ page: String, _ side: Display.Side) -> Display {
    var display = Display(source: page, side: side)
    (display.size, display.transition) = (size, transition)
    return display
  }

  private static func start(_ value: Any) throws -> Int {
    guard case .number(let number)? = AddonValue(value), let slide = Int(exactly: number),
      1...Deck.limit ~= slide
    else { throw CommandError("Expected slide as a number from 1 to \(Deck.limit)") }
    return slide
  }

  private static func slides(_ value: Any) throws -> [Entry] {
    guard let list = value as? [Any], 1...Deck.limit ~= list.count else {
      throw CommandError("Expected slides as a list of 1 to \(Deck.limit) slides")
    }
    return try SlideFaults.map(list, title: title) { value in
      var fields = try ObjectFields(value, in: "slides")
      let notes = try fields.text("notes", limit: 4000)
      let say = try fields.text("say", limit: Speech.limit)
      if let say, Speech(say, after: nil).phrases.isEmpty {
        throw CommandError("Expected words in say")
      }
      let seconds = try fields.optionalNumber("seconds", in: seconds)
      let commands = try fields.take("commands").map(SlideCommands.read) ?? []
      let (gesture, effect): (Gesture?, Effect?) =
        (try fields.choice("gesture"), try fields.choice("effect"))
      try fields.finish(others: DisplayPatch.names)
      return Entry(
        patch: try DisplayPatch(fields.rest), notes: notes, gesture: gesture, effect: effect,
        say: say, seconds: seconds, commands: commands)
    }
  }

  private static func title(_ slide: Any) -> String? {
    ((slide as? Message)?["card"] as? Message)?["title"] as? String
  }
}

extension Display {
  /// A countdown or a movie tells itself how long it takes.
  fileprivate var takesItsTime: Bool { card?.timer != nil || movieSeconds != nil }
}

extension DeckPlan {
  /// The fields of a slide stay in the schema of avatar.display.set, so that the list of tools remains short.
  static var schema: Message {
    var fields = ScenePatch.object([
      "file": [
        "type": "string", "pattern": "^/",
        "description":
          "Absolute path of a PDF, a Markdown file or a JSON file with these fields. In Markdown, a heading or --- begins "
          + "a slide, * lists reveal their points one by one, <!-- comments --> are notes, <!-- say: words --> are spoken, "
          + "a mermaid block with a flowchart is drawn and a code block named slide holds the other fields of a slide as JSON.",
      ],
      "slides": [
        "type": "array", "items": ["type": "object"], "minItems": 1, "maxItems": Deck.limit,
        "description":
          "Use the display fields of avatar_display_set directly on each slide. The first slide needs file or card. "
          + "Later slides can continue the previous one with a field such as zoom. Commands alone cannot make a slide. "
          + "Optional notes stay off screen. On entry, gesture and effect play once, the figure speaks say and commands direct the stage, "
          + #"such as [["avatar.light", "stage"], ["avatar.move", -1.5, 0], ["avatar.prop.call", "wheel", "spin", {}]]. "#
          + "A command is the name of a tool with dots, followed by its arguments in their order. "
          + "Allowed are \(SlideCommands.names). "
          + "With shown, the remaining entries appear one by one without replaying commands.",
      ],
      "slide": [
        "type": "integer", "minimum": 1, "maximum": Deck.limit,
        "description":
          "Begin with this slide, for example to go on after a correction. The stage is as the slides before leave it.",
      ],
      "autoplay": [
        "type": "boolean",
        "description":
          "Turn the pages by itself, after the words of say or after seconds. avatar_deck_go also takes play and pause.",
      ],
      "loop": [
        "type": "boolean",
        "description": "Begin again after the last slide, for example at a stand.",
      ],
      "seconds": [
        "type": "number", "minimum": seconds.lowerBound, "maximum": seconds.upperBound,
        "description":
          "How long a slide without say, timer and movie stays with autoplay. Entries that appear one by one share this time. A slide can have its own seconds.",
      ],
      "size": [
        "type": "string", "enum": Display.Size.allCases.map(\.rawValue),
        "description": "large by default. A slide can have its own size and side.",
      ],
      "side": ["type": "string", "enum": Display.Side.allCases.map(\.rawValue)],
      "design": [
        "type": "string", "pattern": AddonManifest.idPattern,
        "description":
          "The company design that all cards of the talk wear, as the ID of an add-on of the kind design: colours, logo and fonts, "
          + "also in films and PDFs. avatar_addon_list names them, hologram is the usual look. Leave out accent in the cards.",
      ],
      "transition": [
        "type": "string", "enum": Display.Transition.allCases.map(\.rawValue),
        "description": "For every slide without its own",
      ],
    ])
    fields["description"] = "Use either file or slides. The other fields go with both."
    return fields
  }
}
