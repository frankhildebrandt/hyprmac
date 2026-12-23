import HyprIPC

/// The pictures of a film.
package struct FilmFormat: Equatable, Sendable {
  package let width: Int
  package let height: Int
  /// Pictures per second.
  package let fps: Int

  package init(width: Int = 1920, height: Int = 1080, fps: Int = 30) {
    (self.width, self.height, self.fps) = (width, height, fps)
  }
}

/// The wish for a film. Without a talk of its own it shows the open one.
package struct FilmPlan {
  package let file: String
  package let format: FilmFormat
  package let deck: DeckPlan?
  /// Somebody has agreed that the film takes the place of an existing file.
  package let replace: Bool

  private static let sides = 240...3840
  private static let rates = 12...60

  package init(_ json: String) throws {
    var fields = try ObjectFields(AddonFunction.decode(json, kibibytes: 256), in: "film")
    guard let file = try fields.path("file", of: "the film"), file.lowercased().hasSuffix(".mp4")
    else { throw CommandError("Expected file as the absolute path of an MP4 file") }
    self.file = file
    let usual = FilmFormat()
    format = FilmFormat(
      width: try Self.whole("width", in: Self.sides, from: &fields) ?? usual.width,
      height: try Self.whole("height", in: Self.sides, from: &fields) ?? usual.height,
      fps: try Self.whole("fps", in: Self.rates, from: &fields) ?? usual.fps)
    replace = try fields.flag("replace")
    deck = try fields.take("deck").map(Self.deck)
    try fields.finish()
    guard format.width % 2 == 0, format.height % 2 == 0 else {
      throw CommandError("Expected an even width and height")
    }
  }

  private static func deck(_ value: Any) throws -> DeckPlan {
    guard let fields = value as? Message else {
      throw CommandError("Expected deck as an object like the one of avatar.deck.open")
    }
    return try DeckPlan(Wire.encode(fields))
  }

  private static func whole(
    _ name: String, in range: ClosedRange<Int>, from fields: inout ObjectFields
  ) throws -> Int? {
    guard let value = fields.take(name) else { return nil }
    guard case .number(let number)? = AddonValue(value), let whole = Int(exactly: number),
      range.contains(whole)
    else {
      throw CommandError(
        "Expected \(name) as a whole number from \(range.lowerBound) to \(range.upperBound)")
    }
    return whole
  }
}

extension FilmPlan {
  static var schema: Message {
    func whole(_ range: ClosedRange<Int>, _ usual: Int) -> Message {
      [
        "type": "integer", "minimum": range.lowerBound, "maximum": range.upperBound,
        "description": "\(usual) by default",
      ]
    }
    let usual = FilmFormat()
    var schema = ScenePatch.object([
      "file": [
        "type": "string", "pattern": "^/.*\\.[mM][pP]4$",
        "description": "Absolute path of the new MP4 file",
      ],
      "deck": [
        "type": "object",
        "description":
          "A talk with the fields of deck in avatar_deck_open, for example a file. Without it, the open talk becomes the film.",
      ],
      "width": whole(sides, usual.width), "height": whole(sides, usual.height),
      "fps": whole(rates, usual.fps),
      "replace": ["type": "boolean", "description": "Replace an existing file"],
    ])
    schema["required"] = ["file"]
    return schema
  }
}
