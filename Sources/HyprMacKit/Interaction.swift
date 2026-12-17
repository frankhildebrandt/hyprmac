import AppKit

extension Host {
  func window(at point: CGPoint) -> String? {
    guard
      let list = CGWindowListCopyWindowInfo(
        [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
    else { return nil }
    for info in list {
      guard let bounds = info[kCGWindowBounds as String] as? NSDictionary,
        let frame = CGRect(dictionaryRepresentation: bounds), frame.contains(point),
        let number = info[kCGWindowNumber as String] as? UInt32
      else { continue }
      return MouseFocus.target(in: native.keys, front: number) {
        MouseFocus.windowNumber(at: point)
      }
    }
    return nil
  }

  func observeMovement(_ window: NativeWindow, target: CGRect) -> Bool {
    let id = window.id
    guard !feedback.movedDirectly(id), !window.minimized, !owned.contains(id),
      let previous = native[id],
      !previous.minimized, let source = desktop.owner(of: id)
    else { return false }
    let drag = events.drag.flatMap { $0.id == id ? $0 : nil }
    guard !previous.frame.matches(window.frame) else {
      if drag != nil && !target.matches(window.frame) { targets[id] = nil }
      return false
    }
    let move = drag ?? WindowDrag(id: id, start: previous.frame)
    if move.isResize(window.frame, target: target) {
      defer { targets[id] = nil }
      do {
        try desktop.resize(id, to: window.frame, frames: targets)
        history.record("window.resize", arguments: [id])
        return true
      } catch {
        return false
      }
    }
    if let point = move.dropPoint(after: window.frame, target: target) {
      defer { targets[id] = nil }
      do {
        try desktop.drop(id, at: point, frames: targets, observedFrame: window.frame)
        history.record("window.drop", arguments: [id])
        return true
      } catch {
        return false
      }
    }
    if desktop.spaces[source]?.floating[id] != nil {
      desktop.spaces[source]?.floating[id] = window.frame
    }
    return false
  }

  func interruptMotion(_ id: String) {
    streams.previews.cancel(id)
    jobs.removeValue(forKey: id)?.cancel()
  }

  var mouseDown: Bool {
    testPID == nil ? NSEvent.pressedMouseButtons & 1 != 0 : feedback.grabbed != nil
  }

  func rememberFocus() {
    guard let app = NSWorkspace.shared.frontmostApplication, testPID == nil else { return }
    let element = AXUIElementCreateApplication(app.processIdentifier)
    AXUIElementSetMessagingTimeout(element, 0.12)
    guard let reference = element.attribute(kAXFocusedWindowAttribute),
      CFGetTypeID(reference) == AXUIElementGetTypeID(),
      let window = native.values.first(where: { CFEqual($0.element, reference) }),
      !window.minimized, !suspended.contains(window.id),
      let workspace = desktop.owner(of: window.id),
      let display = desktop.visible.first(where: {
        $0.value == workspace && desktop.areas[$0.key] != nil
      })?.key
    else { return }
    desktop.active = display
    desktop.current.focus = window.id
  }
}
