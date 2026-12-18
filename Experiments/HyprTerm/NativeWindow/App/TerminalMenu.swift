import AppKit
import TerminalWindow

@MainActor func terminalMenu(_ text: WindowText) -> NSMenu {
  let menu = NSMenu()
  let application = NSMenu(title: "HyprTerm")
  application.addItem(
    withTitle: text("Quit HyprTerm"), action: #selector(NSApplication.terminate(_:)),
    keyEquivalent: "q")
  menu.addItem(withTitle: application.title, action: nil, keyEquivalent: "").submenu = application

  let file = NSMenu(title: text("File"))
  file.addItem(
    withTitle: text("Close Window"), action: #selector(NSWindow.performClose(_:)),
    keyEquivalent: "w")
  menu.addItem(withTitle: file.title, action: nil, keyEquivalent: "").submenu = file
  return menu
}
