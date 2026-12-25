import HyprIPC

/// The place in a recording at which a slide or one of its entries appears.
enum TakeMark: Sendable {
  case words(String)
  case seconds(Double)

  static let quoteLimit = 300
  /// A shorter time would only flicker.
  private static let shortest = 0.5
  /// The display needs a moment to open, so it begins a little before the words.
  private static let lead = 0.3

  static func read(_ value: Any) throws -> [TakeMark] {
    let list = value as? [Any] ?? [value]
    let marks = list.compactMap { value -> TakeMark? in
      switch AddonValue(value) {
      case .text(let text) where 1...quoteLimit ~= text.count: .words(text)
      case .number(let seconds) where seconds >= 0: .seconds(seconds)
      default: nil
      }
    }
    guard !marks.isEmpty, marks.count == list.count else {
      throw CommandError("Expected at as words of the recording, as seconds or as a list of them")
    }
    return marks
  }

  /// The time of the slide and that of its first word, after which the next quote is searched.
  private func time(in transcript: Transcript, after last: Double) throws -> (
    slide: Double, word: Double
  ) {
    switch self {
    case .seconds(let seconds): return (seconds, seconds)
    case .words(let quote):
      guard !transcript.words.isEmpty else {
        throw CommandError(
          "The recording has no transcript in \(transcript.language). Use seconds in at, or see avatar.take.transcript."
        )
      }
      guard let start = transcript.start(of: quote, after: last) else {
        throw CommandError(
          "“\(quote)” is not in the recording after \((last * 10).rounded() / 10) seconds. avatar.take.transcript tells its words."
        )
      }
      return (start - Self.lead, start)
    }
  }

  /// The seconds for which every step of every slide stays. The first slide begins with the recording and the last one
  /// ends with it.
  static func beats(
    of slides: [(slide: Deck.Slide, marks: [TakeMark])], in transcript: Transcript
  ) throws -> [[Double]] {
    var (last, word) = (0.0, 0.0)
    var isFirst = true
    let starts = try SlideFaults.map(slides, title: \.slide.display?.card?.title) { slide, marks in
      let marks = isFirst && marks.isEmpty ? [.seconds(0)] : marks
      guard marks.count == 1 || marks.count == slide.stepCount else {
        throw CommandError(
          "Expected at once or \(slide.stepCount) times, once for each step that shown reveals")
      }
      return try marks.map { mark in
        let (time, spoken) = isFirst ? (0, 0) : try mark.time(in: transcript, after: word)
        guard isFirst || time >= last + shortest, time <= transcript.seconds - shortest else {
          throw CommandError(
            "\((time * 10).rounded() / 10) seconds are too close to the slide before, the entry before or the end of the recording"
          )
        }
        (last, word, isFirst) = (time, spoken, false)
        return time
      }
    }
    let ends = starts.dropFirst().compactMap(\.first) + [transcript.seconds]
    return zip(zip(slides, starts), ends).map { item, end in
      let (count, times) = (item.0.slide.stepCount, item.1)
      guard times.count == count else {
        return Array(repeating: (end - times[0]) / Double(count), count: count)
      }
      return zip(times, times.dropFirst() + [end]).map { $1 - $0 }
    }
  }

  static var schema: Message {
    let place: [Any] = [
      ["type": "string", "minLength": 1, "maxLength": quoteLimit],
      ["type": "number", "minimum": 0],
    ]
    return [
      "anyOf": place + [["type": "array", "items": ["anyOf": place], "minItems": 1] as Message],
      "description":
        "Only in a talk with take: the first words with which this slide appears, quoted from avatar_take_transcript, or the seconds. "
        + "The words are searched after the place of the slide before. A list also gives the place of every entry that shown reveals.",
    ]
  }
}
