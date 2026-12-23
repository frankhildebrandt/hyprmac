/// A talk as the pages of a document.
extension Deck {
  /// One page for each slide from the current one on. A reader sees the whole card at once, so slides that only show
  /// details of the one before share its page.
  package var pages: [Display] {
    slides[index...].map(\.display).reduce(into: []) { pages, next in
      if let last = pages.last, last.source == next.source, last.card == next.card { return }
      var page = next
      (page.shown, page.focus) = (nil, nil)
      pages.append(page)
    }
  }
}
