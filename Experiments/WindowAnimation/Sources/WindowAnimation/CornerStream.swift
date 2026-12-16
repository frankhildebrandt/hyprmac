import AppKit
import ScreenCaptureKit

@MainActor
struct CornerStream {
  let capture: CornerCapture
  let overlay: ParkingOverlay
  let overlap: CGRect

  func run(helper: pid_t, reference: CGImage) async throws {
    guard overlap.size == CGSize(width: 1, height: MovingStripes.period)
    else { fail("Expected a 1 by 32 point window edge.") }
    let stripes = MovingStripes(in: overlay.background)
    try await Task.sleep(for: .milliseconds(300))
    try await CornerLoad.measure("baseline")
    let stream = WindowStream()
    let scale = Int(capture.screen.backingScaleFactor)
    let strip = OverlayStrip(
      left: overlap.minX == capture.region.minX, width: scale,
      height: MovingStripes.period * scale)
    var previous: [UInt32]?
    var ages: [Double] = []
    stream.onFrame = { output in
      guard let buffer = output.frame.buffer, let pixels = strip.pixels(in: buffer)
      else { fail("Invalid overlay strip.") }
      guard pixels != previous else { return }
      previous = pixels
      guard let image = try? output.image() else { fail("Invalid corner frame.") }
      overlay.show(image, over: overlap)
      ages.append((CACurrentMediaTime() - output.frame.time) * 1000)
    }
    do {
      try await start(stream, helper: helper, colorSpace: reference.colorSpace?.name)
      try await Task.sleep(for: .milliseconds(200))
      ages.removeAll()
      let initial = stream.count
      let begin = CACurrentMediaTime()
      try await CornerLoad.measure("moving")
      let elapsed = CACurrentMediaTime() - begin
      print(
        String(
          format: "fps=%.1f updates_hz=%.1f", Double(stream.count - initial) / elapsed,
          Double(ages.count) / elapsed), "age_p95_ms=\(p95(ages))")
      guard !stream.failed, !ages.isEmpty else { throw WindowStream.Failure.stopped }
      stripes.stop()
      try await Task.sleep(for: .milliseconds(300))
      let before = stream.count
      ages.removeAll()
      try await CornerLoad.measure("still", samples: 7)
      print("still_frames=\(stream.count - before) still_updates=\(ages.count)")
      capture.report("settled", try await capture.image(), against: reference)
      let resumed = MovingStripes(in: overlay.background)
      ages.removeAll()
      try await checkMotion()
      resumed.stop()
      guard !stream.failed, !ages.isEmpty else { throw WindowStream.Failure.stopped }
    } catch {
      await stream.stop()
      throw error
    }
    await stream.stop()
  }

  private func start(_ stream: WindowStream, helper: pid_t, colorSpace: CFString?) async throws {
    let start = CACurrentMediaTime()
    let filter = try await capture.filter(excluding: (helper, overlay.cover.windowNumber))
    let config = capture.configuration()
    config.minimumFrameInterval = CMTime(value: 1, timescale: 60)
    if let colorSpace { config.colorSpaceName = colorSpace }
    try await stream.start(filter, configuration: config)
    while stream.count == 0 {
      guard !stream.failed, CACurrentMediaTime() - start < 2 else {
        throw WindowStream.Failure.unavailable
      }
      try await Task.sleep(for: .milliseconds(5))
    }
    print(String(format: "warmup_ms=%.1f", (CACurrentMediaTime() - start) * 1000))
  }

  private func checkMotion() async throws {
    let left = overlap.minX == capture.region.minX
    var samples: [Int] = []
    for _ in 0..<12 {
      let image = try await capture.image()
      if let lag = MovingStripes.lag(in: image, capture: capture, left: left) {
        samples.append(lag)
      }
    }
    print("lag_px=\(samples) valid=\(samples.count)/12")
    guard !samples.isEmpty else { fail("Could not identify the moving stripes.") }
  }
}
