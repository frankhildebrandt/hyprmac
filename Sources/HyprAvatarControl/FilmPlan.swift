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

/// The wish for a film or for the slides as a PDF. Without a talk of its own it shows the open one.
package struct FilmPlan {
  package let file: String
  /// Slides in a PDF have none.
  package let format: FilmFormat?
  package let deck: DeckPlan?
  /// Somebody has agreed that the film takes the place of an existing file.
  package let replace: Bool
  /// Only look for problems of the talk and make no file.
  package let isCheck: Bool

  private static let sides = 240...3840
  private static let rates = 12...60

  package init(_ json: String) throws {
    var fields = try ObjectFields(AddonFunction.decode(json, kibibytes: 256), in: "film")
    guard let file = try fields.path("file", of: "the film"),
      let kind = [".mp4", ".pdf"].first(where: file.lowercased().hasSuffix)
    else { throw CommandError("Expected file as the absolute path of an MP4 or PDF file") }
    self.file = file
    format = kind == ".mp4" ? try Self.format(&fields) : nil
    replace = try fields.flag("replace")
    isCheck = try fields.flag("check")
    deck = try fields.take("deck").map(Self.deck)
    try fields.finish()
  }

  private static func format(_ fields: inout ObjectFields) throws -> FilmFormat {
    let usual = FilmFormat()
    let format = FilmFormat(
      width: try whole("width", in: sides, from: &fields) ?? usual.width,
      height: try whole("height", in: sides, from: &fields) ?? usual.height,
      fps: try whole("fps", in: rates, from: &fields) ?? usual.fps)
    guard format.width % 2 == 0, format.height % 2 == 0 else {
      throw CommandError("Expected an even width and height")
    }
    return format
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
        "description": "Only for a film, \(usual) by default",
      ]
    }
    let usual = FilmFormat()
    var schema = ScenePatch.object([
      "file": [
        "type": "string", "pattern": "^/.*\\.([mM][pP]4|[pP][dD][fF])$",
        "description": "Absolute path of the new file: .mp4 for a film, .pdf for the slides",
      ],
      "deck": [
        "type": "object",
        "description":
          "A talk with the fields of deck in avatar_deck_open, for example a file. Without it, the open talk is used.",
      ],
      "width": whole(sides, usual.width), "height": whole(sides, usual.height),
      "fps": whole(rates, usual.fps),
      "replace": ["type": "boolean", "description": "Replace an existing file"],
      "check": [
        "type": "boolean",
        "description":
          "Make no file. The reply only names problems of the commands and the length, so check a long talk first.",
      ],
    ])
    schema["required"] = ["file"]
    return schema
  }
}
