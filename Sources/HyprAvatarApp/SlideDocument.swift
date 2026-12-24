import CoreGraphics
import CoreText
import Foundation
import HyprIPC

/// One slide as a picture together with its words. Places and lengths are shares of the page from the top left.
struct SlidePage {
  struct Word {
    let text: String
    let x: Double
    /// The baseline.
    let y: Double
    let width: Double
    let size: Double
  }

  /// A JPEG file.
  let picture: Data
  let words: [Word]
}

/// Writes slides into a PDF. Its words are invisible, but they can be found and copied. They lie behind the picture,
/// because emoji are always drawn.
@MainActor final class SlideDocument {
  private static let page = CGRect(x: 0, y: 0, width: 960, height: 540)
  private let context: CGContext

  init(_ file: URL, title: String?) throws {
    var page = Self.page
    var details: [CFString: Any] = [kCGPDFContextCreator: "HyprAvatar"]
    details[kCGPDFContextTitle] = title
    guard let context = CGContext(file as CFURL, mediaBox: &page, details as CFDictionary) else {
      throw CommandError("Cannot write " + file.path)
    }
    self.context = context
  }

  func add(_ slide: SlidePage) throws {
    guard let source = CGDataProvider(data: slide.picture as CFData),
      let picture = CGImage(
        jpegDataProviderSource: source, decode: nil, shouldInterpolate: true,
        intent: .defaultIntent)
    else { throw CommandError("The stage returned no picture") }
    context.beginPDFPage(nil)
    context.setTextDrawingMode(.invisible)
    slide.words.forEach(write)
    context.draw(picture, in: Self.page)
    context.endPDFPage()
  }

  func finish() { context.closePDF() }

  /// The font differs from the one in the picture, so the word is stretched to its width.
  private func write(_ word: SlidePage.Word) {
    let font = CTFontCreateWithName("Helvetica" as CFString, word.size * Self.page.height, nil)
    let line = CTLineCreateWithAttributedString(
      NSAttributedString(
        string: word.text, attributes: [.init(kCTFontAttributeName as String): font]))
    let width = CTLineGetTypographicBounds(line, nil, nil, nil)
    guard width > 0 else { return }
    context.saveGState()
    context.translateBy(x: word.x * Self.page.width, y: (1 - word.y) * Self.page.height)
    context.scaleBy(x: word.width * Self.page.width / width, y: 1)
    context.textPosition = .zero
    CTLineDraw(line, context)
    context.restoreGState()
  }
}
