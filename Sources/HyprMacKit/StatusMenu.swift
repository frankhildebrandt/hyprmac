import AppKit
import HyprConfig
import HyprIPC

extension Host: NSMenuDelegate {
  func installMenu() {
    let menu = NSMenu()
    menu.delegate = self
    item.menu = menu
    updateIcon()
  }

  private var text: AppText { AppText(settings.language) }

  private var statusTitle: String {
    enabled ? "HyprMac · " + desktop.name : text("HyprMac · Paused")
  }

  func updateIcon() {
    let label = statusTitle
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
      withTitle: statusTitle, action: nil,
      keyEquivalent: "")
    if !trusted {
      menu.addItem(withTitle: text("Accessibility access required"), action: nil, keyEquivalent: "")
    }
    if LoginItem.status == "requiresApproval" {
      menu.addItem(
        withTitle: text("Allow the login item in System Settings"), action: nil,
        keyEquivalent: "")
    }
    for notice in diagnostics.notices(waitingForDisplays: enabled && updatingDisplays, text: text) {
      let item = menu.addItem(withTitle: notice.title, action: nil, keyEquivalent: "")
      item.toolTip = notice.detail
    }
    var group = ""
    for entry in MenuActions.entries(
      desktop: desktop, enabled: enabled, trusted: trusted,
      needsScreenAccess: streams.needsScreenAccess, loginEnabled: LoginItem.registered,
      excluding: excluded, text: text
    ) {
      let domain = String(entry.args[0].prefix(while: { $0 != "." }))
      if group != domain {
        menu.addItem(.separator())
        group = domain
      }
      if entry.args == ["app.quit"] {
        AppUpdates.shared.addItems(to: menu, text: text.callAsFunction)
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
