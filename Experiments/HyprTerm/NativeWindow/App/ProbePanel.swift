import AppKit
import QuartzCore

enum ProbeError: Error { case notVisible, missingTimestamp }

@MainActor final class ProbePanel: NSPanel {
  private var activated = false

  @objc func didActivate(_ notification: Notification) { activated = true }

  private var onScreen: Bool {
    isVisible && isOnActiveSpace && screen != nil && occlusionState.contains(.visible)
  }

  /// WindowServer can report visibility asynchronously after ordering an inactive panel.
  func show() async throws {
    orderFrontRegardless()
    CATransaction.flush()
    let deadline = ContinuousClock.now + .milliseconds(500)
    while !onScreen && ContinuousClock.now < deadline {
      try await Task.sleep(for: .milliseconds(16))
    }
    try checkFocus()
    reportVisibility()
  }

  func check(_ expected: Viewport) throws -> Bool {
    try checkFocus()
    guard (contentView as? TerminalView)?.viewport == expected else {
      throw WindowError.invalidSize
    }
    reportVisibility()
    return onScreen
  }

  func checkFocus() throws {
    guard !activated, !NSApp.isActive, !isKeyWindow else { throw WindowError.activated }
  }

  private func reportVisibility() {
    trace(
      "ordered=\(isVisible) screen=\(screen != nil) activeSpace=\(isOnActiveSpace) "
        + "exposed=\(occlusionState.contains(.visible)) metal=\(contentView?.layer is CAMetalLayer)"
    )
  }

  override var canBecomeKey: Bool { false }
  override var canBecomeMain: Bool { false }
}
