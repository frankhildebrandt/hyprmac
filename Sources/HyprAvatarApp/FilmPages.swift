import HyprAvatarControl

/// A talk as the pages of a document.
extension FilmTalk {
  /// A slide with all its entries, in the design that the stage has at that time.
  struct Page {
    let slide: Display
    let design: Design?

    init(_ slide: Display, _ design: Design?) {
      (self.slide, self.design) = (slide.whole, design)
    }

    func looks(like other: Page) -> Bool {
      slide.source == other.slide.source && slide.card == other.slide.card && design == other.design
    }
  }

  /// One page for each slide from the current one on. A reader sees the whole card at once, so slides that only show
  /// details of the one before share its page, and those without a display have none.
  /// The commands of the slides may change the design on the way.
  var pages: [Page] {
    var stage = stage
    let all = deck.slides.map { slide in
      for command in slide.commands ?? [] {
        try? stage.apply(command, lights: lights, addons: addons)
      }
      return slide.display.map { Page($0, stage.design?.look) }
    }
    return all[deck.index...].compactMap(\.self).reduce(into: []) { pages, page in
      if pages.last?.looks(like: page) != true { pages.append(page) }
    }
  }
}
