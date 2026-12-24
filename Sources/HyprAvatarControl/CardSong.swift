import HyprIPC

extension Card {
  /// The loudness of a song over its time, with its sections and the place that is meant.
  package struct Song: Codable, Equatable, Sendable {
    static let limit = 16

    package struct Section: Codable, Equatable, Sendable {
      static let textLimit = 32

      package let text: String
      /// Seconds from the beginning of the song.
      package let from: Double
      package fileprivate(set) var rating: Rating?

      init(_ value: Any) throws {
        var fields = try ObjectFields(value, in: "sections")
        text = try fields.required("text", limit: Self.textLimit)
        from = try fields.number("from")
        rating = try fields.choice("rating")
        try fields.finish()
      }
    }

    /// First the path of the file, then the address of its wave.
    package internal(set) var file: String
    package private(set) var sections: [Section]
    package private(set) var at: Double?

    init(_ value: Any) throws {
      var fields = try ObjectFields(value, in: "song")
      guard let file = try fields.path("file", of: "a song") else {
        throw CommandError("Expected file of song")
      }
      self.file = file
      sections = try Card.list(
        "sections", 1...Self.limit, fields.take("sections") ?? [], Section.init)
      at = try fields.optionalNumber("at", in: 0...1e6)
      try fields.finish()
      try check()
    }

    private func check() throws {
      let starts = sections.map(\.from)
      guard (starts.first ?? 0) >= 0, zip(starts, starts.dropFirst()).allSatisfy(<) else {
        throw CommandError("Expected sections in their order, each with a later from in seconds")
      }
    }

    /// Everything on the card has to lie within the song.
    func checkLength() throws {
      guard let seconds = TimedSource.song.seconds(file) else {
        throw CommandError("Expected a sound file such as MP3, M4A or WAV in file of song")
      }
      for moment in sections.map(\.from) + [at ?? 0] where moment > seconds {
        throw CommandError("The song ends after \(seconds) seconds, before \(moment)")
      }
    }

    /// The marked place and the ratings change while the song is visible.
    var withoutLiveParts: Self {
      var song = self
      song.at = nil
      for index in sections.indices { song.sections[index].rating = nil }
      return song
    }

    static var schema: Message {
      let seconds: Message = ["type": "number", "minimum": 0]
      let section = object(
        [
          "text": Card.text(Section.textLimit, "Such as Intro, Verse or Drop"),
          "from": seconds.merging(["description": "Seconds from the beginning"]) { $1 },
          "rating": rating,
        ], ["text", "from"])
      return object(
        [
          "file": [
            "type": "string", "pattern": "^/",
            "description": "Absolute path of a sound file on this Mac, such as MP3, M4A or WAV",
          ],
          "sections": list(1...limit, section, "In their order. Each one lasts until the next."),
          "at": seconds.merging(["description": "Marks this second, for example of a fault"]) {
            $1
          },
        ], ["file", "sections"],
        "The course of a song: its loudness as a wave with the names of its sections. It makes no sound. Send the card again with another at, and the mark glides there."
      )
    }
  }
}
