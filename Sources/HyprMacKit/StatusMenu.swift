import AppKit

extension Host: NSMenuDelegate {
  func installMenu() {
    let menu = NSMenu()
    menu.delegate = self
    item.menu = menu
    updateIcon()
  }

  func updateIcon() {
    let label = enabled ? "HyprMac · " + desktop.name : "HyprMac · pausiert"
    let symbol = enabled ? "rectangle.split.2x1" : "pause.rectangle"
    item.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
    item.button?.imagePosition = .imageLeading
    item.button?.title = enabled ? " " + String(desktop.name.prefix(12)) : ""
    item.button?.toolTip = label
  }

  public func menuNeedsUpdate(_ menu: NSMenu) {
    menu.removeAllItems()
    let trusted = AXIsProcessTrusted()
    menu.addItem(
      withTitle: enabled ? "HyprMac · " + desktop.name : "HyprMac · pausiert", action: nil,
      keyEquivalent: "")
    if !trusted {
      menu.addItem(withTitle: "Zugriff auf Bedienungshilfen fehlt", action: nil, keyEquivalent: "")
    }
    if LoginItem.status == "requiresApproval" {
      menu.addItem(
        withTitle: "Anmeldeobjekt in den Systemeinstellungen erlauben", action: nil,
        keyEquivalent: "")
    }
    for message in [configError, spaceError ?? failure ?? ""] where !message.isEmpty {
      let warning = menu.addItem(
        withTitle: String(message.prefix(72)), action: nil, keyEquivalent: "")
      warning.toolTip = message
    }
    var group = ""
    for entry in MenuActions.entries(
      desktop: desktop, enabled: enabled, trusted: trusted,
      needsScreenAccess: streams.needsScreenAccess, loginEnabled: LoginItem.registered,
      excluding: excluded
    ) {
      let domain = String(entry.args[0].prefix(while: { $0 != "." }))
      if group != domain {
        menu.addItem(.separator())
        group = domain
      }
      let action = menu.addItem(
        withTitle: entry.title, action: #selector(selectMenuItem(_:)), keyEquivalent: "")
      action.target = self
      action.representedObject = entry.args
      if entry.args == ["workspace.focus", desktop.name]
        || entry.args == ["layout.set", desktop.current.layout.rawValue]
        || entry.args == ["app.login", "false"]
      {
        action.state = .on
      }
    }
  }

  @objc private func selectMenuItem(_ item: NSMenuItem) {
    if let args = item.representedObject as? [String] { performCommand(args) }
  }
}
