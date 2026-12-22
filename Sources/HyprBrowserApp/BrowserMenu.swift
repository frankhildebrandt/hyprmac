import AppKit
import HyprBrowserKit
import HyprConfig
import HyprIPC

@MainActor final class BrowserMenu: NSObject {
  private let send: ([String]) -> Void
  private var menu = NSMenu()
  private var windows = NSMenu()
  private var language: AppLanguage?
  private var text: AppText { AppText(language) }
  private var names: [String] = []

  init(send: @escaping ([String]) -> Void) { self.send = send }

  private func install() {
    menu = NSMenu()
    windows = NSMenu(title: text("Window"))
    let app = section("HyprBrowser")
    add(app, text("Reload Configuration"), ["browser.config.reload"])
    AppUpdates.shared.addItems(to: app, text: text.callAsFunction)
    app.addItem(.separator())
    add(app, text("Quit HyprBrowser"), ["browser.quit"])

    let file = section(text("File"))
    add(file, text("New Window"), ["browser.window.new"])
    add(file, text("New Tab"), ["browser.location.show", "current", "new"])
    add(file, text("Address or Search"), ["browser.location.show", "current", "current"])
    file.addItem(.separator())
    add(file, text("Close Tab"), ["browser.tab.close", "current", "current"])
    add(file, text("Close Window"), ["browser.window.close", "current"])

    let edit = section(text("Edit"))
    for (title, verb) in [
      (text("Undo"), "undo"), (text("Redo"), "redo"), (text("Cut"), "cut"),
      (text("Copy"), "copy"), (text("Paste"), "paste"), (text("Select All"), "select_all"),
    ] {
      add(edit, title, ["browser.edit", "current", verb])
    }

    let view = section(text("View"))
    for mode in BrowserMode.allCases {
      add(view, mode.label(text), ["browser.window.mode", "current", mode.rawValue])
    }
    add(view, text("Use Lua Settings"), ["browser.window.mode", "current", "configured"])
    view.addItem(.separator())
    add(view, text("Next Tab"), ["browser.tab.next", "current"])
    add(view, text("Previous Tab"), ["browser.tab.previous", "current"])
    add(view, text("Reload"), ["browser.reload", "current"])

    let windowItem = NSMenuItem()
    menu.addItem(windowItem)
    windowItem.submenu = windows
    NSApp.mainMenu = menu
  }

  func update(_ session: BrowserSession, config: BrowserSettings) {
    let all = Set(config.windows.map(\.name) + session.windows.compactMap(\.name)).sorted()
    if menu.items.isEmpty || language != config.language {
      language = config.language
      install()
    } else if names == all {
      return
    }
    names = all
    windows.removeAllItems()
    add(windows, text("New Window"), ["browser.window.new"])
    if !all.isEmpty { windows.addItem(.separator()) }
    for name in all { add(windows, name, ["browser.window.activate", name]) }
  }

  private func section(_ title: String) -> NSMenu {
    let section = NSMenu(title: title)
    let item = NSMenuItem()
    item.submenu = section
    menu.addItem(item)
    return section
  }

  private func add(_ menu: NSMenu, _ title: String, _ args: [String]) {
    let item = NSMenuItem(title: title, action: #selector(invoke(_:)), keyEquivalent: "")
    item.target = self
    item.representedObject = args
    menu.addItem(item)
  }

  @objc private func invoke(_ item: NSMenuItem) {
    if let args = item.representedObject as? [String] { send(args) }
  }
}
