import AppKit

enum MouseFocus {
  static func target(
    in ids: some Collection<String>, front: CGWindowID, hitTest: () -> CGWindowID?
  ) -> String? {
    func managed(_ number: CGWindowID) -> String? {
      let suffix = "-" + String(number)
      return ids.first { $0.hasSuffix(suffix) }
    }
    return managed(front) ?? hitTest().flatMap(managed)
  }

  /// A display-sized Dock layer can cover an entire screen without taking pointer events.
  static func windowNumber(at point: CGPoint) -> CGWindowID? {
    let system = AXUIElementCreateSystemWide()
    AXUIElementSetMessagingTimeout(system, 0.06)
    var hit: AXUIElement?
    guard
      AXUIElementCopyElementAtPosition(system, Float(point.x), Float(point.y), &hit) == .success,
      let hit
    else { return nil }
    AXUIElementSetMessagingTimeout(hit, 0.06)
    guard let value = hit.attribute(kAXWindowAttribute),
      CFGetTypeID(value) == AXUIElementGetTypeID()
    else { return nil }
    return (value as! AXUIElement).number
  }
}
