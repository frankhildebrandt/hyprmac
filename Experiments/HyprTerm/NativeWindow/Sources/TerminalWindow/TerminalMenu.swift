import AppKit

@MainActor public func terminalMenu(_ settings: WindowSettings) -> NSMenu {
  let menu = NSMenu()
  let application = NSMenu(title: "HyprTerm")
  application.addItem(
    withTitle: settings.text("Quit HyprTerm"), action: #selector(NSApplication.terminate(_:)),
    keyEquivalent: "")
  menu.addItem(withTitle: application.title, action: nil, keyEquivalent: "").submenu = application

  let file = NSMenu(title: settings.text("File"))
  file.addItem(
    withTitle: settings.text("Close Window"), action: #selector(NSWindow.performClose(_:)),
    keyEquivalent: settings.closeKey)
  menu.addItem(withTitle: file.title, action: nil, keyEquivalent: "").submenu = file

  let edit = NSMenu(title: settings.text("Edit"))
  edit.addItem(
    withTitle: settings.text("Copy"), action: #selector(NSText.copy(_:)),
    keyEquivalent: settings.copyKey)
  edit.addItem(
    withTitle: settings.text("Paste"), action: #selector(NSText.paste(_:)),
    keyEquivalent: settings.pasteKey)
  menu.addItem(withTitle: edit.title, action: nil, keyEquivalent: "").submenu = edit
  return menu
}
