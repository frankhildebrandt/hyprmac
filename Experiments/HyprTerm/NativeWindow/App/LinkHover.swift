import AppKit
import TerminalWindow

/// Only hit-test while Command is held. A late reply must not affect another window.
@MainActor final class LinkHover: NSResponder {
  private weak var view: TerminalInputView?
  private var lookup: Task<Void, Never>?

  init(_ view: TerminalInputView) {
    self.view = view
    super.init()
    view.addTrackingArea(
      NSTrackingArea(
        rect: .zero,
        options: [.inVisibleRect, .activeInKeyWindow, .mouseEnteredAndExited, .mouseMoved],
        owner: self))
  }

  required init?(coder: NSCoder) { nil }

  override func mouseMoved(with event: NSEvent) { update(event) }
  override func mouseEntered(with event: NSEvent) { update(event) }
  override func mouseExited(with event: NSEvent) { lookup?.cancel() }

  func update(_ event: NSEvent) {
    lookup?.cancel()
    guard let view, view.window?.firstResponder === view,
      view.visibleRect.contains(view.convert(event.locationInWindow, from: nil))
    else { return }
    guard event.modifierFlags.contains(.command) else {
      NSCursor.iBeam.set()
      return
    }
    lookup = Task { [weak view] in
      guard let view else { return }
      let link = await view.linkHint(for: event)
      guard !Task.isCancelled, view.window?.isKeyWindow == true,
        view.window?.firstResponder === view
      else { return }
      (link == nil ? NSCursor.iBeam : .pointingHand).set()
    }
  }
}
