import AppKit

/// The AX reference is immutable. One writer per window serializes its AX mutations.
struct NativeWindow: @unchecked Sendable {
  let element: AXUIElement
  let pid: pid_t
  let id: String
  let bundle: String
  let title: String
  var frame: CGRect
  var minimized: Bool

  static func list(_ pid: pid_t, bundle: String, launch: Int) -> [NativeWindow]? {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.2)
    guard let elements = app.attribute(kAXWindowsAttribute) as? [AXUIElement] else { return nil }
    var result: [NativeWindow] = []
    for element in elements {
      AXUIElementSetMessagingTimeout(element, 0.2)
      guard let role = element.attribute(kAXSubroleAttribute) as? String else { return nil }
      guard role == kAXStandardWindowSubrole, element.attribute("AXFullScreen") as? Bool != true
      else { continue }
      guard let number = element.number, let frame = element.axFrame,
        let minimized = element.attribute(kAXMinimizedAttribute) as? Bool
      else { return nil }
      guard
        minimized || (element.writable(kAXSizeAttribute) && element.writable(kAXPositionAttribute))
      else { continue }
      let title = element.attribute(kAXTitleAttribute) as? String ?? ""
      result.append(
        NativeWindow(
          element: element, pid: pid, id: "\(pid)-\(launch)-\(number)",
          bundle: bundle, title: title, frame: frame, minimized: minimized))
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

  func move(to target: CGRect, animation: Animation) async -> CGRect? {
    guard var actual = element.axFrame else { return nil }
    let from = actual
    let duration = Double(animation.duration(from, target)) / 1000
    let start = CACurrentMediaTime()
    while !Task.isCancelled {
      let progress = duration == 0 ? 1 : (CACurrentMediaTime() - start) / duration
      let frame = animation.frame(from, target, progress: progress)
      if actual.origin != frame.origin { _ = element.setPosition(frame.origin) }
      if actual.size != frame.size { _ = element.setSize(frame.size) }
      if progress >= 1 { break }
      actual = frame
      try? await Task.sleep(for: .milliseconds(15))
    }
    guard !Task.isCancelled else { return nil }
    var result = element.axFrame
    if result?.matches(target) != true {
      _ = element.setSize(target.size)
      _ = element.setPosition(target.origin)
      result = element.axFrame
    }
    return result
  }
}
