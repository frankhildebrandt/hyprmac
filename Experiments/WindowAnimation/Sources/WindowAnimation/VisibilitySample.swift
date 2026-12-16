import AppKit
import ScreenCaptureKit

/// Sample the composed display over a dark patch in the fixture, above a white backing window.
struct VisibilitySample {
  let region: CGRect

  init(frame: CGRect, screenTop: CGFloat) {
    region = CGRect(x: frame.minX + 44, y: screenTop - frame.minY - 52, width: 8, height: 8)
  }

  func brightness() async throws -> UInt8 {
    try await Task.sleep(for: .milliseconds(150))
    let image = try await SCScreenshotManager.captureImage(in: region)
    guard
      let context = CGContext(
        data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 1,
        space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue),
      let data = context.data
    else { fail("Cannot sample the test region.") }
    context.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
    return data.load(as: UInt8.self)
  }
}
