import AppKit

/// Bind an explicitly selected on-screen ID to exactly one matching, movable AX window.
actor LiveWindow {
  let id: CGWindowID
  let original: CGRect
  private let element: AXUIElement

  init(id: CGWindowID, display: CGRect) {
    guard let info = Self.info(id), let bounds = Self.bounds(info),
      display.contains(bounds), let pid = info[kCGWindowOwnerPID as String] as? pid_t,
      info[kCGWindowLayer as String] as? Int == 0,
      info[kCGWindowIsOnscreen as String] as? Bool == true
    else { fail("Window \(id) must be visible and fully on the selected display.") }

    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.3)
    let windows = app.attribute(kAXWindowsAttribute) as? [AXUIElement] ?? []
    let matches = windows.filter { $0.axFrame == bounds }
    guard matches.count == 1, let window = matches.first,
      window.attribute(kAXSubroleAttribute) as? String == kAXStandardWindowSubrole,
      window.attribute(kAXMinimizedAttribute) as? Bool == false,
      window.attribute("AXFullScreen") as? Bool != true,
      [kAXPositionAttribute, kAXSizeAttribute].allSatisfy({ name in
        var writable = DarwinBoolean(false)
        return AXUIElementIsAttributeSettable(window, name as CFString, &writable) == .success
          && writable.boolValue
      })
    else { fail("Window \(id) is ambiguous or cannot be moved and resized.") }
    self.id = id
    original = bounds
    element = window
    AXUIElementSetMessagingTimeout(element, 0.75)
  }

  private static func info(_ id: CGWindowID) -> [String: Any]? {
    let list = CGWindowListCopyWindowInfo(.optionIncludingWindow, id) as? [[String: Any]]
    return list?.first
  }

  private static func bounds(_ info: [String: Any]) -> CGRect? {
    guard let bounds = info[kCGWindowBounds as String] as? NSDictionary else { return nil }
    return CGRect(dictionaryRepresentation: bounds)
  }

  nonisolated var observed: CGRect? {
    Self.info(id).flatMap(Self.bounds)
  }

  func apply(_ frame: CGRect, from previous: CGRect) -> AXError {
    if previous.size != frame.size {
      let status = element.setSize(frame.size)
      if status != .success { return status }
    }
    if previous.origin != frame.origin { return element.setPosition(frame.origin) }
    return .success
  }

  func restore() {
    _ = element.setSize(original.size)
    _ = element.setPosition(original.origin)
    _ = element.setSize(original.size)
  }
}
