#if DEBUG
  import AppKit
  import Testing
  import WebKit

  /// Never become key, even if a web view requests focus for a control.
  @MainActor final class PinTestPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func sendInput(to view: WKWebView, enter: Bool) throws {
      try #require(view.window === self && !isKeyWindow)
      if enter {
        try pressReturn(in: view)
      } else {
        try click(view)
      }
    }

    /// The page focuses its own anchor. No first responder or app activation is requested.
    private func pressReturn(in view: WKWebView) throws {
      for type in [NSEvent.EventType.keyDown, .keyUp] {
        let event = try #require(
          NSEvent.keyEvent(
            with: type, location: .zero, modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: windowNumber,
            context: nil, characters: "\r", charactersIgnoringModifiers: "\r",
            isARepeat: false, keyCode: 36))
        if type == .keyDown {
          view.keyDown(with: event)
        } else {
          view.keyUp(with: event)
        }
      }
    }

    /// Send only to this web view's hit target. Never post events to the system or app queue.
    private func click(_ view: WKWebView) throws {
      let center = NSPoint(x: view.bounds.midX, y: view.bounds.midY)
      let target = try #require(view.hitTest(center))
      try #require(target === view || target.isDescendant(of: view))
      let location = view.convert(center, to: nil)
      for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
        let event = try #require(
          NSEvent.mouseEvent(
            with: type, location: location, modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: windowNumber,
            context: nil, eventNumber: 1, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0))
        if type == .leftMouseDown {
          target.mouseDown(with: event)
        } else {
          target.mouseUp(with: event)
        }
      }
    }
  }
#endif
