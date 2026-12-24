import AppKit
import HyprWindowing
import SwiftUI

/// Takes the keyboard without activating HyprMac, so closing it returns to the previous window.
final class LauncherPanel: NSPanel {
  private let onResign: () -> Void

  init(_ content: some View, onResign: @escaping () -> Void) {
    self.onResign = onResign
    super.init(
      contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
      defer: false)
    isReleasedWhenClosed = false
    isRestorable = false
    isOpaque = false
    hasShadow = false
    backgroundColor = .clear
    level = .modalPanel
    hidesOnDeactivate = false
    collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .transient]
    let view = NSHostingView(rootView: content)
    view.sizingOptions = []
    contentView = view
  }

  override var canBecomeKey: Bool { true }

  func present() {
    guard let screen = NSScreen.main else { return }
    let area = screen.visibleFrame
    let size = CGSize(width: min(area.width, 668), height: min(area.height * 0.7, 560))
    setFrame(
      CGRect(
        x: area.midX - size.width / 2, y: area.maxY - area.height * 0.15 - size.height,
        width: size.width, height: size.height), display: false)
    makeKeyAndOrderFront(nil)
  }

  override func resignKey() {
    super.resignKey()
    onResign()
  }

  /// HyprMac has no Edit menu that would handle these keys.
  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    if let action = event.editingAction,
      NSApp.sendAction(action, to: firstResponder, from: self)
    {
      return true
    }
    return super.performKeyEquivalent(with: event)
  }
}
