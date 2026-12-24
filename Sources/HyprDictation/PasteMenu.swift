import AppKit

extension Paste {
  package static func intoEditor(
    _ text: String, on board: NSPasteboard, original: Focus, current: @escaping () -> Focus?,
    press: (() -> AXError)?, shortcut: () -> Bool
  ) async -> Bool {
    guard !Task.isCancelled, original.matches(current()) else { return false }
    return await deliver(
      text, on: board,
      confirm: {
        original.confirmsPaste(text, in: current())
      },
      send: {
        guard !Task.isCancelled, original.matches(current()) else { return false }
        if let press {
          let result = press()
          return result == .success || result == .cannotComplete
        }
        return shortcut()
      })
  }

  /// AX uses Command by default. Any additional bit changes the shortcut.
  package static func isPasteItem(
    key: String?, modifiers: @autoclosure () -> Int?, enabled: @autoclosure () -> Bool
  ) -> Bool {
    (key == "v" || key == "V") && modifiers() == 0 && enabled()
  }

  /// Invoke the app's own paste command without opening its menus or posting global keystrokes.
  static func menuAction(in pid: pid_t) -> (() -> AXError)? {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.25)
    guard let bar = app.element(kAXMenuBarAttribute) else { return nil }
    let end = ContinuousClock.now + .milliseconds(200)
    for root in bar.items.prefix(16) {
      guard let menu = root.items.first else { continue }
      for item in menu.items.prefix(64) {
        guard ContinuousClock.now < end else { return nil }
        guard
          isPasteItem(
            key: item.attribute(kAXMenuItemCmdCharAttribute) as? String,
            modifiers: item.attribute(kAXMenuItemCmdModifiersAttribute) as? Int,
            enabled: item.attribute(kAXEnabledAttribute) as? Bool == true),
          item.attribute(kAXRoleAttribute) as? String == kAXMenuItemRole
        else { continue }
        return { AXUIElementPerformAction(item, kAXPressAction as CFString) }
      }
    }
    return nil
  }
}

extension AXUIElement {
  fileprivate var items: [AXUIElement] {
    attribute(kAXChildrenAttribute) as? [AXUIElement] ?? []
  }
}
