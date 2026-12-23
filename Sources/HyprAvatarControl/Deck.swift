import Foundation
import HyprIPC

/// A talk. The display shows one of its slides, a card can take several steps.
package struct Deck: Codable, Equatable, Sendable {
  package struct Slide: Codable, Equatable, Sendable {
    package let display: Display
    /// What the presenter wants to say. The stage does not show it.
    package let notes: String?
    /// Played once when the slide appears.
    package let gesture: Gesture?
    package let effect: Effect?
    /// Spoken by the figure when the slide appears.
    package let say: String?
    /// How long the slide stays when the deck plays by itself.
    package let seconds: Double?
    /// Direct the light, the figure and the props when the slide appears.
    package internal(set) var commands: [[String]]?
  }

  package static let limit = 200
  /// The seconds after the last slide of a talk that plays by itself, until the stage is tidied up.
  package static let farewell = 5.0
  package let slides: [Slide]
  private var step = 0
  /// Turns its own pages and ends a moment after the last slide.
  package private(set) var isPlaying: Bool
  /// The first slide follows the last one.
  private let loop: Bool?

  package init(_ slides: [Slide], isPlaying: Bool = false, loop: Bool = false) {
    self.slides = slides
    self.isPlaying = isPlaying
    self.loop = loop ? true : nil
  }

  package mutating func pause() { isPlaying = false }

  /// The time of the current step. A slide without its own time waits for its timer or movie, for the words or for a quick reader. lengths holds the seconds of recorded sentences.
  package func duration(_ lengths: [String: Double] = [:]) -> Double {
    slide.pace(lengths) + (isAtEnd ? Self.farewell : 0)
  }

  /// The time of the whole talk when it plays by itself.
  package func length(_ lengths: [String: Double] = [:]) -> Double {
    slides.reduce(0) { $0 + $1.duration(lengths) }
  }

  /// The planned start of every slide if the current one starts now, including all earlier steps.
  package func starts(at now: Date, lengths: [String: Double]) -> [Date] {
    var elapsed = 0.0
    let times = slides.map { slide in
      defer { elapsed += slide.duration(lengths) }
      return elapsed
    }
    let current = times[index]
    return times.map { now.addingTimeInterval($0 - current) }
  }

  /// Everything the figure says during the talk.
  package var words: [String] { slides.compactMap(\.say) }

  /// Everything the display shows during the talk, one after the other.
  private var steps: [(slide: Int, display: Display)] {
    slides.enumerated().flatMap { index, slide in slide.display.steps.map { (index, $0) } }
  }

  /// The number of the current slide, counted from 0.
  package var index: Int { steps[step].slide }
  package var slide: Slide { slides[index] }
  package var display: Display { steps[step].display }

  /// A loop has no end.
  package var isAtEnd: Bool { step == steps.count - 1 && loop != true }

  /// The first slide always has content of its own.
  package var isAtFirstSlide: Bool { index == 0 }

  package var pictures: [String] { slides.flatMap(\.display.pictures) }

  /// The place in the talk and the notes for it. A slide that reveals its entries also tells the step.
  package var summary: Message {
    var message: Message = ["slide": index + 1, "of": slides.count]
    message["notes"] = slide.notes
    let parts = steps.indices.filter { steps[$0].slide == index }
    if parts.count > 1 { (message["step"], message["steps"]) = (step - parts[0] + 1, parts.count) }
    if isPlaying { message["playing"] = true }
    if isAtEnd { message["last"] = true }
    return message
  }

  /// The same talk as a film shows it: it turns its own pages once from this slide to the end.
  package func film(from slide: Int = 1) throws -> Deck {
    var film = Deck(slides, isPlaying: true)
    try film.go(String(slide))
    return film
  }

  /// Nothing happens beyond the first and the last step, unless the talk is a loop. Play at the end starts over.
  /// The answer tells whether a slide begins. Revealing another entry does not count, a new round does.
  @discardableResult package mutating func go(_ target: String) throws -> Bool {
    let (steps, last) = (steps, step)
    let isAtEnd = step == steps.count - 1
    let startsOver = isAtEnd && target == (loop == true ? "next" : "play")
    switch target {
    case "next": step = isAtEnd ? (loop == true ? 0 : step) : step + 1
    case "previous": step = max(step - 1, 0)
    case "first": step = 0
    case "pause": isPlaying = false
    case "play":
      isPlaying = true
      if isAtEnd, loop != true { step = 0 }
    case "last": step = steps.firstIndex { $0.slide == slides.count - 1 } ?? step
    default:
      guard let index = steps.firstIndex(where: { String($0.slide + 1) == target }) else {
        throw CommandError("The deck has slides 1 to \(slides.count)")
      }
      step = index
    }
    return startsOver || steps[step].slide != steps[last].slide
  }

  static let targets = "^(next|previous|first|last|play|pause|[1-9][0-9]{0,2})$"
}

extension Deck.Slide {
  fileprivate func duration(_ lengths: [String: Double]) -> Double {
    pace(lengths) * Double(display.steps.count)
  }

  /// The time of each step in seconds.
  fileprivate func pace(_ lengths: [String: Double]) -> Double {
    let count = Double(display.steps.count)
    let words = say.map { Speech($0, after: nil, lengths: lengths).seconds + 1.2 }
    let timer = display.card?.timer.map { $0.seconds + 4 }
    let movie = display.movieSeconds.map { $0 + 0.8 }
    let needed = [timer, movie, words].compactMap(\.self).max()
    return max(0.5, (seconds ?? needed ?? 3 + 2.5 * count) / count)
  }
}

extension Display {
  /// A card that starts with some of its entries reveals the others one by one. The figure points at the new one.
  fileprivate var steps: [Display] {
    guard let shown, let entries = card?.entries, shown < entries else { return [self] }
    return [self]
      + (shown + 1...entries).map { entry in
        var next = self
        (next.shown, next.focus, next.point) = (entry, entry, nil)
        return next
      }
  }
}
