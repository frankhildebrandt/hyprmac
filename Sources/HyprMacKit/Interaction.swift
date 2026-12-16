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

  func cancelMotion() {
    streams.previews.cancelAll()
    for (id, job) in jobs where !job.isCancelled {
      job.cancel()
      targets[id] = nil
    }
  }

  func rememberFocus() {
    guard let app = NSWorkspace.shared.frontmostApplication, testPID == nil else { return }
    let element = AXUIElementCreateApplication(app.processIdentifier)
    AXUIElementSetMessagingTimeout(element, 0.12)
    guard let reference = element.attribute(kAXFocusedWindowAttribute),
      CFGetTypeID(reference) == AXUIElementGetTypeID(),
      let window = native.values.first(where: { CFEqual($0.element, reference) }),
      !window.minimized, let workspace = desktop.owner(of: window.id),
      let display = desktop.visible.first(where: {
        $0.value == workspace && desktop.areas[$0.key] != nil
      })?.key
    else { return }
    desktop.active = display
    desktop.current.focus = window.id
  }
}
