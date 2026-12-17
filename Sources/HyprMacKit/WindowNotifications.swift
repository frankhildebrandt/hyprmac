import ApplicationServices

struct WindowNotifications {
  private var attempts = 4
  private var pending = [
    kAXApplicationHiddenNotification, kAXApplicationShownNotification,
    kAXWindowCreatedNotification, kAXUIElementDestroyedNotification,
    kAXFocusedWindowChangedNotification, kAXWindowMiniaturizedNotification,
    kAXWindowDeminiaturizedNotification, kAXWindowMovedNotification, kAXWindowResizedNotification,
  ]

  /// Retry only registrations that failed while an application was starting.
  mutating func register(_ add: (String) -> AXError) -> Bool {
    guard attempts > 0 else { return false }
    attempts -= 1
    pending = pending.filter { add($0) == .cannotComplete }
    return !pending.isEmpty && attempts > 0
  }
}
