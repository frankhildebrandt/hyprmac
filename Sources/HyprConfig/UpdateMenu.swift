import AppKit
import HyprIPC

extension AppUpdates {
  package func addItems(to menu: NSMenu, text: (String) -> String) {
    guard available else { return }
    menu.addItem(UpdateItem(text("Check for Updates…"), self, daily: false))
    menu.addItem(UpdateItem(text("Check Daily for Updates"), self, daily: true))
  }
}

@MainActor private final class UpdateItem: NSMenuItem, NSMenuItemValidation {
  private let updates: AppUpdates
  private let daily: Bool

  init(_ title: String, _ updates: AppUpdates, daily: Bool) {
    self.updates = updates
    self.daily = daily
    super.init(title: title, action: #selector(selectItem), keyEquivalent: "")
    target = self
    isEnabled = validateMenuItem(self)
  }

  @available(*, unavailable)
  required init(coder: NSCoder) { fatalError() }

  @objc private func selectItem() {
    _ = try? updates.perform(daily ? .automatic(!updates.automatic) : .check)
    isEnabled = validateMenuItem(self)
  }

  func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
    if !daily { return updates.canCheck }
    state = updates.automatic ? .on : .off
    return true
  }
}
