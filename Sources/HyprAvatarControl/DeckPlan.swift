import HyprIPC

/// The description of a new talk: the pages of a PDF document or a list of slides. TalkFile has already opened other files.
package struct DeckPlan {
  package let document: String?
  /// The slide that appears first, for example after a correction.
  package let start: Int
  private struct Entry {
    /// Missing if the slide leaves the display as it is.
    let patch: DisplayPatch?
    /// Closes the display.
    let isBlank: Bool
    /// Everything else. Its display is still open.
    let directions: Deck.Slide
    /// Its places in the recording of the talk.
    let marks: [TakeMark]
  }

  private let slides: [Entry]
  private let size: Display.Size
  private let side: Display.Side?
  private let projection: Display.Projection?
  private let transition: Display.Transition?
  private let seconds: Double?
  private let isPlaying: Bool
  private let loop: Bool
  /// The ID of a design for the whole talk.
  package let design: String?
  /// The ID of the recorded figure that gives the talk.
  package let take: String?

  private static let seconds = 0.5...600

  package init(_ json: String) throws {
    try self.init(fields: ObjectFields.decode(json, "the deck", kibibytes: 256))
  }

  init(fields value: Any) throws {
    var fields = try ObjectFields(value, in: "deck")
    document = try fields.path("file", of: "a document")
    size = try fields.choice("size") ?? .large
    side = try fields.choice("side")
    projection = try fields.choice("projection")
    transition = try fields.choice("transition")
    seconds = try fields.optionalNumber("seconds", in: Self.seconds)
    isPlaying = try fields.flag("autoplay")
    loop = try fields.flag("loop")
    design = try fields.text("design", limit: 48)
    take = try fields.text("take", limit: 48)
    start = try fields.whole("slide", in: 1...Deck.limit) ?? 1
    slides = try fields.take("slides").map(Self.slides) ?? []
    try fields.finish()
    if let design, !ScenePatch.matches(design, AddonManifest.idPattern) {
      throw CommandError("Expected design as the ID of an installed design")
    }
    guard document == nil || slides.isEmpty else {
      throw CommandError("Expected either file or slides")
    }
    guard document != nil || !slides.isEmpty else { throw CommandError("Expected file or slides") }
    try checkTake()
    _ = try deck(pages: [""], side: .right) { $0 }
  }

  /// A recording sets every time and speaks all words itself.
  private func checkTake() throws {
    guard take != nil else {
      guard slides.allSatisfy(\.marks.isEmpty) else {
        throw CommandError("at belongs to a talk with the recording of a figure in take")
      }
      return
    }
    guard document == nil else { throw CommandError("A talk with take needs slides, not pages") }
    _ = try SlideFaults.map(Array(slides.enumerated()), title: \.element.patch?.title) {
      index, slide in
      guard slide.directions.say == nil, slide.directions.seconds == nil else {
        throw CommandError(
          "The recording speaks and sets the time. Use at in place of say and seconds.")
      }
      guard index == 0 ? slide.marks.count != 1 : !slide.marks.isEmpty else {
        throw CommandError(
          index == 0
            ? "The first slide begins with the recording. Leave out at."
            : "Expected at with the words with which this slide appears")
      }
    }
  }

  /// Everything the figures say aloud.
  var words: [Passage] { Passage.all(in: slides.map(\.directions)) }

  /// The pictures, movies and songs of all slides.
  var files: [String] { slides.flatMap { $0.patch?.files ?? [] } }

  /// A slide without a file or card continues the previous one, for example with a detail. Others start
  /// with the size and the side of the talk. Before the first one and after a blank slide there is no display. Without the
  /// words of its recording a talk has no times yet.
  package func deck(
    pages: [String], side usual: Display.Side, transcript: Transcript? = nil,
    picture: (String) throws -> String
  ) throws -> Deck {
    let side = side ?? usual
    if document != nil {
      return Deck(
        dressed(
          pages.map {
            Deck.Slide(
              display: display($0, side), notes: nil, gesture: nil, effect: nil, say: nil,
              silent: nil, subtitles: nil, seconds: seconds, cut: nil, commands: nil)
          }),
        isPlaying: isPlaying, loop: loop)
    }
    var previous: Display?
    /// Slides that continue a faulty one cannot be judged.
    var isUnclear = false
    var directed =
      try SlideFaults.map(slides, title: \.patch?.title) { slide -> Deck.Slide? in
        let hasContent = slide.patch?.hasContent == true
        if hasContent { isUnclear = true } else if isUnclear, !slide.isBlank { return nil }
        if slide.isBlank { previous = nil }
        let display =
          try slide.patch.map { patch in
            guard previous != nil || hasContent else {
              throw CommandError("There is no display to change. Name a file or a card.")
            }
            var display = try patch.applied(
              to: hasContent ? nil : previous, sources: patch.files.map(picture), side: side,
              size: size)
            display.projection = display.projection ?? projection
            display.transition = display.transition ?? transition
            return display
          } ?? previous
        previous = display
        previous?.shown = nil
        isUnclear = false
        var directed = slide.directions
        directed.display = display
        if directed.say == nil, display?.takesItsTime != true {
          directed.seconds = directed.seconds ?? seconds
        }
        return directed
      }.compactMap(\.self)
    if let transcript {
      let beats = try TakeMark.beats(
        of: zip(directed, slides).map { ($0, $1.marks) }, in: transcript)
      for index in directed.indices { directed[index].beats = beats[index] }
    }
    return Deck(
      dressed(directed), isPlaying: isPlaying || take != nil, loop: loop, take: take)
  }

  /// The first slide also brings the recorded figure and the design, so that they belong to the talk like all other commands.
  private func dressed(_ slides: [Deck.Slide]) -> [Deck.Slide] {
    let uses = [take, design].compactMap(\.self).map { [AvatarCommand.use.rawValue, $0] }
    guard !uses.isEmpty, var first = slides.first else { return slides }
    first.commands = uses + (first.commands ?? [])
    return [first] + slides.dropFirst()
  }

  private func display(_ page: String, _ side: Display.Side) -> Display {
    var display = Display(source: page, side: side)
    (display.size, display.transition) = (size, transition)
    display.projection = projection
    return display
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
      let (silent, subtitles) = (
        try fields.optionalFlag("silent"), try fields.optionalFlag("subtitles")
      )
      guard say != nil || silent == nil && subtitles == nil else {
        throw CommandError("silent and subtitles belong to the words in say")
      }
      let seconds = try fields.optionalNumber("seconds", in: seconds)
      let commands = try fields.take("commands").map(SlideCommands.read) ?? []
      let (gesture, effect): (Gesture?, Effect?) =
        (try fields.choice("gesture"), try fields.choice("effect"))
      let marks = try fields.take("at").map(TakeMark.read) ?? []
      let (isBlank, cut) = (try fields.flag("blank"), try fields.flag("cut"))
      try fields.finish(others: DisplayPatch.names)
      let patch = fields.rest.isEmpty ? nil : try DisplayPatch(fields.rest)
      guard patch == nil || !isBlank else {
        throw CommandError("A blank slide has no display. Leave out \(names(fields.rest)).")
      }
      let hasDirection =
        !commands.isEmpty || seconds != nil || cut || !marks.isEmpty
        || [say, gesture?.rawValue, effect?.rawValue].contains { $0 != nil }
      guard patch != nil || isBlank || hasDirection else {
        throw CommandError(
          "Expected something to show or a direction such as commands. In Markdown, begin with a heading, a text or a picture."
        )
      }
      return Entry(
        patch: patch, isBlank: isBlank,
        directions: Deck.Slide(
          display: nil, notes: notes, gesture: gesture, effect: effect, say: say,
          silent: silent == true ? true : nil, subtitles: subtitles, seconds: seconds,
          cut: cut ? true : nil, commands: commands.isEmpty ? nil : commands),
        marks: marks)
    }
  }

  private static func names(_ fields: Message) -> String {
    fields.keys.sorted().joined(separator: ", ")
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
  /// What a slide has beyond the display.
  private static var slideSchema: Message {
    func flag(_ description: String) -> Message {
      ["type": "boolean", "description": description]
    }
    return [
      "type": "object",
      "properties": [
        "notes": ["type": "string", "description": "The text you keep in mind"],
        "gesture": ["type": "string", "enum": Gesture.allCases.map(\.rawValue)],
        "effect": ["type": "string", "enum": Effect.allCases.map(\.rawValue)],
        "say": ["type": "string", "description": "Also with directions as in avatar_say"],
        "silent": flag("Move the lips to say without a sound"),
        "subtitles": flag("false hides the words of say"),
        "seconds": [
          "type": "number", "minimum": seconds.lowerBound, "maximum": seconds.upperBound,
        ],
        "at": TakeMark.schema,
        "blank": flag("Close the display"),
        "cut": flag(
          "Cut the whole stage instead of only the display: what commands change, also figure, room, props and camera, is ready in the first picture. Then gesture, effect and say begin."
        ),
        "commands": [
          "type": "array", "items": ["type": "array"], "maxItems": SlideCommands.limit,
          "description":
            #"For example [["avatar.light", "stage"], ["avatar.move", -1.5, 0], ["avatar.prop.call", "wheel", "spin", {}]]. "#
            + "A command is the name of a tool with dots, followed by its arguments in their order. "
            + "Allowed are \(SlideCommands.names).",
        ],
      ],
    ]
  }

  /// The fields of the display stay in the schema of avatar.display.set, so that the list of tools remains short.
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
        "type": "array", "items": slideSchema, "minItems": 1, "maxItems": Deck.limit,
        "description":
          "Use the display fields of avatar_display_set directly on each slide, together with those named here. "
          + "A slide without file and card continues the previous one, for example with zoom or only with "
          + "directions such as commands. Before the first file or card there is no display. "
          + "On entry, gesture and effect play once, the figure speaks say and commands direct the stage. "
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
      "take": [
        "type": "string", "pattern": AddonManifest.idPattern,
        "description":
          "The ID of a figure from avatar_take_import whose recording gives this talk. It comes on the stage, speaks with its own sound and subtitles, "
          + "and the pages turn by themselves at the words in at of each slide. The first slide begins with the recording and needs no at. "
          + "say and seconds are not possible.",
      ],
      "projection": Display.projectionSchema,
      "transition": Display.transitionSchema,
    ])
    fields["description"] = "Use either file or slides. The other fields go with both."
    return fields
  }
}
