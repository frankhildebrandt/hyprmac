import AppKit
import PDFKit
import Testing

@testable import HyprAvatarApp

@MainActor @Test(arguments: ["Übersicht 2027", "Start 🚀🎉 jetzt"])
func theDocumentHasWidePagesWhoseWordsCanBeFound(_ text: String) throws {
  let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".pdf")
  defer { try? FileManager.default.removeItem(at: file) }
  let word = SlidePage.Word(text: text, x: 0.1, y: 0.2, width: 0.4, size: 0.1)
  let document = try SlideDocument(file, title: "Jahresplan")
  try document.add(SlidePage(picture: green(), words: [word]))
  try document.add(SlidePage(picture: green(), words: []))
  document.finish()

  let read = try #require(PDFDocument(url: file))
  #expect(read.pageCount == 2)
  #expect(read.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String == "Jahresplan")
  let page = try #require(read.page(at: 0))
  let shape = CGRect(x: 0, y: 0, width: 960, height: 540)
  #expect(page.bounds(for: .mediaBox) == shape)
  let found = try #require(read.findString(text, withOptions: []).first)
  let place = found.bounds(for: page)
  #expect(abs(place.minX - 96) < 3 && abs(place.width - 384) < 8, "\(place)")
  #expect(place.minY < 432 && place.maxY > 450, "\(place)")

  let picture = NSBitmapImageRep(
    cgImage: try #require(
      page.thumbnail(of: shape.size, for: .mediaBox).cgImage(
        forProposedRect: nil, context: nil, hints: nil)))
  let colours = Set(
    (0..<picture.pixelsWide / 8).map { picture.colorAt(x: $0 * 8, y: picture.pixelsHigh / 6) }
      .compactMap { $0.map { Int(($0.redComponent * 10).rounded()) } })
  #expect(colours.count == 1, "the words are invisible")
}

@MainActor @Test func aBrokenPictureIsAnError() throws {
  let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".pdf")
  defer { try? FileManager.default.removeItem(at: file) }
  let document = try SlideDocument(file, title: nil)
  #expect(throws: (any Error).self) {
    try document.add(SlidePage(picture: Data("no".utf8), words: []))
  }
}

private func green() throws -> Data {
  let picture = try #require(
    NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: 160, pixelsHigh: 90, bitsPerSample: 8, samplesPerPixel: 4,
      hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
  NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: picture)
  NSColor.green.set()
  NSRect(x: 0, y: 0, width: 160, height: 90).fill()
  return try #require(picture.representation(using: .jpeg, properties: [:]))
}
