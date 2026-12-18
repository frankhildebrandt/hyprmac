import AppKit
import HyprBrowserKit

@MainActor final class BrowserMenu: NSObject {
  private let send: ([String]) -> Void
  private let menu = NSMenu()
  private let windows = NSMenu(title: "Fenster")
  private var names: [String] = []

  init(send: @escaping ([String]) -> Void) { self.send = send }

  func install() {
    let app = section("HyprBrowser")
    add(app, "Konfiguration neu laden", ["browser.config.reload"])
    app.addItem(.separator())
    add(app, "HyprBrowser beenden", ["browser.quit"])

    let file = section("Ablage")
    add(file, "Neues Fenster", ["browser.window.new"])
    add(file, "Neuer Tab", ["browser.location.show", "current", "new"])
    add(file, "Adresse oder Suche", ["browser.location.show", "current", "current"])
    file.addItem(.separator())
    add(file, "Tab schließen", ["browser.tab.close", "current", "current"])
    add(file, "Fenster schließen", ["browser.window.close", "current"])

    let edit = section("Bearbeiten")
    for (title, verb) in [
      ("Widerrufen", "undo"), ("Wiederholen", "redo"), ("Ausschneiden", "cut"),
      ("Kopieren", "copy"), ("Einsetzen", "paste"), ("Alles auswählen", "select_all"),
    ] {
      add(edit, title, ["browser.edit", "current", verb])
    }

    let view = section("Ansicht")
    for mode in BrowserMode.allCases {
      add(view, mode.label, ["browser.window.mode", "current", mode.rawValue])
    }
    add(view, "Lua-Vorgabe übernehmen", ["browser.window.mode", "current", "configured"])
    view.addItem(.separator())
    add(view, "Nächster Tab", ["browser.tab.next", "current"])
    add(view, "Vorheriger Tab", ["browser.tab.previous", "current"])
    add(view, "Neu laden", ["browser.reload", "current"])

    let windowItem = NSMenuItem()
    menu.addItem(windowItem)
    windowItem.submenu = windows
    add(windows, "Neues Fenster", ["browser.window.new"])
    NSApp.mainMenu = menu
  }

  func update(_ session: BrowserSession, config: BrowserSettings) {
    let all = Set(config.windows.map(\.name) + session.windows.compactMap(\.name)).sorted()
    guard names != all else { return }
    names = all
    windows.removeAllItems()
    add(windows, "Neues Fenster", ["browser.window.new"])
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
