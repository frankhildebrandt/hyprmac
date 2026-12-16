import AppKit

/// Probe cross-process parking with a disposable window, never a user's window.
@MainActor
enum ParkingExperiment {
  static func run() async {
    let screens = NSScreen.screens
    guard let primary = screens.first else { fail("No display available.") }
    let layout = ParkingLayout(displays: screens.map(\.frame))
    let frontmost = NSWorkspace.shared.frontmostApplication
    let helper = AXWindow(scenario: .move, screen: primary)
    let original = helper.frame()
    print("original=\(original)")
    var count = 0
    for (index, screen) in screens.enumerated() {
      print(
        "display=\(index + 1) frame=\(screen.frame) scale=\(screen.backingScaleFactor) max_hz=\(screen.maximumFramesPerSecond)"
      )
      for inset: CGFloat in [0, 0.5, 1] {
        let targets = layout.targets(for: original.size, on: index, inset: inset)
        print("inset_pt=\(inset) skipped=\(2 - targets.count)")
        for target in targets {
          guard layout.displays == NSScreen.screens.map(\.frame) else {
            helper.stop()
            fail("Display arrangement changed.")
          }
          let parked = await move(helper, to: target)
          let overlap = layout.overlaps(of: parked)
          let unchanged = frontmost == NSWorkspace.shared.frontmostApplication
          print(
            "target=\(target.origin) observed=\(parked) overlap_pt=\(overlap) frontmost_unchanged=\(unchanged)"
          )

          let restored = await move(helper, to: original)
          let error = restored.frameError(to: original)
          print("restore_error_pt=\(error)")
          guard error <= 1 else {
            helper.stop()
            fail("Could not restore the test window.")
          }
          count += 1
        }
      }
    }
    helper.stop()
    guard count > 0 else { fail("No accessible lower corners.") }
    print("Restored the test window after all \(count) probes.")
    exit(0)
  }

  private static func move(_ helper: AXWindow, to target: CGRect) async -> CGRect {
    helper.apply(target, resize: false)
    try? await Task.sleep(for: .milliseconds(150))
    return helper.frame()
  }
}
