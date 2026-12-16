import CoreVideo
import Testing

@testable import WindowAnimation

private func sample() throws -> CVPixelBuffer {
  var buffer: CVPixelBuffer?
  CVPixelBufferCreate(nil, 5, 4, kCVPixelFormatType_32BGRA, nil, &buffer)
  let image = try #require(buffer)
  CVPixelBufferLockBaseAddress(image, [])
  defer { CVPixelBufferUnlockBaseAddress(image, []) }
  let base = try #require(CVPixelBufferGetBaseAddress(image))
  for row in 0..<4 {
    let line = base.advanced(by: row * CVPixelBufferGetBytesPerRow(image))
    for x in 0..<5 {
      line.storeBytes(of: UInt32(row * 10 + x), toByteOffset: x * 4, as: UInt32.self)
    }
  }
  return image
}

@Test func samplesOnlyTheCoveredBottomLeftPixels() throws {
  let strip = OverlayStrip(left: true, width: 1, height: 2)
  #expect(try strip.pixels(in: sample()) == [20, 30])
}

@Test func samplesBothPixelColumnsAtTheRightRetinaEdge() throws {
  let strip = OverlayStrip(left: false, width: 2, height: 2)
  #expect(try strip.pixels(in: sample()) == [23, 24, 33, 34])
}
