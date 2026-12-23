import AppKit

/// Draws the menu bar. Each menu reads the stage again when it opens. Key equivalents belong to Lua.
@MainActor final class AvatarMenu: NSObject, NSMenuDelegate {
  private let sections: () -> [MenuSection]
  private let send: ([String]) -> Void

  init(sections: @escaping () -> [MenuSection], send: @escaping ([String]) -> Void) {
    (self.sections, self.send) = (sections, send)
  }

  /// The menu bar with its titles in the current language.
  func bar() -> NSMenu {
    let bar = NSMenu()
    for section in sections() {
      let menu = NSMenu(title: section.title)
      menu.autoenablesItems = false
      menu.delegate = self
      let item = NSMenuItem()
      item.submenu = menu
      bar.addItem(item)
    }
    return bar
  }

  func menuNeedsUpdate(_ menu: NSMenu) {
    menu.removeAllItems()
    sections().first { $0.title == menu.title }?.entries.map(item).forEach(menu.addItem)
  }

  private func item(_ entry: MenuSection.Entry) -> NSMenuItem {
    switch entry {
    case .separator: .separator()
    case .action(let action): item(action)
    case .choice(let title, let actions): submenu(title, actions)
    }
  }

  private func submenu(_ title: String, _ actions: [StageAction]) -> NSMenuItem {
    let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
    let menu = NSMenu(title: title)
    menu.autoenablesItems = false
    actions.map(self.item).forEach(menu.addItem)
    item.submenu = menu
    item.isEnabled = !actions.isEmpty
    return item
  }

  private func item(_ action: StageAction) -> NSMenuItem {
    let item = NSMenuItem(title: action.title, action: #selector(choose), keyEquivalent: "")
    item.target = self
    item.representedObject = action
    item.state = action.isOn ? .on : .off
    item.isEnabled = action.isEnabled
    return item
  }

  @objc private func choose(_ item: NSMenuItem) {
    if let command = (item.representedObject as? StageAction)?.command() { send(command) }
  }
}
