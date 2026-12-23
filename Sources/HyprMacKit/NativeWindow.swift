import AppKit

/// The AX reference is immutable. One writer per window serializes its AX mutations.
struct NativeWindow: @unchecked Sendable {
  let element: AXUIElement
  let pid: pid_t
  let number: CGWindowID
  let id: String
  let bundle: String
  let title: String
  var frame: CGRect
  var minimized: Bool

  static func list(_ app: AXUIElement, pid: pid_t, bundle: String, launch: Int) -> [NativeWindow]? {
    guard let elements = app.attribute(kAXWindowsAttribute) as? [AXUIElement] else { return nil }
    var result: [NativeWindow] = []
    for element in elements {
      AXUIElementSetMessagingTimeout(element, 0.2)
      guard let role = element.attribute(kAXSubroleAttribute) as? String else { return nil }
      guard role == kAXStandardWindowSubrole, element.attribute("AXFullScreen") as? Bool != true
      else { continue }
      guard
        let window = NativeWindow(reading: element, pid: pid, bundle: bundle, launch: launch)
      else { return nil }
      guard
        window.minimized
          || (element.writable(kAXSizeAttribute) && element.writable(kAXPositionAttribute))
      else { continue }
      result.append(window)
    }
    return result
  }

  /// During a Dock transition a live window may disappear from AXWindows briefly.
  func stillPresent() -> NativeWindow? {
    guard let frame = element.axFrame,
      let minimized = element.attribute(kAXMinimizedAttribute) as? Bool,
      element.attribute("AXFullScreen") as? Bool != true
    else { return nil }
    var window = self
    window.frame = frame
    window.minimized = minimized
    return window
  }

  func setMinimized(_ flag: Bool) -> Bool {
    let result = AXUIElementSetAttributeValue(
      element, kAXMinimizedAttribute as CFString, flag as CFBoolean)
    return result == .success
  }

  func awaitVisibility(minimized: Bool) async -> Bool {
    for _ in 0..<24 {
      if element.attribute(kAXMinimizedAttribute) as? Bool == minimized { return true }
      try? await Task.sleep(for: .milliseconds(50))
    }
    return false
  }

  @MainActor func raise() {
    _ = NSRunningApplication(processIdentifier: pid)?.activate()
    AXUIElementPerformAction(element, kAXRaiseAction as CFString)
    AXUIElementSetAttributeValue(element, kAXMainAttribute as CFString, kCFBooleanTrue)
  }
}

extension NativeWindow {
  /// Read a window once. Without an ID or a frame there is nothing to switch to.
  init?(reading element: AXUIElement, pid: pid_t, bundle: String, launch: Int) {
    guard let number = element.number, let frame = element.axFrame,
      let minimized = element.attribute(kAXMinimizedAttribute) as? Bool
    else { return nil }
    self.init(
      element: element, pid: pid, number: number, id: "\(pid)-\(launch)-\(number)", bundle: bundle,
      title: element.attribute(kAXTitleAttribute) as? String ?? "", frame: frame,
      minimized: minimized)
  }
}
