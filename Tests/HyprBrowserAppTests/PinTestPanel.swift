#if DEBUG
  import AppKit
  import Testing
  import WebKit

  /// Never become key, even if a web view requests focus for a control.
  @MainActor final class PinTestPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    enum Input { case primary, middle, enter }

    func sendInput(to view: WKWebView, input: Input) throws {
      try #require(view.window === self && !isKeyWindow)
      switch input {
      case .enter: try pressReturn(in: view)
      case .primary, .middle: try click(view, middle: input == .middle)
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
    private func click(_ view: WKWebView, middle: Bool) throws {
      let center = NSPoint(x: view.bounds.midX, y: view.bounds.midY)
      let target = try #require(view.hitTest(center))
      try #require(target === view || target.isDescendant(of: view))
      let location = view.convert(center, to: nil)
      let types: [NSEvent.EventType] =
        middle ? [.otherMouseDown, .otherMouseUp] : [.leftMouseDown, .leftMouseUp]
      for (index, type) in types.enumerated() {
        let event = try #require(
          NSEvent.mouseEvent(
            with: type, location: location, modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: windowNumber,
            context: nil, eventNumber: 1, clickCount: 1, pressure: index == 0 ? 1 : 0))
        if middle {
          try sendMiddleButton(event, to: target)
        } else if type == .leftMouseDown {
          target.mouseDown(with: event)
        } else {
          target.mouseUp(with: event)
        }
      }
    }

    /// AppKit's event factory leaves the button number at zero even for otherMouseDown.
    private func sendMiddleButton(_ event: NSEvent, to target: NSView) throws {
      let value = try #require(event.cgEvent)
      value.setIntegerValueField(.mouseEventButtonNumber, value: 2)
      let middle = try #require(NSEvent(cgEvent: value))
      try #require(middle.buttonNumber == 2 && target.window === self)
      if event.type == .otherMouseDown {
        target.otherMouseDown(with: middle)
      } else {
        target.otherMouseUp(with: middle)
      }
    }
  }
#endif
