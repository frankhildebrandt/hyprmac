import AppKit

@MainActor
enum ParkingOverlayExperiment {
  enum Mode: String {
    case snapshot = "--park-overlay"
    case stream = "--park-stream"
    case adaptive = "--park-adaptive"
  }

  static func run(mode: Mode) async {
    let screens = NSScreen.screens
    guard let primary = screens.first, CGPreflightScreenCaptureAccess(), AXIsProcessTrusted()
    else { fail("A display, Screen Recording and Accessibility are required.") }
    let layout = ParkingLayout(displays: screens.map(\.frame))
    let size = Scenario.move.frames(in: primary.visibleFrame)[0].from.size
    var count = 0
    do {
      for (index, screen) in screens.enumerated() {
        for target in layout.targets(for: size, on: index) {
          guard layout.displays == NSScreen.screens.map(\.frame)
          else { fail("Display arrangement changed.") }
          let left = target.minX < screen.frame.minX
          let region = CGRect(
            x: left ? screen.frame.minX : screen.frame.maxX - 96, y: screen.frame.minY,
            width: 96, height: 96)
          print(
            "display=\(index + 1) side=\(left ? "left" : "right") scale=\(screen.backingScaleFactor)"
          )
          let capture = CornerCapture(screen: screen, region: region)
          if mode == .adaptive {
            for adaptive in [count.isMultiple(of: 2), !count.isMultiple(of: 2)] {
              try await probe(
                capture, target: target, primary: primary, mode: mode, adaptive: adaptive)
            }
          } else {
            try await probe(capture, target: target, primary: primary, mode: mode)
          }
          count += 1
        }
      }
    } catch {
      fail("Overlay experiment failed: \(error)")
    }
    guard count > 0 else { fail("No free corner.") }
    print("Completed \(count) corner probes.")
    exit(0)
  }

  private static func probe(
    _ capture: CornerCapture, target: CGRect, primary: NSScreen, mode: Mode, adaptive: Bool = false
  )
    async throws
  {
    let overlay = ParkingOverlay(region: capture.region)
    defer { overlay.hide() }
    let reference = try await capture.image()
    let helper = AXWindow(scenario: .move, screen: primary)
    defer { helper.stop() }
    let original = helper.frame()
    helper.apply(target, resize: false)
    let parked = try await capture.image()
    let frame = helper.frame()
    let overlap = frame.intersection(capture.screen.frame)
    guard !overlap.isEmpty, capture.region.contains(overlap),
      NSScreen.screens.allSatisfy({ $0 == capture.screen || $0.frame.intersection(frame).isEmpty })
    else { fail("Unexpected parking position.") }
    print("overlap_pt=\(overlap.size) capture_px=\(reference.width)x\(reference.height)")
    capture.report("parked", parked, against: reference)

    let padded = overlap.insetBy(dx: -32, dy: -32).intersection(capture.region)
    overlay.show(reference, over: padded)
    capture.report("padded", try await capture.image(), against: reference)
    overlay.show(reference, over: overlap)
    capture.report("frame_only", try await capture.image(), against: reference)

    var checks: [(String, CGImage)] = []
    switch mode {
    case .adaptive:
      let trial = AdaptiveCorner(capture: capture, overlay: overlay, overlap: overlap)
      try await trial.run(helper: helper.processID, reference: reference, adaptive: adaptive)
    case .stream:
      let experiment = CornerStream(capture: capture, overlay: overlay, overlap: overlap)
      try await experiment.run(helper: helper.processID, reference: reference)
    case .snapshot:
      overlay.background.backgroundColor = .systemBlue
      checks.append(("stale", try await capture.image()))
      let start = CACurrentMediaTime()
      let update = try await capture.image(
        excluding: (helper.processID, overlay.cover.windowNumber))
      print(String(format: "capture_ms=%.2f", (CACurrentMediaTime() - start) * 1000))
      overlay.show(update, over: overlap)
      checks.append(("refreshed", try await capture.image()))
    }
    guard helper.frame() == frame else { fail("Parked window moved.") }
    overlay.cover.orderOut(nil)
    if mode == .snapshot { checks.append(("uncovered", try await capture.image())) }
    helper.apply(original, resize: false)
    let clean = try await capture.image()
    for (label, image) in checks { capture.report(label, image, against: clean) }
    let error = helper.frame().frameError(to: original)
    print("restore_error_pt=\(error)")
    guard error <= 1 else { fail("Restoration failed.") }
  }
}
