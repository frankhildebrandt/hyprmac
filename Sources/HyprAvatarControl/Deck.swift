import HyprIPC

/// A talk. The display shows one of its slides, a card can take several steps.
package struct Deck: Codable, Equatable, Sendable {
  package struct Slide: Codable, Equatable, Sendable {
    package let display: Display
    /// What the presenter wants to say. The stage does not show it.
    package let notes: String?
  }

  package static let limit = 200
  package let slides: [Slide]
  private var step = 0

  package init(_ slides: [Slide]) { self.slides = slides }

  /// Everything the display shows during the talk, one after the other.
  private var steps: [(slide: Int, display: Display)] {
    slides.enumerated().flatMap { index, slide in slide.display.steps.map { (index, $0) } }
  }

  package var display: Display { steps[step].display }
  package var sources: [String] { slides.map(\.display.source) }

  /// The place in the talk and the notes for it.
  package var summary: Message {
    let slide = steps[step].slide
    var message: Message = ["slide": slide + 1, "of": slides.count]
    message["notes"] = slides[slide].notes
    return message
  }

  /// Nothing happens beyond the first and the last step.
  package mutating func go(_ target: String) throws {
    let steps = steps
    switch target {
    case "next": step = min(step + 1, steps.count - 1)
    case "previous": step = max(step - 1, 0)
    case "first": step = 0
    case "last": step = steps.firstIndex { $0.slide == slides.count - 1 } ?? step
    default:
      guard let index = steps.firstIndex(where: { String($0.slide + 1) == target }) else {
        throw CommandError("The deck has slides 1 to \(slides.count)")
      }
      step = index
    }
  }

  static let targets = "^(next|previous|first|last|[1-9][0-9]{0,2})$"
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
