import QuartzCore
import ScreenCaptureKit

@MainActor
enum SnapshotCapture {
  enum Failure: Error {
    case permissionRequired, windowMissing, invalidSize
  }

  /// Each filter includes one explicitly selected window, even if another window covers it.
  static func filters(for ids: [CGWindowID]) async throws -> [SCContentFilter] {
    let begin = CACurrentMediaTime()
    guard CGPreflightScreenCaptureAccess() else { throw Failure.permissionRequired }
    let checked = CACurrentMediaTime()
    let content = try await SCShareableContent.excludingDesktopWindows(
      true, onScreenWindowsOnly: true)
    let filters = try ids.map { id in
      guard let window = content.windows.first(where: { $0.windowID == id }) else {
        throw Failure.windowMissing
      }
      return SCContentFilter(desktopIndependentWindow: window)
    }
    let listed = CACurrentMediaTime()
    print(
      String(
        format: "check_ms=%.2f list_ms=%.2f", (checked - begin) * 1000, (listed - checked) * 1000))
    return filters
  }

  static func images(for ids: [CGWindowID]) async throws -> [CGImage] {
    let begin = CACurrentMediaTime()
    let filters = try await filters(for: ids)
    let listed = CACurrentMediaTime()
    let captures = filters.map { filter in
      Task { try await capture(filter) }
    }
    defer {
      for task in captures { task.cancel() }
    }
    var images: [CGImage] = []
    for task in captures { images.append(try await task.value) }
    let end = CACurrentMediaTime()
    print(
      String(
        format: "capture_ms=%.2f images_ms=%.2f",
        (end - begin) * 1000, (end - listed) * 1000))
    return images
  }

  static func configuration(for filter: SCContentFilter) throws -> SCStreamConfiguration {
    let scale = CGFloat(filter.pointPixelScale)
    let config = SCStreamConfiguration()
    config.width = Int((filter.contentRect.width * scale).rounded())
    config.height = Int((filter.contentRect.height * scale).rounded())
    guard config.width > 0, config.height > 0 else { throw Failure.invalidSize }
    config.showsCursor = false
    config.ignoreShadowsSingleWindow = true
    return config
  }

  private static func capture(_ filter: SCContentFilter) async throws -> CGImage {
    let config = try configuration(for: filter)
    let image = try await SCScreenshotManager.captureImage(
      contentFilter: filter, configuration: config)
    guard image.width == config.width, image.height == config.height else {
      throw Failure.invalidSize
    }
    return image
  }
}
