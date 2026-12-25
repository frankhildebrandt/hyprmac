import CoreImage
import CoreMedia
import HyprIPC

/// Cuts a person out of a recording. The new movie shows the colours in its upper half and the mask in its lower one.
struct TakeCutter: Sendable {
  /// Seconds between two pictures that tell where the person is.
  private static let pause = 0.5
  private static let matteWidth = 96
  /// The mask holds numbers and no colours, so nothing may convert it.
  private static var raw: [CIContextOption: Any] {
    [.workingColorSpace: NSNull(), .outputColorSpace: NSNull()]
  }

  let mask: PersonMask

  func cut(
    _ movie: URL, to file: URL, progress: @MainActor (Double) -> Void
  ) async throws -> TakeOutline {
    let source = try await TakeSource(movie)
    let size = source.size
    let target = try TakeFile(file, CGSize(width: size.width, height: 2 * size.height))
    let context = CIContext(options: Self.raw)
    var mattes: [TakeOutline.Matte] = []
    do {
      while let (picture, time) = try source.next() {
        try Task.checkCancellation()
        let (cutout, both) = (try cut(picture, to: size, in: context), try target.blank())
        context.render(cutout.both, to: both, bounds: cutout.both.extent, colorSpace: nil)
        if time.seconds >= Double(mattes.count) * Self.pause {
          mattes.append(Self.matte(cutout.mask, in: context))
        }
        try await target.add(both, at: time)
        await progress(min(1, time.seconds / source.seconds))
      }
    } catch {
      target.cancel()
      throw error
    }
    try await target.finish()
    guard let outline = TakeOutline(mattes) else {
      throw CommandError("Nobody can be seen in \(movie.lastPathComponent)")
    }
    return outline
  }

  private func cut(_ picture: CVPixelBuffer, to size: CGSize, in context: CIContext) throws
    -> (mask: CIImage, both: CIImage)
  {
    try autoreleasepool {
      let color = CIImage(cvPixelBuffer: picture).filling(size)
      let found = try mask(Self.reduced(picture, color, in: context))
      let gray = found.map { CIImage(cvPixelBuffer: $0).filling(size).gray } ?? .black
      let matte = gray.cropped(to: CGRect(origin: .zero, size: size))
      let above = color.transformed(by: .init(translationX: 0, y: size.height))
      return (matte, above.composited(over: matte))
    }
  }

  /// Large pictures become smaller first, because a mask of their size takes much longer.
  private static func reduced(_ picture: CVPixelBuffer, _ color: CIImage, in context: CIContext)
    throws -> CVPixelBuffer
  {
    let (width, height) = (Int(color.extent.width), Int(color.extent.height))
    guard CVPixelBufferGetWidth(picture) != width || CVPixelBufferGetHeight(picture) != height
    else { return picture }
    var small: CVPixelBuffer?
    let surface = [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary
    CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_32BGRA, surface, &small)
    guard let small else { throw CommandError("There is not enough memory for the recording") }
    context.render(color, to: small, bounds: color.extent, colorSpace: nil)
    return small
  }

  private static func matte(_ mask: CIImage, in context: CIContext) -> TakeOutline.Matte {
    let rows = max(1, Int((Double(matteWidth) * mask.extent.height / mask.extent.width).rounded()))
    let small = mask.filling(CGSize(width: matteWidth, height: rows))
    var values = [UInt8](repeating: 0, count: matteWidth * rows)
    context.render(
      small, toBitmap: &values, rowBytes: matteWidth, bounds: small.extent, format: .R8,
      colorSpace: nil)
    return TakeOutline.Matte(width: matteWidth, values: values)
  }
}

extension CIImage {
  /// The whole picture in another size.
  fileprivate func filling(_ size: CGSize) -> CIImage {
    transformed(by: .init(scaleX: size.width / extent.width, y: size.height / extent.height))
      .cropped(to: CGRect(origin: .zero, size: size))
  }

  /// A mask has only a red channel.
  fileprivate var gray: CIImage {
    let red = CIVector(x: 1, y: 0, z: 0, w: 0)
    return applyingFilter("CIColorMatrix", parameters: ["inputGVector": red, "inputBVector": red])
  }
}
