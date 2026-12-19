import AppKit
import TerminalWindow

@MainActor func terminalMenu(_ settings: WindowSettings) -> NSMenu {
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
  return menu
}
