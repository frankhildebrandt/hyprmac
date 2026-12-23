import Foundation
import HyprAvatarControl
import HyprIPC

/// Slides as pages, without the figure and the room around them.
extension StageView {
  func page(_ slide: Display, in design: Design?) async throws -> SlidePage {
    let display = try slide.message(in: design)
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
  func print(_ talk: FilmTalk, _ file: URL, _ progress: (Double) -> Void) async throws {
    let stage = StageView(files: files, addons: addons, pictures: pictures)
    try await stage.prepareForFilm()
    let pages = talk.pages
    let document = try SlideDocument(file, title: pages.first?.slide.card?.title)
    defer { document.finish() }
    for (index, page) in pages.enumerated() {
      try document.add(await stage.page(page.slide, in: page.design))
      progress(Double(index + 1) / Double(pages.count))
    }
  }
}
