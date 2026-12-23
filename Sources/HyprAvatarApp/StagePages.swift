import Foundation
import HyprAvatarControl
import HyprIPC

/// Slides as pages, without the figure and the room around them.
extension StageView {
  func page(_ slide: Display) async throws -> SlidePage {
    let display = try Wire.decode(String(decoding: JSONEncoder().encode(slide), as: UTF8.self))
    let answer = try await film("return await film.page(display)", ["display": display]) as? Message
    return SlidePage(
      picture: try Self.picture(answer?["picture"]),
      words: (answer?["words"] as? [Message] ?? []).compactMap(SlidePage.Word.init))
  }
}

extension SlidePage.Word {
  fileprivate init?(_ message: Message) {
    guard let text = message["text"] as? String, let x = message["x"] as? Double,
      let y = message["y"] as? Double, let width = message["width"] as? Double,
      let size = message["size"] as? Double
    else { return nil }
    self.init(text: text, x: x, y: y, width: width, size: size)
  }
}

extension FilmStudio {
  /// Write the slides of a talk into a PDF.
  func print(_ deck: Deck, _ file: URL, _ progress: (Double) -> Void) async throws {
    let stage = StageView(files: files, addons: addons, pictures: pictures)
    try await stage.prepareForFilm()
    let pages = deck.pages
    let document = try SlideDocument(file, title: pages.first?.card?.title)
    defer { document.finish() }
    for (index, slide) in pages.enumerated() {
      try document.add(await stage.page(slide))
      progress(Double(index + 1) / Double(pages.count))
    }
  }
}
