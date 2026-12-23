/// A talk as the pages of a document.
extension Deck {
  /// One page for each slide from the current one on. A reader sees the whole card at once, so slides that only show
  /// details of the one before share its page. index names the first slide of a page, counted from 0.
  package var pages: [(index: Int, display: Display)] {
    slides.indices[index...].reduce(into: []) { pages, index in
      var page = slides[index].display
      if let last = pages.last?.display, last.source == page.source, last.card == page.card {
        return
      }
      (page.shown, page.focus) = (nil, nil)
      pages.append((index, page))
    }
  }
}
