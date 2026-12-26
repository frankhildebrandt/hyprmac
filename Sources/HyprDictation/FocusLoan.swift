import AppKit

/// A paste needs the keyboard focus. Borrow it for the original field and return it afterwards.
@MainActor package struct FocusLoan {
  private static let pause = 0.6
  private let original: Focus
  private let current: () -> Focus?
  private let previous: @MainActor () -> Focus?
  private let idle: () -> Double
  private let raise: @MainActor (Focus) -> Void

  /// `current` reports the focus only while the original app is in front.
  /// `idle` counts the seconds since the last key press.
  package init(
    original: Focus, current: @escaping () -> Focus?,
    previous: @escaping @MainActor () -> Focus? = Self.frontmost,
    idle: @escaping () -> Double = Self.secondsSinceTyping,
    raise: @escaping @MainActor (Focus) -> Void = { $0.raise() }
  ) {
    self.original = original
    self.current = current
    self.previous = previous
    self.idle = idle
    self.raise = raise
  }

  package func paste(
    diagnostics: FieldDiagnostics? = nil, _ deliver: () async -> Bool
  ) async -> Bool {
    if original.matches(current()) { return await deliver() }
    guard await typingPaused() else {
      if !Task.isCancelled { diagnostics?.report.issue = .typing }
      return false
    }
    let last = previous()
    raise(original)
    defer { if current() != nil, let last { raise(last) } }
    guard await focused() else {
      if !Task.isCancelled { diagnostics?.report.issue = .focusNotRestored }
      return false
    }
    diagnostics?.report.focus = .restored
    return await deliver()
  }

  /// Key presses must not land in the original field during the loan.
  private func typingPaused() async -> Bool {
    for _ in 0..<12 where idle() < Self.pause {
      try? await Task.sleep(for: .milliseconds(100))
    }
    return idle() >= Self.pause && !Task.isCancelled
  }

  private func focused() async -> Bool {
    for delay in [0, 40, 80, 120, 180] {
      try? await Task.sleep(for: .milliseconds(delay))
      if Task.isCancelled { return false }
      if original.matches(current()) { return true }
    }
    return false
  }

  package nonisolated static func secondsSinceTyping() -> Double {
    CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
  }

  package static func frontmost() -> Focus? { Target.current(forContext: true)?.focus }
}

extension Focus {
  /// An app that already restored its own field keeps the caret, so focus the field only if needed.
  @MainActor func raise() {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.25)
    AXUIElementSetAttributeValue(app, kAXFrontmostAttribute as CFString, kCFBooleanTrue)
    if let window {
      AXUIElementPerformAction(window, kAXRaiseAction as CFString)
      AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, kCFBooleanTrue)
    }
    guard let field, app.element(kAXFocusedUIElementAttribute) != field else { return }
    AXUIElementSetAttributeValue(field, kAXFocusedAttribute as CFString, kCFBooleanTrue)
  }
}
