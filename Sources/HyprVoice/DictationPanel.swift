import AppKit
import HyprConfig
import HyprIPC
import SwiftUI

@MainActor final class DictationPanel: NSPanel {
  override var canBecomeKey: Bool { false }
  override var canBecomeMain: Bool { false }

  init() {
    super.init(
      contentRect: CGRect(origin: .zero, size: VoiceHUD.size),
      styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
    backgroundColor = .clear
    isOpaque = false
    hasShadow = true
    level = .statusBar
    hidesOnDeactivate = false
    isReleasedWhenClosed = false
    collectionBehavior = [.canJoinAllSpaces, .transient, .fullScreenAuxiliary, .ignoresCycle]
    animationBehavior = .none
  }

  func show(_ state: VoiceState, text: AppText, send: @escaping (VoiceCommand) -> Void) {
    guard state.visible, let primary = NSScreen.screens.first else {
      orderOut(nil)
      contentView = nil
      return
    }
    let anchor = state.target?.anchor.map {
      OverlayPlacement.appKitRect($0, primaryHeight: primary.frame.height)
    }
    let screen =
      anchor.flatMap { rect in
        NSScreen.screens.first { $0.frame.contains(CGPoint(x: rect.midX, y: rect.midY)) }
      } ?? NSScreen.main ?? primary
    let frame = OverlayPlacement.frame(
      for: anchor, available: screen.visibleFrame, size: VoiceHUD.size)
    let view = VoiceHUD(state: state, text: text, send: send)
    if let hosting = contentView as? NSHostingView<VoiceHUD> {
      hosting.rootView = view
    } else {
      let hosting = NSHostingView(rootView: view)
      hosting.sizingOptions = []
      contentView = hosting
    }
    setFrame(frame, display: true)
    guard !isVisible else { return }
    let animate = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    alphaValue = animate ? 0 : 1
    orderFrontRegardless()
    if animate {
      NSAnimationContext.runAnimationGroup { context in
        context.duration = 0.16
        animator().alphaValue = 1
      }
    }
  }
}
