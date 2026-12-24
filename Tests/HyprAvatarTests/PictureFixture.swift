import AppKit
import Testing
import UniformTypeIdentifiers

/// A picture whose left half is red and whose right half is blue.
func redAndBlue(width: Int = 160, height: Int = 100) throws -> CGImage {
  let context = try #require(
    CGContext(
      data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
  context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
  context.fill(CGRect(x: 0, y: 0, width: width / 2, height: height))
  context.setFillColor(red: 0, green: 0, blue: 1, alpha: 1)
  context.fill(CGRect(x: width / 2, y: 0, width: width - width / 2, height: height))
  return try #require(context.makeImage())
}

/// Write a picture as a file of the given type. The orientation follows the EXIF numbers.
func save(_ image: CGImage, to url: URL, as type: UTType = .png, orientation: Int = 1) throws {
  try FileManager.default.createDirectory(
    at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
  let target = try #require(
    CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil))
  CGImageDestinationAddImage(
    target, image, [kCGImagePropertyOrientation: orientation] as CFDictionary)
  try #require(CGImageDestinationFinalize(target))
}

/// A picture in one colour.
func plain(_ color: NSColor, as type: NSBitmapImageRep.FileType = .png) throws -> Data {
  let picture = try #require(
    NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: 160, pixelsHigh: 90, bitsPerSample: 8, samplesPerPixel: 4,
      hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
  NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: picture)
  color.set()
  NSRect(x: 0, y: 0, width: 160, height: 90).fill()
  return try #require(picture.representation(using: type, properties: [:]))
}

extension NSBitmapImageRep {
  /// Count the points whose red, green and blue fulfil a condition, in the whole picture or in a part of it.
  func count(
    x: Range<Int>? = nil, y: Range<Int>? = nil, step: Int = 1,
    where fits: (CGFloat, CGFloat, CGFloat) -> Bool
  ) -> Int {
    let (columns, rows) = (x ?? 0..<pixelsWide, y ?? 0..<pixelsHigh)
    return stride(from: rows.lowerBound, to: rows.upperBound, by: step).reduce(0) { sum, y in
      sum
        + stride(from: columns.lowerBound, to: columns.upperBound, by: step).count { x in
          guard let color = colorAt(x: x, y: y) else {
            Issue.record("There is no point at \(x), \(y)")
            return false
          }
          return fits(color.redComponent, color.greenComponent, color.blueComponent)
        }
    }
  }
}
