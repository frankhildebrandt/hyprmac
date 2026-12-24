import CoreGraphics
import Foundation
import HyprAvatarControl
import HyprIPC
import Synchronization

extension PictureStore {
  private static let pagePixels = 2560.0

  /// Draw every page of a PDF document as a picture, unless it is already there. The pages share all processor cores.
  func takePages(_ path: String) throws -> [String] {
    guard let data = Self.read(path), let document = Self.document(data) else {
      throw CommandError("Cannot read a PDF document in " + path)
    }
    let count = document.numberOfPages
    guard 1...Deck.limit ~= count else {
      throw CommandError("Expected a document of 1 to \(Deck.limit) pages")
    }
    let name = Self.digest(data)
    let sources = Mutex([String?](repeating: nil, count: count))
    DispatchQueue.concurrentPerform(iterations: count) { index in
      let source = page(index + 1, of: data, "\(name)-\(index + 1)")
      sources.withLock { $0[index] = source }
    }
    let pages = sources.withLock { $0.compactMap(\.self) }
    guard pages.count == count else { throw CommandError("Cannot draw every page of " + path) }
    return pages
  }

  private func page(_ number: Int, of data: Data, _ name: String) -> String? {
    if let source = known(name + ".") { return source }
    return Self.document(data)?.page(at: number).flatMap(Self.draw)
      .flatMap { try? save($0, as: .jpeg, name) }
  }

  /// A locked document has no pages for us. Each thread reads its own copy.
  private static func document(_ data: Data) -> CGPDFDocument? {
    CGDataProvider(data: data as CFData).flatMap(CGPDFDocument.init)
      .flatMap { $0.isUnlocked ? $0 : nil }
  }

  private static func draw(_ page: CGPDFPage) -> CGImage? {
    let box = page.getBoxRect(.cropBox)
    let isUpright = page.rotationAngle % 180 == 0
    let size = isUpright ? box.size : CGSize(width: box.height, height: box.width)
    guard size.width > 0, size.height > 0, let colors = CGColorSpace(name: CGColorSpace.sRGB)
    else { return nil }
    let scale = pagePixels / max(size.width, size.height)
    let pixels = CGRect(
      x: 0, y: 0, width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
    guard
      let context = CGContext(
        data: nil, width: Int(pixels.width), height: Int(pixels.height), bitsPerComponent: 8,
        bytesPerRow: 0, space: colors, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    else { return nil }
    context.setFillColor(gray: 1, alpha: 1)
    context.fill(pixels)
    context.scaleBy(x: scale, y: scale)
    context.concatenate(
      page.getDrawingTransform(
        .cropBox, rect: CGRect(origin: .zero, size: size), rotate: 0, preserveAspectRatio: true))
    context.interpolationQuality = .high
    context.drawPDFPage(page)
    return context.makeImage()
  }
}
