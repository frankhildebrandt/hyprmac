import AppKit
import SwiftUI

/// The visual effect samples the desktop behind this panel without capturing screen contents.
@MainActor final class OverlayPanel: NSPanel {
  private let material = NSVisualEffectView()
  private weak var content: NSView?
  override var canBecomeKey: Bool { false }
  override var canBecomeMain: Bool { false }

  init() {
    super.init(
      contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
      backing: .buffered, defer: true)
    backgroundColor = .clear
    isOpaque = false
    hasShadow = true
    level = .statusBar
    hidesOnDeactivate = false
    isReleasedWhenClosed = false
    collectionBehavior = [.canJoinAllSpaces, .transient, .fullScreenAuxiliary, .ignoresCycle]
    animationBehavior = .none
    material.blendingMode = .behindWindow
    material.material = .popover
    material.state = .active
    material.wantsLayer = true
    material.layer?.cornerCurve = .continuous
    material.layer?.masksToBounds = true
    contentView = material
  }

  func hide() {
    orderOut(nil)
    content?.removeFromSuperview()
  }

  func show<Content: View>(
    _ view: Content, at rect: CGRect, radius: CGFloat, interactive: Bool = false
  ) {
    ignoresMouseEvents = !interactive
    material.layer?.cornerRadius = radius
    setFrame(rect, display: false)
    if let hosting = content as? NSHostingView<Content> {
      hosting.rootView = view
    } else {
      content?.removeFromSuperview()
      let hosting = NSHostingView(rootView: view)
      hosting.sizingOptions = []
      hosting.autoresizingMask = [.width, .height]
      hosting.frame = material.bounds
      material.addSubview(hosting)
      content = hosting
    }
    invalidateShadow()
    guard !isVisible else { return }
    let animate = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    alphaValue = animate ? 0 : 1
    orderFrontRegardless()
    if animate {
      NSAnimationContext.runAnimationGroup { context in
        context.duration = 0.14
        animator().alphaValue = 1
      }
    }
  }

  func fit(height: CGFloat) {
    guard isVisible, frame.height != height else { return }
    let rect = CGRect(x: frame.minX, y: frame.maxY - height, width: frame.width, height: height)
    setFrame(rect, display: true)
    invalidateShadow()
  }
}
