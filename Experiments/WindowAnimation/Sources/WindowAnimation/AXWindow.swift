import AppKit

/// Only addresses the single window of a freshly launched copy of this executable.
@MainActor
final class AXWindow {
  private let process: Process
  private let window: AXUIElement
  private let screenTop: CGFloat

  var processID: pid_t { process.processIdentifier }

  init(scenario: Scenario, screen: NSScreen) {
    guard AXIsProcessTrusted() else {
      fail("Accessibility access unavailable. Run without --ax for the AppKit baseline.")
    }
    guard scenario != .grid, scenario != .swap else { fail("--ax supports one window only.") }

    let child = Process()
    child.executableURL = Bundle.main.executableURL
    child.arguments = ["--fixture", scenario.rawValue]
    do {
      try child.run()
    } catch {
      fail("Could not start test window: \(error)")
    }
    process = child
    screenTop = screen.frame.maxY
    window = Self.findWindow(in: child)
    AXUIElementSetMessagingTimeout(window, 0.25)
  }

  private static func findWindow(in child: Process) -> AXUIElement {
    let app = AXUIElementCreateApplication(child.processIdentifier)
    AXUIElementSetMessagingTimeout(app, 0.25)
    let deadline = CACurrentMediaTime() + 3
    while child.isRunning && CACurrentMediaTime() < deadline {
      var value: CFTypeRef?
      let status = AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value)
      if status == .success, let windows = value as? [AXUIElement], windows.count == 1 {
        return windows[0]
      }
      Thread.sleep(forTimeInterval: 0.04)
    }
    fail("Could not locate the helper's test window.")
  }

  /// Resize keeps the top left fixed, so each sample needs just one AX write.
  func apply(_ frame: CGRect, resize: Bool) {
    let topLeft = CGPoint(x: frame.minX, y: screenTop - frame.maxY)
    let status = resize ? window.setSize(frame.size) : window.setPosition(topLeft)
    if status != .success { fail("AX write failed: \(status.rawValue)") }
  }

  func frame() -> CGRect {
    guard var frame = window.axFrame else { fail("Invalid AX geometry.") }
    frame.origin.y = screenTop - frame.maxY
    return frame
  }

  func stop() {
    if process.isRunning { process.terminate() }
  }
}
