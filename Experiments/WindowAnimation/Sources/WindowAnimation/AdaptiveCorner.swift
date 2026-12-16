import AppKit
@preconcurrency import ScreenCaptureKit

@MainActor
final class AdaptiveCorner {
  let capture: CornerCapture
  let overlay: ParkingOverlay
  let overlap: CGRect
  let strip: OverlayStrip
  private var activity = CornerActivity()
  private var stream: WindowStream?
  private var probes = 0
  private var starts = 0
  private var firstUpdate: Double?
  private var firstLive: Double?

  init(capture: CornerCapture, overlay: ParkingOverlay, overlap: CGRect) {
    self.capture = capture
    self.overlay = overlay
    self.overlap = overlap
    let scale = Int(capture.screen.backingScaleFactor)
    strip = OverlayStrip(
      left: overlap.minX == capture.region.minX, width: scale,
      height: MovingStripes.period * scale)
  }

  private func show(_ buffer: CVPixelBuffer, live: Bool) -> Bool {
    guard let pixels = strip.pixels(in: buffer) else { fail("Invalid corner buffer.") }
    guard activity.receive(pixels, at: CACurrentMediaTime()) else { return false }
    guard let image = try? WindowStream.image(from: buffer) else { fail("Invalid frame.") }
    overlay.show(image, over: overlap)
    if firstUpdate == nil { firstUpdate = CACurrentMediaTime() }
    if live && firstLive == nil { firstLive = CACurrentMediaTime() }
    return true
  }

  /// Detect movement from the excluded-window capture alone, independently of the test driver.
  private func observe(_ filter: SCContentFilter, config: SCStreamConfiguration) async throws {
    while !Task.isCancelled {
      if let stream {
        guard !stream.failed else { throw WindowStream.Failure.stopped }
        if activity.shouldPause(at: CACurrentMediaTime()) {
          await stream.stop()
          self.stream = nil
        } else {
          try await Task.sleep(for: .milliseconds(50))
        }
      } else {
        try await Task.sleep(for: .milliseconds(250))
        let sample = try await SCScreenshotManager.captureSampleBuffer(
          contentFilter: filter, configuration: config)
        try Task.checkCancellation()
        guard let buffer = sample.imageBuffer else { throw WindowStream.Failure.unavailable }
        probes += 1
        if show(buffer, live: false) { try await start(filter, config: config) }
      }
    }
  }

  private func start(_ filter: SCContentFilter, config: SCStreamConfiguration) async throws {
    let output = WindowStream()
    output.onFrame = { [weak self] frame in
      if let buffer = frame.frame.buffer { _ = self?.show(buffer, live: true) }
    }
    stream = output
    try await output.start(filter, configuration: config)
    starts += 1
  }

  func run(helper: pid_t, reference: CGImage, adaptive: Bool) async throws {
    guard overlap.size == CGSize(width: 1, height: MovingStripes.period) else {
      fail("Unexpected overlap.")
    }
    let filter = try await capture.filter(excluding: (helper, overlay.cover.windowNumber))
    let config = capture.configuration()
    config.minimumFrameInterval = CMTime(value: 1, timescale: 60)
    if let name = reference.colorSpace?.name { config.colorSpaceName = name }
    let stripes = MovingStripes(in: overlay.background)
    try await start(filter, config: config)
    let worker = Task {
      if adaptive { try await observe(filter, config: config) }
    }
    let trial = Task {
      try await Task.sleep(for: .milliseconds(400))
      guard firstLive != nil else { throw WindowStream.Failure.unavailable }
      stripes.stop()
      try await Task.sleep(for: .milliseconds(950))
      try await CornerLoad.measure(adaptive ? "adaptive" : "continuous", samples: 25)
      print("still_running=\(stream != nil) starts=\(starts) probes=\(probes)")
      capture.report("settled", try await capture.image(), against: reference)
      for delay in [0, 130] {
        try await Task.sleep(for: .milliseconds(delay))
        try await checkWake()
        try await Task.sleep(for: .milliseconds(850))
      }
    }
    let result = await trial.result
    worker.cancel()
    let observation = await worker.result
    await stream?.stop()
    do { try observation.get() } catch is CancellationError {}
    try result.get()
  }

  private func checkWake() async throws {
    let paused = stream == nil
    firstUpdate = nil
    firstLive = nil
    let begin = CACurrentMediaTime()
    let stripes = MovingStripes(in: overlay.background)
    defer { stripes.stop() }
    while firstLive == nil && CACurrentMediaTime() - begin < 0.8 {
      try await Task.sleep(for: .milliseconds(5))
    }
    guard let firstUpdate, let firstLive else { throw WindowStream.Failure.unavailable }
    let image = try await capture.image()
    guard let lag = MovingStripes.lag(in: image, capture: capture, left: strip.left)
    else { fail("Missing stripes.") }
    print(
      "paused=\(paused) update_ms=\(Int((firstUpdate-begin)*1000)) live_ms=\(Int((firstLive-begin)*1000)) lag_px=\(lag)"
    )
  }
}
