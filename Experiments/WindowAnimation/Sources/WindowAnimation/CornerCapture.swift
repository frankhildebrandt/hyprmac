import AppKit
import ScreenCaptureKit

@MainActor
struct CornerCapture {
  let screen: NSScreen
  let region: CGRect

  func image(excluding pair: (helper: pid_t, overlay: Int)? = nil) async throws -> CGImage {
    if pair == nil { try await Task.sleep(for: .milliseconds(150)) }
    let filter = try await filter(excluding: pair)
    return try await SCScreenshotManager.captureImage(
      contentFilter: filter, configuration: configuration())
  }

  func filter(excluding pair: (helper: pid_t, overlay: Int)?) async throws -> SCContentFilter {
    let content = try await SCShareableContent.excludingDesktopWindows(
      false, onScreenWindowsOnly: true)
    let id =
      screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
    guard let display = content.displays.first(where: { $0.displayID == id })
    else { fail("Test display unavailable.") }
    var excluded: [SCWindow] = []
    if let pair {
      guard
        let window = content.windows.first(where: {
          $0.owningApplication?.processID == pair.helper && $0.windowLayer == 0
        }), let panel = content.windows.first(where: { $0.windowID == CGWindowID(pair.overlay) })
      else { fail("Cannot exclude both test windows.") }
      excluded = [window, panel]
    }
    return SCContentFilter(display: display, excludingWindows: excluded)
  }

  /// Crop in display-local points and preserve the display's backing resolution.
  func configuration() -> SCStreamConfiguration {
    let config = SCStreamConfiguration()
    config.sourceRect = CGRect(
      x: region.minX - screen.frame.minX, y: screen.frame.maxY - region.maxY,
      width: region.width, height: region.height)
    config.width = Int(region.width * screen.backingScaleFactor)
    config.height = Int(region.height * screen.backingScaleFactor)
    config.showsCursor = false
    return config
  }

  func report(_ label: String, _ image: CGImage, against reference: CGImage) {
    guard reference.width == image.width, reference.height == image.height
    else { fail("Image size changed.") }
    let difference = PixelDifference(reference: pixels(reference), sample: pixels(image))
    print("\(label) changed_px=\(difference.changed) peak=\(difference.peak)")
  }

  func pixels(_ image: CGImage) -> [UInt8] {
    let count = image.width * image.height * 4
    guard let space = CGColorSpace(name: CGColorSpace.sRGB),
      let context = CGContext(
        data: nil, width: image.width, height: image.height, bitsPerComponent: 8,
        bytesPerRow: image.width * 4, space: space,
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue),
      let data = context.data
    else { fail("Cannot convert corner image.") }
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    return Array(UnsafeBufferPointer(start: data.assumingMemoryBound(to: UInt8.self), count: count))
  }
}
